"""App v4: Managed Conversational Analytics API + Knowledge Catalog (Dataplex) + Looker.

Two-stage enterprise architecture combining Google Cloud Knowledge Catalog
(formerly Dataplex Universal Catalog) with Looker's LookML semantic layer and
the Managed Conversational Analytics API (`geminidataanalytics` v1):

  Stage 1 — Knowledge Catalog Context Retrieval:
    - Searches Knowledge Catalog (`SearchEntries` with `semantic_search=True`)
      and fetches LLM-ready YAML metadata via `LookupContext` (descriptions,
      schema quality, usage stats, lineage/joins) — via either the native
      `google-cloud-dataplex` v1 API (`KC_MODE=dataplex_api`) or the official
      MCP Toolbox `--prebuilt=dataplex` server (`KC_MODE=dataplex_mcp`).
    - Hydrates governed business definitions from Dataplex Business Glossary
      (`BusinessGlossaryServiceClient.list_glossary_terms`) into native
      `geminidataanalytics.GlossaryTerm` objects.

  Stage 2 — Governed Looker Execution via Managed CA API:
    - Calls `geminidataanalytics` v1 `DataChatServiceClient.chat()` grounded
      strictly on the 5 LookML Explores in `demo_conversational_analytics_model`
      (zero raw BigQuery SQL!), enriched with the retrieved Knowledge Catalog
      `LookupContext` YAML and `GlossaryTerm`s.
"""

from __future__ import annotations

import asyncio
import json
import os
import re
import sys
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import yaml
from google.api_core import client_options
from google.cloud import geminidataanalytics as gda

BENCHMARK_ROOT = Path(__file__).resolve().parent.parent
CA_APP_DIR = BENCHMARK_ROOT / "ca_app"
if str(CA_APP_DIR) not in sys.path:
  sys.path.insert(0, str(CA_APP_DIR))

from ca_client import (  # noqa: E402
    CAConfig,
    ChatTurnResult,
    DEFAULT_AGENT_PAYLOAD_PATH,
    DEFAULT_INSTRUCTIONS_PATH,
    build_api_endpoint,
    build_looker_context,
    build_looker_credentials,
    parse_system_message,
)

DEFAULT_GLOSSARY_YAML = Path(__file__).resolve().parent / "knowledge_catalog_glossary.yaml"

# Domain-aligned stopword filter to turn natural language questions into focused
# Knowledge Catalog semantic search queries.
_STOPWORDS = {
    "the", "and", "for", "with", "from", "over", "last", "that", "this", "what",
    "which", "were", "was", "are", "how", "many", "show", "total", "their", "all",
    "have", "into", "about", "using", "across", "including", "complete", "days",
    "weeks", "present", "right", "now", "top", "compare", "break", "down",
}


@dataclass
class KCCAConfig:
  """Runtime configuration for Scenario 4 (CA + Knowledge Catalog + Looker)."""

  ca: CAConfig
  kc_mode: str = "dataplex_api"  # dataplex_api | dataplex_mcp | local_glossary
  kc_project_id: str = ""
  kc_location: str = "global"
  kc_glossary_id: str = "btc-trends-looker-glossary"
  kc_glossary_location: str = "global"
  kc_max_entries: int = 5
  kc_context_budget_chars: int = 4500
  kc_include_local_glossary_seed: bool = True
  dataplex_mcp_url: str = "http://localhost:8082/mcp"
  use_cloud_run_id_token: bool = False

  @classmethod
  def from_env(cls) -> "KCCAConfig":
    ca_cfg = CAConfig.from_env()
    project = (
        os.environ.get("DATAPLEX_PROJECT")
        or os.environ.get("KC_PROJECT_ID")
        or ca_cfg.gcp_project_id
        or os.environ.get("GOOGLE_CLOUD_PROJECT", "")
    )
    if not ca_cfg.gcp_project_id and project:
      ca_cfg.gcp_project_id = project
    return cls(
        ca=ca_cfg,
        kc_mode=os.environ.get("KC_MODE", "dataplex_api").strip().lower(),
        kc_project_id=project,
        kc_location=os.environ.get("KC_LOCATION", "global"),
        kc_glossary_id=os.environ.get("KC_GLOSSARY_ID", "btc-trends-looker-glossary"),
        kc_glossary_location=os.environ.get("KC_GLOSSARY_LOCATION", "global"),
        kc_max_entries=int(os.environ.get("KC_MAX_ENTRIES", "5")),
        kc_context_budget_chars=int(os.environ.get("KC_CONTEXT_BUDGET_CHARS", "4500")),
        kc_include_local_glossary_seed=os.environ.get(
            "KC_INCLUDE_LOCAL_GLOSSARY_SEED", "true"
        ).lower()
        in ("1", "true", "yes"),
        dataplex_mcp_url=os.environ.get("DATAPLEX_MCP_URL", "http://localhost:8082/mcp"),
        use_cloud_run_id_token=os.environ.get(
            "MCP_USE_CLOUD_RUN_ID_TOKEN", "false"
        ).lower()
        in ("1", "true", "yes"),
    )


