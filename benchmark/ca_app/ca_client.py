"""Reusable Google Cloud Conversational Analytics API (v1) client for Looker."""

from __future__ import annotations

import json
import os
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

from google.api_core import client_options
from google.cloud import geminidataanalytics as gda
from google.protobuf.json_format import MessageToDict

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_AGENT_PAYLOAD_PATH = REPO_ROOT / "ca_agent" / "looker_agent_payload.json"
DEFAULT_INSTRUCTIONS_PATH = REPO_ROOT / "ca_agent" / "system_instructions.yaml"


@dataclass
class CAConfig:
  """Runtime settings for the Conversational Analytics API + Looker."""

  gcp_project_id: str
  gcp_location: str = "global"
  looker_instance_uri: str = (
      "https://a368ab02-44d7-4635-97f8-238a0f549cb9.looker.app"
  )
  looker_client_id: str = ""
  looker_client_secret: str = ""
  looker_access_token: str = ""
  data_agent_id: str = ""
  enable_dev_mode: bool = True
  enable_python_analysis: bool = False
  thinking_mode: str = "FAST"

  @classmethod
  def from_env(cls) -> "CAConfig":
    return cls(
        gcp_project_id=os.environ.get("GCP_PROJECT_ID", ""),
        gcp_location=os.environ.get("GCP_LOCATION", "global"),
        looker_instance_uri=os.environ.get(
            "LOOKER_INSTANCE_URI",
            "https://a368ab02-44d7-4635-97f8-238a0f549cb9.looker.app",
        ),
        looker_client_id=os.environ.get("LOOKER_CLIENT_ID", ""),
        looker_client_secret=os.environ.get("LOOKER_CLIENT_SECRET", ""),
        looker_access_token=os.environ.get("LOOKER_ACCESS_TOKEN", ""),
        data_agent_id=os.environ.get("CA_DATA_AGENT_ID", ""),
        enable_dev_mode=os.environ.get("LOOKER_ENABLE_DEV_MODE", "true").lower()
        in ("1", "true", "yes"),
        enable_python_analysis=os.environ.get(
            "CA_ENABLE_PYTHON_ANALYSIS", "false"
        ).lower()
        in ("1", "true", "yes"),
        thinking_mode=os.environ.get("CA_THINKING_MODE", "FAST").upper(),
    )

  @property
  def parent(self) -> str:
    return f"projects/{self.gcp_project_id}/locations/{self.gcp_location}"

  @property
  def data_agent_name(self) -> str:
    if not self.data_agent_id:
      return ""
    if self.data_agent_id.startswith("projects/"):
      return self.data_agent_id
    return f"{self.parent}/dataAgents/{self.data_agent_id}"


@dataclass
class ChatTurnResult:
  """Structured result parsed from a streamed DataChatService.chat response."""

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
  latency_ms: int = 0


def build_api_endpoint(location: str) -> str:
  if not location or location == "global":
    return "geminidataanalytics.googleapis.com"
  if "-" in location:
    return f"geminidataanalytics-{location}.googleapis.com"
  return f"geminidataanalytics.{location}.rep.googleapis.com"


def build_looker_credentials(config: CAConfig) -> gda.Credentials:
  """Construct Looker OAuth Credentials proto (secret-based or token-based)."""
  if config.looker_access_token:
    return gda.Credentials(
        oauth=gda.OAuthCredentials(
            token=gda.OAuthCredentials.TokenBased(
                access_token=config.looker_access_token
            )
        )
    )
  if config.looker_client_id and config.looker_client_secret:
    return gda.Credentials(
        oauth=gda.OAuthCredentials(
            secret=gda.OAuthCredentials.SecretBased(
                client_id=config.looker_client_id,
                client_secret=config.looker_client_secret,
            )
        )
    )
  raise ValueError(
      "Looker credentials required: provide LOOKER_CLIENT_ID + "
      "LOOKER_CLIENT_SECRET or LOOKER_ACCESS_TOKEN."
  )


def build_looker_context(
    config: CAConfig,
    payload_path: Path = DEFAULT_AGENT_PAYLOAD_PATH,
    instructions_path: Path = DEFAULT_INSTRUCTIONS_PATH,
) -> gda.Context:
  """Build a geminidataanalytics Context grounded on the 5 Looker Explores."""
  spec = json.loads(payload_path.read_text(encoding="utf-8"))
  instructions = instructions_path.read_text(encoding="utf-8").strip()

  explore_refs = [
      gda.LookerExploreReference(
          looker_instance_uri=config.looker_instance_uri.rstrip("/"),
          lookml_model=src["model"],
          explore=src["explore"],
      )
      for src in spec["sources"]
  ]

  golden_queries: list[gda.LookerGoldenQuery] = []
  for gq in spec.get("seed_golden_queries", []):
    lq = gq["looker_query"]
    filters = [
        gda.LookerQuery.Filter(field=k, value=str(v))
        for k, v in (lq.get("filters") or {}).items()
    ]
    golden_queries.append(
        gda.LookerGoldenQuery(
            natural_language_questions=list(gq["questions"]),
            looker_query=gda.LookerQuery(
                model=lq["model"],
                explore=lq["explore"],
                fields=list(lq.get("fields", [])),
                filters=filters,
                sorts=list(lq.get("sorts", [])),
                limit=str(lq.get("limit", "50")),
            ),
        )
    )

  return gda.Context(
      system_instruction=instructions,
      datasource_references=gda.DatasourceReferences(
          looker=gda.LookerExploreReferences(explore_references=explore_refs)
      ),
      looker_golden_queries=golden_queries,
      options=gda.ConversationOptions(
          analysis=gda.AnalysisOptions(
              python=gda.AnalysisOptions.Python(
                  enabled=config.enable_python_analysis
              )
          )
      ),
  )


