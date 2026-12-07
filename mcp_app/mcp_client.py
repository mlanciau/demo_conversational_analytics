"""App v2: Direct Gemini + Official Looker MCP Toolbox client.

Connects to Google's MCP Toolbox for Databases (`--prebuilt=looker`) over
Streamable HTTP (or local stdio) using the official `mcp` Python SDK, exposes
strictly read-only Looker semantic-layer tools to Gemini (`google-genai`), and
returns structured answers, MCP tool call traces, tabular data, and clickable
Looker Explore URLs.
"""

from __future__ import annotations

import asyncio
import json
import os
import re
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

from google import genai
from google.genai import types as genai_types
from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client

try:
  from mcp.client.streamable_http import streamable_http_client
except ImportError:  # Older mcp SDK spelling
  from mcp.client.streamable_http import (  # type: ignore
      streamablehttp_client as streamable_http_client,
  )

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_INSTRUCTIONS_PATH = REPO_ROOT / "ca_agent" / "system_instructions.yaml"

# Strict read-only Looker semantic-layer allowlist (no raw BigQuery SQL, no writes).
READ_ONLY_LOOKER_MCP_TOOLS: tuple[str, ...] = (
    "get_models",
    "get_explores",
    "get_explore",
    "get_dimensions",
    "get_measures",
    "get_filters",
    "get_parameters",
    "get_field_value_suggestions",
    "query",
    "query_sql",
    "query_url",
)

GROUNDED_EXPLORES: tuple[str, ...] = (
    "btc_trends_pulse",
    "btc_transactions",
    "btc_blocks",
    "gtrends_international_rising",
    "gtrends_us_rising",
)


@dataclass
class MCPAppConfig:
  """Runtime configuration for the Gemini + Looker MCP Toolbox app."""

  looker_mcp_url: str = "http://localhost:8081/mcp"
  looker_mcp_stdio_cmd: str = ""
  gemini_model: str = "gemini-2.5-flash"
  use_vertexai: bool = True
  gcp_project_id: str = ""
  gcp_location: str = "us-central1"
  gemini_api_key: str = ""
  max_tool_rounds: int = 12
  use_cloud_run_id_token: bool = False

  @classmethod
  def from_env(cls) -> "MCPAppConfig":
    use_vertex_raw = os.environ.get("GOOGLE_GENAI_USE_VERTEXAI", "true").lower()
    use_id_token_raw = os.environ.get("MCP_USE_CLOUD_RUN_ID_TOKEN", "false").lower()
    return cls(
        looker_mcp_url=os.environ.get("LOOKER_MCP_URL", "http://localhost:8081/mcp"),
        looker_mcp_stdio_cmd=os.environ.get("LOOKER_MCP_STDIO_CMD", ""),
        gemini_model=os.environ.get("GEMINI_MODEL", "gemini-2.5-flash"),
        use_vertexai=use_vertex_raw in ("1", "true", "yes"),
        gcp_project_id=os.environ.get(
            "GOOGLE_CLOUD_PROJECT", os.environ.get("GCP_PROJECT_ID", "")
        ),
        gcp_location=os.environ.get("GOOGLE_CLOUD_LOCATION", "us-central1"),
        gemini_api_key=os.environ.get(
            "GOOGLE_API_KEY", os.environ.get("GEMINI_API_KEY", "")
        ),
        max_tool_rounds=int(os.environ.get("MCP_MAX_TOOL_ROUNDS", "12")),
        use_cloud_run_id_token=use_id_token_raw in ("1", "true", "yes"),
    )


@dataclass
class MCPTurnResult:
  """Structured result returned from a single Gemini + Looker MCP turn."""

  question: str
  answer_text: str = ""
  tool_calls: list[dict[str, Any]] = field(default_factory=list)
  looker_queries: list[dict[str, Any]] = field(default_factory=list)
  looker_urls: list[str] = field(default_factory=list)
  tables: list[dict[str, Any]] = field(default_factory=list)
  errors: list[str] = field(default_factory=list)
  latency_ms: int = 0