@dataclass
class KnowledgeCatalogBundle:
  """Structured context retrieved from Knowledge Catalog before calling Looker CA."""

  kc_source: str = "uninitialized"
  kc_query: str = ""
  matched_entries: list[dict[str, str]] = field(default_factory=list)
  lookup_context_yaml: str = ""
  glossary_terms: list[dict[str, Any]] = field(default_factory=list)
  warnings: list[str] = field(default_factory=list)
  kc_latency_ms: int = 0


@dataclass
class KCCATurnResult:
  """Combined Stage 1 (Knowledge Catalog) + Stage 2 (CA API + Looker) result."""

  question: str
  answer_text: str = ""
  thoughts: list[str] = field(default_factory=list)
  followups: list[str] = field(default_factory=list)
  looker_queries: list[dict[str, Any]] = field(default_factory=list)
  generated_sqls: list[str] = field(default_factory=list)
  tables: list[dict[str, Any]] = field(default_factory=list)
  vega_charts: list[dict[str, Any]] = field(default_factory=list)
  python_code: list[str] = field(default_factory=list)
  errors: list[str] = field(default_factory=list)
  kc_bundle: KnowledgeCatalogBundle = field(default_factory=KnowledgeCatalogBundle)
  kc_latency_ms: int = 0
  ca_latency_ms: int = 0
  latency_ms: int = 0


def build_kc_search_query(question: str) -> str:
  """Build a focused Knowledge Catalog search query from a natural-language question."""
  tokens = re.findall(r"[A-Za-z0-9_]+", question.lower())
  keywords = [t for t in tokens if len(t) >= 3 and t not in _STOPWORDS]
  # Preserve order while deduplicating and capping to concise semantic terms.
  seen: set[str] = set()
  compact: list[str] = []
  for kw in keywords:
    if kw not in seen:
      seen.add(kw)
      compact.append(kw)
    if len(compact) >= 8:
      break
  return " ".join(compact) if compact else question[:120]


def load_local_glossary_terms(
    glossary_path: Path = DEFAULT_GLOSSARY_YAML,
) -> list[dict[str, Any]]:
  """Load curated domain glossary definitions from knowledge_catalog_glossary.yaml."""
  if not glossary_path.exists():
    return []
  raw = yaml.safe_load(glossary_path.read_text(encoding="utf-8")) or {}
  terms: list[dict[str, Any]] = []
  for item in raw.get("terms", []):
    display_name = str(item.get("display_name", "")).strip()
    description = str(item.get("description", "")).strip()
    labels = [str(x) for x in (item.get("labels") or [])]
    if display_name and description:
      terms.append(
          {
              "display_name": display_name,
              "description": description,
              "labels": labels,
              "origin": "curated_glossary_yaml",
          }
      )
  return terms