def _proto_to_dict(msg: Any) -> dict[str, Any]:
  """Convert a proto-plus or protobuf message to a plain Python dict."""
  pb = getattr(msg, "_pb", msg)
  return MessageToDict(pb, preserving_proto_field_name=True)


def parse_system_message(sys_msg: Any, result: ChatTurnResult) -> None:
  """Extract text, Looker queries, SQL, tables, charts, and errors from a message."""
  msg_dict = _proto_to_dict(sys_msg)

  if "text" in msg_dict:
    text_block = msg_dict["text"]
    parts = [p for p in text_block.get("parts", []) if p]
    joined = "\n".join(parts).strip()
    text_type = text_block.get("text_type", "TEXT_TYPE_UNSPECIFIED")
    if not joined:
      return
    if text_type in ("THOUGHT", "PROGRESS"):
      result.thoughts.append(joined)
    elif text_type == "FOLLOWUP_QUESTIONS":
      result.followups.extend(parts)
    else:
      if result.answer_text:
        result.answer_text += "\n\n" + joined
      else:
        result.answer_text = joined

  elif "data" in msg_dict:
    data_block = msg_dict["data"]
    if "query" in data_block and "looker" in data_block["query"]:
      result.looker_queries.append(data_block["query"]["looker"])
    if data_block.get("generated_sql"):
      result.generated_sqls.append(data_block["generated_sql"])
    if "result" in data_block:
      res_block = data_block["result"]
      rows = res_block.get("formatted_data") or res_block.get("data") or []
      if rows:
        result.tables.append(
            {
                "name": res_block.get("name") or f"result_{len(result.tables) + 1}",
                "rows": rows,
            }
        )

  elif "chart" in msg_dict:
    chart_result = msg_dict["chart"].get("result", {})
    if chart_result.get("vega_config"):
      result.vega_charts.append(chart_result["vega_config"])

  elif "analysis" in msg_dict:
    event = msg_dict["analysis"].get("progress_event", {})
    if event.get("code"):
      result.python_code.append(event["code"])
    if event.get("result_vega_chart_json"):
      try:
        result.vega_charts.append(json.loads(event["result_vega_chart_json"]))
      except json.JSONDecodeError:
        pass
    if event.get("execution_error"):
      result.errors.append(f"Python analysis error: {event['execution_error']}")

  elif "error" in msg_dict:
    err_text = msg_dict["error"].get("text", "")
    if err_text:
      result.errors.append(err_text)


class LookerConversationalClient:
  """High-level wrapper over DataChatServiceClient for Looker CA."""

  def __init__(
      self,
      config: CAConfig,
      payload_path: Path = DEFAULT_AGENT_PAYLOAD_PATH,
      instructions_path: Path = DEFAULT_INSTRUCTIONS_PATH,
  ) -> None:
    self.config = config
    self.payload_path = payload_path
    self.instructions_path = instructions_path
    opts = client_options.ClientOptions(
        api_endpoint=build_api_endpoint(config.gcp_location)
    )
    self._chat_client = gda.DataChatServiceClient(client_options=opts)

  def ask(
      self,
      question: str,
      history: list[dict[str, str]] | None = None,
      use_persistent_agent: bool = False,
  ) -> ChatTurnResult:
    """Send a question (plus optional prior chat turns) and collect streamed output."""
    if not self.config.gcp_project_id:
      raise ValueError("GCP_PROJECT_ID is required.")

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

    request_kwargs: dict[str, Any] = {
        "parent": self.config.parent,
        "messages": messages,
        "credentials": build_looker_credentials(self.config),
    }
    if hasattr(gda, "LookerSettings"):
      request_kwargs["looker_settings"] = gda.LookerSettings(
          enable_dev_mode=self.config.enable_dev_mode
      )
    if hasattr(gda.ChatRequest, "ThinkingMode"):
      request_kwargs["thinking_mode"] = (
          gda.ChatRequest.ThinkingMode.THINKING
          if self.config.thinking_mode == "THINKING"
          else gda.ChatRequest.ThinkingMode.FAST
      )

    if use_persistent_agent and self.config.data_agent_name:
      request_kwargs["data_agent_context"] = gda.DataAgentContext(
          data_agent=self.config.data_agent_name,
          context_version=gda.DataAgentContext.ContextVersion.PUBLISHED,
      )
    else:
      request_kwargs["inline_context"] = build_looker_context(
          self.config,
          payload_path=self.payload_path,
          instructions_path=self.instructions_path,
      )

    result = ChatTurnResult(question=question)
    start = time.perf_counter()
    stream = self._chat_client.chat(request=gda.ChatRequest(**request_kwargs))
    for chunk in stream:
      if chunk.system_message:
        parse_system_message(chunk.system_message, result)
    result.latency_ms = int((time.perf_counter() - start) * 1000)
    return result