def build_cloud_run_auth_headers(target_url: str) -> dict[str, str]:
  """Fetch a Google Cloud Run OIDC ID token for private MCP Toolbox endpoints."""
  parsed = urlparse(target_url)
  audience = f"{parsed.scheme}://{parsed.netloc}"
  try:
    from google.auth.transport.requests import Request
    from google.oauth2 import id_token

    token = id_token.fetch_id_token(Request(), audience)
    return {"Authorization": f"Bearer {token}"}
  except Exception as exc:
    raise RuntimeError(
        f"Failed to fetch Cloud Run ID token for {audience}: {exc}"
    ) from exc


def load_system_prompt(
    instructions_path: Path = DEFAULT_INSTRUCTIONS_PATH,
) -> str:
  """Build a strict Looker-MCP-governed system instruction reusing ca_agent YAML."""
  base_yaml = (
      instructions_path.read_text(encoding="utf-8").strip()
      if instructions_path.exists()
      else ""
  )
  return (
      "You are the Bitcoin On-Chain & Google Trends MCP Analyst (App v2).\n"
      "GOVERNANCE RULES (NON-NEGOTIABLE):\n"
      "1. Answer ONLY using the read-only Looker MCP tools connected to LookML model "
      "`demo_conversational_analytics_model` across these 5 Explores: "
      f"{', '.join(GROUNDED_EXPLORES)}.\n"
      "2. NEVER write or execute raw BigQuery SQL. NEVER fabricate numbers or USD prices.\n"
      "3. Before calling `query`, ALWAYS call `get_dimensions` and `get_measures` on "
      "the chosen Explore (in parallel) to verify exact LookML field names, and pass "
      "filters as a flat JSON map with `-NULL` for string null exclusion.\n"
      "4. After a successful `query`, optionally call `query_url` once to provide a "
      "shareable Looker Explore link when helpful.\n"
      "5. If a question asks for unmodeled data (e.g., BTC/USD fiat prices, weekly "
      "miner fees inside `btc_trends_pulse`, statistical Pearson/lagged correlation "
      "measures, or unified per-address net accumulation ledgers), DO NOT hallucinate — "
      "clearly state the exact LookML semantic-layer gap and what closest governed "
      "Explore metric is available.\n\n"
      "=== SHARED SEMANTIC-LAYER INSTRUCTIONS (YAML) ===\n"
      f"{base_yaml}"
  )


def _clean_json_schema_for_gemini(schema: Any) -> Any:
  """Recursively strip JSON Schema keywords unsupported by Gemini function declarations."""
  unsupported_keys = {
      "$schema",
      "additionalProperties",
      "exclusiveMinimum",
      "exclusiveMaximum",
      "default",
      "title",
  }
  if isinstance(schema, dict):
    cleaned: dict[str, Any] = {}
    for key, val in schema.items():
      if key in unsupported_keys:
        continue
      cleaned[key] = _clean_json_schema_for_gemini(val)
    return cleaned
  if isinstance(schema, list):
    return [_clean_json_schema_for_gemini(item) for item in schema]
  return schema


def mcp_tools_to_gemini_declarations(
    mcp_tools: list[Any],
    allowlist: tuple[str, ...] = READ_ONLY_LOOKER_MCP_TOOLS,
) -> list[genai_types.FunctionDeclaration]:
  """Convert MCP tool descriptors into Gemini FunctionDeclarations filtered by allowlist."""
  allowed = set(allowlist)
  declarations: list[genai_types.FunctionDeclaration] = []
  for tool in mcp_tools:
    if tool.name not in allowed:
      continue
    raw_schema = (
        getattr(tool, "input_schema", None)
        or getattr(tool, "inputSchema", None)
        or {
            "type": "object",
            "properties": {},
        }
    )
    declarations.append(
        genai_types.FunctionDeclaration(
            name=tool.name,
            description=(tool.description or f"Looker MCP tool {tool.name}")[:1024],
            parameters_json_schema=_clean_json_schema_for_gemini(raw_schema),
        )
    )
  return declarations