def _extract_mcp_text(call_result: Any) -> str:
  parts: list[str] = []
  for item in getattr(call_result, "content", []) or []:
    text = getattr(item, "text", None)
    if text:
      parts.append(text)
    elif isinstance(item, dict) and item.get("text"):
      parts.append(str(item["text"]))
  return "\n".join(parts)


class KnowledgeCatalogRetriever:
  """Retrieves catalog entries, LookupContext YAML, and Business Glossary terms."""

  def __init__(
      self,
      config: KCCAConfig,
      glossary_path: Path = DEFAULT_GLOSSARY_YAML,
  ) -> None:
    self.config = config
    self.glossary_path = glossary_path
    self._catalog_client: Any = None
    self._glossary_client: Any = None

  def _get_dataplex_clients(self) -> tuple[Any, Any]:
    if self._catalog_client is None:
      from google.cloud import dataplex_v1

      self._catalog_client = dataplex_v1.CatalogServiceClient(transport="rest")
      self._glossary_client = dataplex_v1.BusinessGlossaryServiceClient(transport="rest")
    return self._catalog_client, self._glossary_client

  def _fetch_dataplex_glossary_terms(
      self, bundle: KnowledgeCatalogBundle
  ) -> list[dict[str, Any]]:
    if not (self.config.kc_project_id and self.config.kc_glossary_id):
      return []
    try:
      _, glossary_client = self._get_dataplex_clients()
      parent = (
          f"projects/{self.config.kc_project_id}"
          f"/locations/{self.config.kc_glossary_location}"
          f"/glossaries/{self.config.kc_glossary_id}"
      )
      terms: list[dict[str, Any]] = []
      for term in glossary_client.list_glossary_terms(parent=parent):
        if term.display_name and term.description:
          terms.append(
              {
                  "display_name": term.display_name,
                  "description": term.description,
                  "labels": list(term.labels.values()) if term.labels else [],
                  "origin": "dataplex_business_glossary",
              }
          )
      return terms
    except Exception as exc:
      bundle.warnings.append(f"Dataplex Business Glossary unavailable: {exc}")
      return []

  def _retrieve_via_dataplex_api(
      self, question: str, bundle: KnowledgeCatalogBundle
  ) -> None:
    from google.cloud import dataplex_v1

    catalog_client, _ = self._get_dataplex_clients()
    location_name = f"projects/{self.config.kc_project_id}/locations/global"
    search_query = build_kc_search_query(question)
    bundle.kc_query = search_query

    # 1. SearchEntries with semantic search across Knowledge Catalog
    req_kwargs: dict[str, Any] = {
        "name": location_name,
        "query": search_query,
        "page_size": self.config.kc_max_entries,
        "scope": f"projects/{self.config.kc_project_id}",
    }
    if "semantic_search" in dataplex_v1.SearchEntriesRequest._meta.fields:
      req_kwargs["semantic_search"] = True

    entry_names: list[str] = []
    try:
      pager = catalog_client.search_entries(
          request=dataplex_v1.SearchEntriesRequest(**req_kwargs)
      )
      for hit in pager:
        entry = getattr(hit, "dataplex_entry", None)
        if not entry or not entry.name:
          continue
        entry_source = getattr(entry, "entry_source", None)
        bundle.matched_entries.append(
            {
                "name": entry.name,
                "display_name": getattr(entry_source, "display_name", "") or entry.name.split("/")[-1],
                "system": getattr(entry_source, "system", ""),
                "entry_type": getattr(entry, "entry_type", ""),
            }
        )
        entry_names.append(entry.name)
        if len(entry_names) >= self.config.kc_max_entries:
          break
    except Exception as exc:
      bundle.warnings.append(f"Knowledge Catalog SearchEntries warning: {exc}")

    # 2. LookupContext for rich LLM-ready YAML metadata (grouped by entry location)
    if entry_names:
      by_loc: dict[str, list[str]] = {}
      for res_name in entry_names:
        m = re.search(r"/locations/([^/]+)/", res_name)
        loc = m.group(1) if m else self.config.kc_location
        by_loc.setdefault(loc, []).append(res_name)

      yaml_blocks: list[str] = []
      for loc, loc_resources in by_loc.items():
        try:
          ctx_resp = catalog_client.lookup_context(
              request=dataplex_v1.LookupContextRequest(
                  name=f"projects/{self.config.kc_project_id}/locations/{loc}",
                  resources=loc_resources[:10],
                  options={
                      "format": "yaml",
                      "context_budget": str(self.config.kc_context_budget_chars),
                  },
              )
          )
          if getattr(ctx_resp, "context", ""):
            yaml_blocks.append(ctx_resp.context.strip())
        except Exception as exc:
          bundle.warnings.append(f"Knowledge Catalog LookupContext ({loc}) warning: {exc}")
      bundle.lookup_context_yaml = "\n---\n".join(yaml_blocks)[
          : self.config.kc_context_budget_chars
      ]

    # 3. Hydrate Business Glossary terms from Dataplex (and optional curated seed)
    live_terms = self._fetch_dataplex_glossary_terms(bundle)
    if live_terms:
      bundle.glossary_terms = live_terms
      bundle.kc_source = "dataplex_api+business_glossary"
    else:
      bundle.kc_source = "dataplex_api"
      if self.config.kc_include_local_glossary_seed:
        bundle.glossary_terms = load_local_glossary_terms(self.glossary_path)
        if bundle.glossary_terms:
          bundle.kc_source = "dataplex_api+local_glossary_seed"

  async def _retrieve_via_dataplex_mcp_async(
      self, question: str, bundle: KnowledgeCatalogBundle
  ) -> None:
    from mcp import ClientSession
    try:
      from mcp.client.streamable_http import streamable_http_client
    except ImportError:  # Older mcp SDK spelling
      from mcp.client.streamable_http import (  # type: ignore
          streamablehttp_client as streamable_http_client,
      )

    search_query = build_kc_search_query(question)
    bundle.kc_query = search_query

    client_kwargs: dict[str, Any] = {}
    if self.config.use_cloud_run_id_token:
      from urllib.parse import urlparse
      from google.auth.transport.requests import Request
      from google.oauth2 import id_token

      parsed = urlparse(self.config.dataplex_mcp_url)
      audience = f"{parsed.scheme}://{parsed.netloc}"
      tok = id_token.fetch_id_token(Request(), audience)
      client_kwargs["headers"] = {"Authorization": f"Bearer {tok}"}

    async with streamable_http_client(
        self.config.dataplex_mcp_url, **client_kwargs
    ) as streams:
      async with ClientSession(streams[0], streams[1]) as session:
        await session.initialize()
        listed = await session.list_tools()
        tool_names = {t.name for t in listed.tools}

        entry_names: list[str] = []
        if "search_entries" in tool_names:
          res = await session.call_tool(
              "search_entries",
              {"query": search_query, "pageSize": self.config.kc_max_entries},
          )
          raw_text = _extract_mcp_text(res)
          is_err = bool(
              getattr(res, "is_error", False) or getattr(res, "isError", False)
          )
          if is_err:
            bundle.warnings.append(f"MCP search_entries error: {raw_text[:250]}")
          else:
            for match in re.findall(
                r"projects/[^\"'\s]+/locations/[^\"'\s]+/entryGroups/[^\"'\s]+/entries/[^\"'\s,}]+",
                raw_text,
            ):
              if match not in entry_names:
                entry_names.append(match)
                bundle.matched_entries.append(
                    {
                        "name": match,
                        "display_name": match.split("/")[-1],
                        "system": "dataplex_mcp",
                        "entry_type": "catalog_entry",
                    }
                )
              if len(entry_names) >= self.config.kc_max_entries:
                break

        if entry_names and "lookup_context" in tool_names:
          ctx_res = await session.call_tool(
              "lookup_context", {"name": entry_names[0]}
          )
          ctx_text = _extract_mcp_text(ctx_res)
          is_err = bool(
              getattr(ctx_res, "is_error", False)
              or getattr(ctx_res, "isError", False)
          )
          if is_err:
            bundle.warnings.append(f"MCP lookup_context error: {ctx_text[:250]}")
          else:
            bundle.lookup_context_yaml = ctx_text[: self.config.kc_context_budget_chars]

    bundle.kc_source = "dataplex_mcp"
    if self.config.kc_include_local_glossary_seed:
      bundle.glossary_terms = load_local_glossary_terms(self.glossary_path)
      if bundle.glossary_terms:
        bundle.kc_source = "dataplex_mcp+local_glossary_seed"

  def retrieve(self, question: str) -> KnowledgeCatalogBundle:
    """Execute Stage 1 Knowledge Catalog retrieval and record latency."""
    bundle = KnowledgeCatalogBundle()
    start = time.perf_counter()

    if self.config.kc_mode == "local_glossary":
      bundle.kc_query = build_kc_search_query(question)
      bundle.glossary_terms = load_local_glossary_terms(self.glossary_path)
      bundle.kc_source = "local_glossary_only"
    elif self.config.kc_mode == "dataplex_mcp":
      try:
        asyncio.run(self._retrieve_via_dataplex_mcp_async(question, bundle))
      except Exception as exc:
        bundle.warnings.append(f"Dataplex MCP retrieval failed: {exc}")
        bundle.kc_source = "dataplex_mcp_fallback"
        if self.config.kc_include_local_glossary_seed:
          bundle.glossary_terms = load_local_glossary_terms(self.glossary_path)
    else:
      try:
        self._retrieve_via_dataplex_api(question, bundle)
      except Exception as exc:
        bundle.warnings.append(f"Dataplex API retrieval failed: {exc}")
        bundle.kc_source = "dataplex_api_fallback"
        if self.config.kc_include_local_glossary_seed:
          bundle.glossary_terms = load_local_glossary_terms(self.glossary_path)

    bundle.kc_latency_ms = int((time.perf_counter() - start) * 1000)
    return bundle


