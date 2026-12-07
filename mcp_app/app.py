"""App v2: Streamlit UI for Direct Gemini + Looker MCP Toolbox.

Demonstrates transparent Model Context Protocol (MCP) tool discovery and
execution against Looker's LookML semantic layer (`demo_conversational_analytics_model`)
with zero raw BigQuery SQL fallback.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import pandas as pd
import streamlit as st
from dotenv import load_dotenv

from mcp_client import LookerMCPChatClient, MCPAppConfig, MCPTurnResult

load_dotenv()

REPO_ROOT = Path(__file__).resolve().parent.parent
GOLDEN_QUERIES_PATH = REPO_ROOT / "eval" / "golden_queries.json"


@st.cache_data
def load_golden_questions() -> list[dict[str, Any]]:
  if not GOLDEN_QUERIES_PATH.exists():
    return []
  payload = json.loads(GOLDEN_QUERIES_PATH.read_text(encoding="utf-8"))
  return payload.get("questions", [])


def render_mcp_artifacts(turn: dict[str, Any]) -> None:
  for table in turn.get("tables", []):
    rows = table.get("rows", [])
    if rows:
      st.caption(f"Looker MCP Query Result: `{table.get('name', 'query')}` ({len(rows)} rows)")
      st.dataframe(pd.DataFrame(rows), use_container_width=True)

  urls = turn.get("looker_urls", [])
  if urls:
    st.markdown("**Verify in Looker Explore:** " + " · ".join(f"[Open Query]({u})" for u in urls))

  tool_calls = turn.get("tool_calls", [])
  errors = turn.get("errors", [])
  if tool_calls or errors:
    latency = turn.get("latency_ms", 0)
    with st.expander(
        f"Inspect Looker MCP Tool Trace ({len(tool_calls)} calls · {latency} ms)"
    ):
      for idx, call in enumerate(tool_calls, start=1):
        status_icon = "❌" if call.get("is_error") else "✅"
        st.markdown(f"**{idx}. {status_icon} `{call['tool']}`**")
        st.json(call.get("args", {}))
        if call.get("preview"):
          st.code(call["preview"], language="json")
      for err in errors:
        st.warning(err)


def main() -> None:
  st.set_page_config(
      page_title="Bitcoin × Google Trends — Looker MCP App (v2)",
      page_icon="🔌",
      layout="wide",
  )

  st.title("🔌 Bitcoin × Google Trends — Looker MCP App (v2)")
  st.caption(
      "Direct `google-genai` + official Looker MCP Toolbox (`--prebuilt=looker`) · "
      "Strict LookML semantic-layer governance (read-only Looker MCP tools only)."
  )

  env_cfg = MCPAppConfig.from_env()

  with st.sidebar:
    st.header("MCP & Model Settings")
    looker_mcp_url = st.text_input("Looker MCP Toolbox URL", value=env_cfg.looker_mcp_url)
    gemini_model = st.text_input("Gemini Model", value=env_cfg.gemini_model)
    use_vertexai = st.toggle("Use Vertex AI", value=env_cfg.use_vertexai)
    gcp_project = st.text_input("GCP Project ID", value=env_cfg.gcp_project_id)
    gcp_location = st.text_input("Vertex AI Region", value=env_cfg.gcp_location)
    gemini_api_key = (
        ""
        if use_vertexai
        else st.text_input("Gemini API Key", value=env_cfg.gemini_api_key, type="password")
    )
    use_id_token = st.toggle(
        "Attach Cloud Run OIDC ID Token",
        value=env_cfg.use_cloud_run_id_token,
        help="Enable when Looker MCP Toolbox runs on a private Cloud Run service.",
    )

    if st.button("Clear Conversation", use_container_width=True):
      st.session_state["mcp_messages"] = []
      st.rerun()

    st.divider()
    st.subheader("Golden Query Suite (Q01–Q10)")
    selected_prompt: str | None = None
    for item in load_golden_questions():
      badge = "⚠️ Gap" if not item.get("planned_in_lookml", True) else "✅ LookML"
      label = f"{item['id']} · {item['tier']} ({badge})"
      if st.button(label, key=f"mcp_btn_{item['id']}", use_container_width=True):
        selected_prompt = item["question"]

  if "mcp_messages" not in st.session_state:
    st.session_state["mcp_messages"] = []

  for msg in st.session_state["mcp_messages"]:
    with st.chat_message(msg["role"]):
      st.markdown(msg["content"])
      if msg["role"] == "assistant":
        render_mcp_artifacts(msg)

  user_input = st.chat_input(
      "Ask a governed Looker question via MCP (blocks, fees, whales, UTXOs, Google Trends)..."
  )
  prompt = selected_prompt or user_input

  if prompt:
    st.session_state["mcp_messages"].append({"role": "user", "content": prompt})
    with st.chat_message("user"):
      st.markdown(prompt)

    cfg = MCPAppConfig(
        looker_mcp_url=looker_mcp_url.strip(),
        looker_mcp_stdio_cmd=env_cfg.looker_mcp_stdio_cmd,
        gemini_model=gemini_model.strip() or "gemini-2.5-flash",
        use_vertexai=use_vertexai,
        gcp_project_id=gcp_project.strip(),
        gcp_location=gcp_location.strip() or "us-central1",
        gemini_api_key=gemini_api_key.strip(),
        max_tool_rounds=env_cfg.max_tool_rounds,
        use_cloud_run_id_token=use_id_token,
    )

    with st.chat_message("assistant"):
      with st.spinner("Discovering & calling Looker MCP tools..."):
        try:
          client = LookerMCPChatClient(cfg)
          history = [
              {"role": m["role"], "content": m["content"]}
              for m in st.session_state["mcp_messages"][:-1]
          ]
          res: MCPTurnResult = client.ask(prompt, history=history)
          answer = (
              res.answer_text
              or "(No final text response returned — inspect the MCP tool trace below.)"
          )
          st.markdown(answer)
          record = {
              "role": "assistant",
              "content": answer,
              "tables": res.tables,
              "looker_urls": res.looker_urls,
              "tool_calls": res.tool_calls,
              "looker_queries": res.looker_queries,
              "errors": res.errors,
              "latency_ms": res.latency_ms,
          }
          render_mcp_artifacts(record)
          st.session_state["mcp_messages"].append(record)
        except Exception as exc:
          st.error(f"Looker MCP App error: {exc}")


if __name__ == "__main__":
  main()
