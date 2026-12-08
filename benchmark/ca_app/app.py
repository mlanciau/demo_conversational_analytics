"""Simple v1 Conversational Analytics chat app grounded on Looker Explores.

Run locally:
  cd benchmark/ca_app && pip install -r requirements.txt
  cp .env.example .env  # fill in GCP_PROJECT_ID & Looker API3 credentials
  streamlit run app.py
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import pandas as pd
import streamlit as st
from dotenv import load_dotenv

from ca_client import CAConfig, ChatTurnResult, LookerConversationalClient

load_dotenv()

REPO_ROOT = Path(__file__).resolve().parent.parent
GOLDEN_QUERIES_PATH = REPO_ROOT / "eval" / "golden_queries.json"


@st.cache_data
def load_golden_questions() -> list[dict[str, Any]]:
  if not GOLDEN_QUERIES_PATH.exists():
    return []
  payload = json.loads(GOLDEN_QUERIES_PATH.read_text(encoding="utf-8"))
  return payload.get("questions", [])


def render_turn_artifacts(turn: dict[str, Any]) -> None:
  """Render returned tables, Vega-Lite charts, Looker queries, SQL, and traces."""
  for table in turn.get("tables", []):
    rows = table.get("rows", [])
    if rows:
      st.caption(f"Query Result: `{table.get('name', 'data')}` ({len(rows)} rows)")
      st.dataframe(pd.DataFrame(rows), use_container_width=True)

  for spec in turn.get("vega_charts", []):
    st.vega_lite_chart(spec, use_container_width=True)

  has_debug = any(
      turn.get(k)
      for k in ("looker_queries", "generated_sqls", "python_code", "thoughts", "errors")
  )
  if has_debug:
    latency = turn.get("latency_ms", 0)
    with st.expander(f"Inspect Looker Query, SQL & Trace ({latency} ms)"):
      for idx, lq in enumerate(turn.get("looker_queries", []), start=1):
        st.markdown(f"**Looker Query #{idx}**")
        st.json(lq)
      for idx, sql in enumerate(turn.get("generated_sqls", []), start=1):
        st.markdown(f"**Generated SQL #{idx}**")
        st.code(sql, language="sql")
      for idx, code in enumerate(turn.get("python_code", []), start=1):
        st.markdown(f"**Python Analysis #{idx}**")
        st.code(code, language="python")
      if turn.get("thoughts"):
        st.markdown("**Agent Reasoning & Progress**")
        for line in turn["thoughts"]:
          st.markdown(f"- {line}")
      if turn.get("errors"):
        st.markdown("**Tool Warnings / Errors**")
        for err in turn["errors"]:
          st.warning(err)


def main() -> None:
  st.set_page_config(
      page_title="Bitcoin × Google Trends — Conversational Analytics",
      page_icon="₿",
      layout="wide",
  )

  st.title("₿ Bitcoin × Google Trends — Conversational Analytics (v1)")
  st.caption(
      "Powered by Google Cloud Conversational Analytics API (`geminidataanalytics` v1) "
      "grounded on Looker model `demo_conversational_analytics_model` (5 Explores)."
  )

  env_cfg = CAConfig.from_env()

  with st.sidebar:
    st.header("Connection Settings")
    gcp_project = st.text_input("GCP Project ID", value=env_cfg.gcp_project_id)
    gcp_location = st.text_input("GCP Location", value=env_cfg.gcp_location)
    looker_uri = st.text_input("Looker Instance URI", value=env_cfg.looker_instance_uri)
    looker_client_id = st.text_input(
        "Looker Client ID", value=env_cfg.looker_client_id
    )
    looker_client_secret = st.text_input(
        "Looker Client Secret",
        value=env_cfg.looker_client_secret,
        type="password",
    )
    data_agent_id = st.text_input(
        "Persistent DataAgent ID (optional)",
        value=env_cfg.data_agent_id,
        help="Leave blank to use stateless inline context from ca_agent/.",
    )
    enable_dev_mode = st.toggle(
        "Looker Development Mode",
        value=env_cfg.enable_dev_mode,
        help="Query your Looker dev branch (e.g. dev-super-admin-yrnz) before deploying to Production.",
    )
    enable_python = st.toggle(
        "Enable Python Code Interpreter",
        value=env_cfg.enable_python_analysis,
        help="Useful when testing Tier 4 statistical / multi-step questions (Q09).",
    )
    thinking_mode = st.selectbox(
        "Thinking Mode",
        options=["FAST", "THINKING"],
        index=0 if env_cfg.thinking_mode == "FAST" else 1,
    )

    if st.button("Clear Conversation", use_container_width=True):
      st.session_state["messages"] = []
      st.rerun()

    st.divider()
    st.subheader("Golden Query Suite (Q01–Q10)")
    golden_questions = load_golden_questions()
    selected_prompt: str | None = None
    for item in golden_questions:
      badge = "⚠️ Gap" if not item.get("planned_in_lookml", True) else "✅ LookML"
      label = f"{item['id']} · {item['tier']} ({badge})"
      if st.button(label, key=f"btn_{item['id']}", use_container_width=True):
        selected_prompt = item["question"]

  if "messages" not in st.session_state:
    st.session_state["messages"] = []

  for msg in st.session_state["messages"]:
    with st.chat_message(msg["role"]):
      st.markdown(msg["content"])
      if msg["role"] == "assistant":
        render_turn_artifacts(msg)

  user_input = st.chat_input(
      "Ask anything about Bitcoin blocks, fees, whales, UTXOs, or Google Trends..."
  )
  prompt = selected_prompt or user_input

  if prompt:
    st.session_state["messages"].append({"role": "user", "content": prompt})
    with st.chat_message("user"):
      st.markdown(prompt)

    cfg = CAConfig(
        gcp_project_id=gcp_project.strip(),
        gcp_location=gcp_location.strip() or "global",
        looker_instance_uri=looker_uri.strip(),
        looker_client_id=looker_client_id.strip(),
        looker_client_secret=looker_client_secret.strip(),
        looker_access_token=env_cfg.looker_access_token,
        data_agent_id=data_agent_id.strip(),
        enable_dev_mode=enable_dev_mode,
        enable_python_analysis=enable_python,
        thinking_mode=thinking_mode,
    )

    with st.chat_message("assistant"):
      with st.spinner("Querying Looker via Conversational Analytics API..."):
        try:
          client = LookerConversationalClient(cfg)
          history = [
              {"role": m["role"], "content": m["content"]}
              for m in st.session_state["messages"][:-1]
          ]
          res: ChatTurnResult = client.ask(
              prompt,
              history=history,
              use_persistent_agent=bool(cfg.data_agent_id),
          )
          answer = (
              res.answer_text
              or "(No text response returned — inspect the query trace below.)"
          )
          st.markdown(answer)
          assistant_record = {
              "role": "assistant",
              "content": answer,
              "tables": res.tables,
              "vega_charts": res.vega_charts,
              "looker_queries": res.looker_queries,
              "generated_sqls": res.generated_sqls,
              "python_code": res.python_code,
              "thoughts": res.thoughts,
              "errors": res.errors,
              "followups": res.followups,
              "latency_ms": res.latency_ms,
          }
          render_turn_artifacts(assistant_record)
          if res.followups:
            st.caption("Suggested follow-ups: " + " | ".join(res.followups[:3]))
          st.session_state["messages"].append(assistant_record)
        except Exception as exc:
          st.error(f"Conversational Analytics API error: {exc}")


if __name__ == "__main__":
  main()