def build_kc_enriched_looker_context(
    config: KCCAConfig,
    kc_bundle: KnowledgeCatalogBundle,
    payload_path: Path = DEFAULT_AGENT_PAYLOAD_PATH,
    instructions_path: Path = DEFAULT_INSTRUCTIONS_PATH,
) -> gda.Context:
  """Augment Looker CA Context with Knowledge Catalog LookupContext + GlossaryTerms."""
  base_ctx = build_looker_context(
      config.ca,
      payload_path=payload_path,
      instructions_path=instructions_path,
  )

  # 1. Inject native geminidataanalytics.GlossaryTerm objects from Knowledge Catalog
  glossary_protos = [
      gda.GlossaryTerm(
          display_name=t["display_name"][:256],
          description=t["description"][:5000],
          labels=list(t.get("labels") or []),
      )
      for t in kc_bundle.glossary_terms
  ]

  # 2. Append bounded Knowledge Catalog LookupContext YAML to system_instruction
  enriched_instruction = base_ctx.system_instruction
  kc_sections: list[str] = []
  if kc_bundle.matched_entries:
    entries_summary = "\n".join(
        f"  - {e['display_name']} ({e.get('system') or 'catalog'}: {e['name']})"
        for e in kc_bundle.matched_entries
    )
    kc_sections.append(f"discovered_catalog_assets:\n{entries_summary}")
  if kc_bundle.lookup_context_yaml:
    kc_sections.append(
        "lookup_context_metadata:\n" + kc_bundle.lookup_context_yaml
    )
  if kc_sections:
    enriched_instruction = (
        f"{enriched_instruction}\n\n"
        "knowledge_catalog_enrichment:\n"
        "  governance_rule: Use the Knowledge Catalog metadata and glossary terms "
        "below strictly to disambiguate business concepts, lineage, and semantic "
        "boundaries while executing ALL queries solely through the 5 Looker Explores.\n"
        + "\n".join(kc_sections)
    )

  return gda.Context(
      system_instruction=enriched_instruction,
      datasource_references=base_ctx.datasource_references,
      looker_golden_queries=base_ctx.looker_golden_queries,
      glossary_terms=glossary_protos,
      options=base_ctx.options,
  )