def extract_rows_from_mcp_text(text: str) -> list[dict[str, Any]]:
  """Parse JSON array or newline-delimited JSON objects returned by Looker MCP `query`."""
  stripped = text.strip()
  if not stripped:
    return []
  try:
    parsed = json.loads(stripped)
    if isinstance(parsed, list) and all(isinstance(r, dict) for r in parsed):
      return parsed
    if isinstance(parsed, dict):
      return [parsed]
  except json.JSONDecodeError:
    pass

  rows: list[dict[str, Any]] = []
  for line in stripped.splitlines():
    line = line.strip()
    if not line or not line.startswith("{"):
      continue
    try:
      obj = json.loads(line)
      if isinstance(obj, dict):
        rows.append(obj)
    except json.JSONDecodeError:
      continue
  return rows


def extract_urls_from_text(text: str) -> list[str]:
  return re.findall(r"https?://[^\s\"'<>]+/x/[A-Za-z0-9_-]+", text)


def _extract_mcp_result_text(call_result: Any) -> str:
  parts: list[str] = []
  for item in getattr(call_result, "content", []) or []:
    text = getattr(item, "text", None)
    if text:
      parts.append(text)
    elif isinstance(item, dict) and item.get("text"):
      parts.append(str(item["text"]))
  return "\n".join(parts)