class KnowledgeCatalogLookerCAClient:
  """Executes Stage 1 (Knowledge Catalog) + Stage 2 (CA API over Looker)."""

  def __init__(
      self,
      config: KCCAConfig,
      payload_path: Path = DEFAULT_AGENT_PAYLOAD_PATH,
      instructions_path: Path = DEFAULT_INSTRUCTIONS_PATH,
      glossary_path: Path = DEFAULT_GLOSSARY_YAML,
  ) -> None:
    self.config = config
    self.payload_path = payload_path
    self.instructions_path = instructions_path
    self.retriever = KnowledgeCatalogRetriever(config, glossary_path=glossary_path)
    opts = client_options.ClientOptions(
        api_endpoint=build_api_endpoint(config.ca.gcp_location)
    )
    self._chat_client = gda.DataChatServiceClient(client_options=opts)

  def ask(
      self,
      question: str,
      history: list[dict[str, str]] | None = None,
  ) -> KCCATurnResult:
    if not self.config.ca.gcp_project_id:
      raise ValueError("GCP_PROJECT_ID is required.")

    total_start = time.perf_counter()

    # Stage 1: Knowledge Catalog enrichment
    kc_bundle = self.retriever.retrieve(question)

    # Stage 2: Managed CA API grounded on Looker + Knowledge Catalog context
    messages: list[gda.Message] = []
    for turn in history or []:
      if turn.get("role") == "user" and turn.get("content"):
        messages.append(
            gda.Message(user_message=gda.UserMessage(text=turn["content"]))
        )
      elif turn.get("role") == "assistant" and turn.get("content"):
        messages.append(
            gda.Message(
                system_message=gda.SystemMessage(
                    text=gda.TextMessage(
                        parts=[turn["content"]],
                        text_type=gda.TextMessage.TextType.FINAL_RESPONSE,
                    )
                )
            )
        )
    messages.append(gda.Message(user_message=gda.UserMessage(text=question)))

    inline_ctx = build_kc_enriched_looker_context(
        self.config,
        kc_bundle=kc_bundle,
        payload_path=self.payload_path,
        instructions_path=self.instructions_path,
    )

    request_kwargs: dict[str, Any] = {
        "parent": self.config.ca.parent,
        "messages": messages,
        "credentials": build_looker_credentials(self.config.ca),
        "inline_context": inline_ctx,
    }
    if hasattr(gda, "LookerSettings"):
      request_kwargs["looker_settings"] = gda.LookerSettings(
          enable_dev_mode=self.config.ca.enable_dev_mode
      )
    if hasattr(gda.ChatRequest, "ThinkingMode"):
      request_kwargs["thinking_mode"] = (
          gda.ChatRequest.ThinkingMode.THINKING
          if self.config.ca.thinking_mode == "THINKING"
          else gda.ChatRequest.ThinkingMode.FAST
      )

    parsed = ChatTurnResult(question=question)
    ca_start = time.perf_counter()
    stream = self._chat_client.chat(request=gda.ChatRequest(**request_kwargs))
    for chunk in stream:
      if chunk.system_message:
        parse_system_message(chunk.system_message, parsed)
    ca_latency_ms = int((time.perf_counter() - ca_start) * 1000)
    total_latency_ms = int((time.perf_counter() - total_start) * 1000)

    return KCCATurnResult(
        question=question,
        answer_text=parsed.answer_text,
        thoughts=parsed.thoughts,
        followups=parsed.followups,
        looker_queries=parsed.looker_queries,
        generated_sqls=parsed.generated_sqls,
        tables=parsed.tables,
        vega_charts=parsed.vega_charts,
        python_code=parsed.python_code,
        errors=parsed.errors,
        kc_bundle=kc_bundle,
        kc_latency_ms=kc_bundle.kc_latency_ms,
        ca_latency_ms=ca_latency_ms,
        latency_ms=total_latency_ms,
    )