class LookerMCPChatClient:
  """Executes multi-step Gemini tool-calling conversations over Looker MCP Toolbox."""

  def __init__(
      self,
      config: MCPAppConfig,
      instructions_path: Path = DEFAULT_INSTRUCTIONS_PATH,
  ) -> None:
    self.config = config
    self.system_prompt = load_system_prompt(instructions_path)
    if config.use_vertexai:
      if not config.gcp_project_id:
        raise ValueError(
            "GOOGLE_CLOUD_PROJECT (or GCP_PROJECT_ID) is required when "
            "GOOGLE_GENAI_USE_VERTEXAI=true."
        )
      self._genai = genai.Client(
          vertexai=True,
          project=config.gcp_project_id,
          location=config.gcp_location,
      )
    else:
      if not config.gemini_api_key:
        raise ValueError(
            "GOOGLE_API_KEY (or GEMINI_API_KEY) is required when "
            "GOOGLE_GENAI_USE_VERTEXAI=false."
        )
      self._genai = genai.Client(api_key=config.gemini_api_key)

  async def _run_session_loop(
      self,
      session: ClientSession,
      question: str,
      history: list[dict[str, str]] | None,
      result: MCPTurnResult,
  ) -> None:
    await session.initialize()
    listed = await session.list_tools()
    declarations = mcp_tools_to_gemini_declarations(listed.tools)
    if not declarations:
      raise RuntimeError(
          "Connected to MCP server, but none of the expected read-only Looker "
          "MCP tools were exposed. Ensure MCP Toolbox was started with --prebuilt=looker."
      )

    contents: list[genai_types.Content] = []
    for turn in history or []:
      role = "model" if turn.get("role") == "assistant" else "user"
      text = turn.get("content", "")
      if text:
        contents.append(
            genai_types.Content(
                role=role, parts=[genai_types.Part.from_text(text=text)]
            )
        )
    contents.append(
        genai_types.Content(
            role="user", parts=[genai_types.Part.from_text(text=question)]
        )
    )

    gen_config = genai_types.GenerateContentConfig(
        system_instruction=self.system_prompt,
        temperature=0.1,
        tools=[genai_types.Tool(function_declarations=declarations)],
    )

    for _ in range(self.config.max_tool_rounds):
      response = self._genai.models.generate_content(
          model=self.config.gemini_model,
          contents=contents,
          config=gen_config,
      )
      candidate_content = (
          response.candidates[0].content
          if response.candidates and response.candidates[0].content
          else None
      )
      if candidate_content:
        contents.append(candidate_content)

      fn_calls = response.function_calls or []
      if not fn_calls:
        result.answer_text = (response.text or "").strip()
        return

      tool_response_parts: list[genai_types.Part] = []
      for call in fn_calls:
        tool_name = call.name
        tool_args = dict(call.args or {})
        if tool_name not in READ_ONLY_LOOKER_MCP_TOOLS:
          err_msg = f"Blocked disallowed tool call: {tool_name}"
          result.errors.append(err_msg)
          tool_response_parts.append(
              genai_types.Part.from_function_response(
                  name=tool_name, response={"error": err_msg}
              )
          )
          continue

        if tool_name == "query":
          result.looker_queries.append(tool_args)

        try:
          mcp_res = await session.call_tool(tool_name, tool_args)
          raw_text = _extract_mcp_result_text(mcp_res)
          is_err = bool(
              getattr(mcp_res, "is_error", False)
              or getattr(mcp_res, "isError", False)
          )
          result.tool_calls.append(
              {
                  "tool": tool_name,
                  "args": tool_args,
                  "is_error": is_err,
                  "preview": raw_text[:600],
              }
          )
          if is_err:
            result.errors.append(f"{tool_name}: {raw_text[:300]}")
          elif tool_name == "query":
            rows = extract_rows_from_mcp_text(raw_text)
            if rows:
              result.tables.append(
                  {
                      "name": tool_args.get("explore", f"query_{len(result.tables)+1}"),
                      "rows": rows,
                  }
              )
          elif tool_name == "query_url":
            for url in extract_urls_from_text(raw_text):
              if url not in result.looker_urls:
                result.looker_urls.append(url)

          tool_response_parts.append(
              genai_types.Part.from_function_response(
                  name=tool_name,
                  response={"result": raw_text[:24000]},
              )
          )
        except Exception as exc:
          err_msg = f"MCP call {tool_name} failed: {exc}"
          result.errors.append(err_msg)
          result.tool_calls.append(
              {"tool": tool_name, "args": tool_args, "is_error": True, "preview": err_msg}
          )
          tool_response_parts.append(
              genai_types.Part.from_function_response(
                  name=tool_name, response={"error": err_msg}
              )
          )

      contents.append(genai_types.Content(role="user", parts=tool_response_parts))

    result.errors.append(
        f"Reached max MCP tool rounds ({self.config.max_tool_rounds}) without final text."
    )

  async def ask_async(
      self,
      question: str,
      history: list[dict[str, str]] | None = None,
  ) -> MCPTurnResult:
    result = MCPTurnResult(question=question)
    start = time.perf_counter()

    if self.config.looker_mcp_stdio_cmd:
      parts = self.config.looker_mcp_stdio_cmd.split()
      server_params = StdioServerParameters(
          command=parts[0], args=parts[1:], env=dict(os.environ)
      )
      async with stdio_client(server_params) as (read_stream, write_stream):
        async with ClientSession(read_stream, write_stream) as session:
          await self._run_session_loop(session, question, history, result)
    else:
      headers = (
          build_cloud_run_auth_headers(self.config.looker_mcp_url)
          if self.config.use_cloud_run_id_token
          else None
      )
      client_kwargs: dict[str, Any] = {}
      if headers:
        client_kwargs["headers"] = headers
      async with streamable_http_client(
          self.config.looker_mcp_url, **client_kwargs
      ) as streams:
        read_stream, write_stream = streams[0], streams[1]
        async with ClientSession(read_stream, write_stream) as session:
          await self._run_session_loop(session, question, history, result)

    result.latency_ms = int((time.perf_counter() - start) * 1000)
    return result

  def ask(
      self,
      question: str,
      history: list[dict[str, str]] | None = None,
  ) -> MCPTurnResult:
    """Synchronous wrapper suitable for Streamlit and CLI evaluation scripts."""
    return asyncio.run(self.ask_async(question, history=history))
