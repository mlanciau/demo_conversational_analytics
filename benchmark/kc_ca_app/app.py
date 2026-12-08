"""Streamlit UI for App v4: Managed CA API + Knowledge Catalog (Dataplex) + Looker.

Run locally:
  cd benchmark/kc_ca_app && pip install -r requirements.txt
  cp .env.example .env
  streamlit run app.py
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import pandas as pd
import streamlit as st
from dotenv import load_dotenv

from kc_client import KCCAConfig, KnowledgeCatalogLookerCAClient

load_dotenv()

BENCHMARK_ROOT = Path(__file__).resolve().parent.parent
GOLDEN_QUERIES_PATH = BENCHMARK_ROOT / "eval" / "golden_queries.json"


@st.cache_data
def load_golden_questions() -> list[dict[str, Any]]:
  if not GOLDEN_QUERIES_PATH.exists():
    return []
  data = json.loads(GOLDEN_QUERIES_PATH.read_text(encoding="utf-8"))
  return data.get("questions", [])


def render_turn_artifacts(turn: dict[str, Any]) -> None:
  kc = turn.get("kc_meta") or {}
  if kc:
    kc_ms = turn.get("kc_latency_ms", 0)
    ca_ms = turn.get("ca_latency_ms", 0)
    with st.expander(
        f"Knowledge Catalog Context ({kc.get('kc_source', 'n/a')} · "
        f"{len(kc.get('matched_entries', []))} entries · "
        f"{kc.get('glossary_terms_count', 0)} glossary terms · "
        f"KC {kc_ms} ms + CA {ca_ms} ms)",
        expanded=False,
    ):
      st.caption(f"Search query: `{kc.get('kc_query', '')}`")
      if kc.get("matched_entries"):
        st.markdown("**Discovered Catalog Entries**")
        st.dataframe(pd.DataFrame(kc["matched_entries"]), use_container_width=True)
      if kc.get("glossary_terms"):
        st.markdown("**Injected Business Glossary Terms**")
        st.dataframe(
            pd.DataFrame(
                [
                    {
                        "Term": t["display_name"],
                        "Origin": t.get("origin", ""),
                        "Definition": t["description"][:160],
                    }
                    for t in kc["glossary_terms"]
                ]
            ),
            use_container_width=True,
        )
      if kc.get("lookup_context_yaml"):
        st.markdown("**`LookupContext` YAML Payload**")
        st.code(kc["lookup_context_yaml"], language="yaml")
      if kc.get("warnings"):
        for w in kc["warnings"]:
          st.info(w)

  for idx, table in enumerate(turn.get("tables", [])):
    rows = table.get("rows") or []
    if rows:
      st.markdown(f"**Data Table {idx + 1}** (`{table.get('name', 'result')}`)")
      st.dataframe(pd.DataFrame(rows), use_container_width=True)

  for chart_spec in turn.get("vega_charts", []):
    try:
      st.vega_lite_chart(chart_spec, use_container_width=True)
    except Exception as exc:
      st.caption(f"Could not render Vega-Lite chart: {exc}")

  if turn.get("looker_queries"):
    with st.expander("Generated Looker Semantic Query", expanded=False):
      st.json(turn["looker_queries"])

  if turn.get("thoughts"):
    with st.expander("Agent Reasoning Trace", expanded=False):
      for step in turn["thoughts"]:
        st.markdown(f"- {step}")

  if turn.get("errors"):
    for err in turn["errors"]:
      st.error(err)


def main() -> None:
  st.set_page_config(
      page_title="Bitcoin x Trends — CA + Knowledge Catalog + Looker (v4)",
      page_icon="📚",
      layout="wide",
  )

  st.title("Bitcoin On-Chain x Google Trends — CA + Knowledge Catalog + Looker")
  st.caption(
      "App v4: Dataplex Knowledge Catalog (SearchEntries + LookupContext + Business Glossary) "
      "+ Managed Conversational Analytics API grounded strictly on 5 Looker Explores. "
      "Demo project on BigQuery Public Datasets only."
  )

  env_cfg = KCCAConfig.from_env()

  with st.sidebar:
    st.header("Knowledge Catalog + Looker Settings")
    gcp_project = st.text_input("GCP Project ID", value=env_cfg.ca.gcp_project_id)
    kc_mode = st.selectbox(
        "Knowledge Catalog Retrieval Mode",
        options=["dataplex_api", "dataplex_mcp", "local_glossary"],
        index=["dataplex_api", "dataplex_mcp", "local_glossary"].index(
            env_cfg.kc_mode
            if env_cfg.kc_mode in ("dataplex_api", "dataplex_mcp", "local_glossary")
            else "dataplex_api"
        ),
    )
    kc_glossary_id = st.text_input("Dataplex Glossary ID", value=env_cfg.kc_glossary_id)
    dataplex_mcp_url = st.text_input(
        "Dataplex MCP URL (when kc_mode=dataplex_mcp)",
        value=env_cfg.dataplex_mcp_url,
    )
    looker_uri = st.text_input("Looker Instance URI", value=env_cfg.ca.looker_instance_uri)
    looker_client_id = st.text_input(
        "Looker Client ID", value=env_cfg.ca.looker_client_id, type="password"
    )
    looker_client_secret = st.text_input(
        "Looker Client Secret", value=env_cfg.ca.looker_client_secret, type="password"
    )
    enable_dev_mode = st.toggle("Looker Development Mode", value=env_cfg.ca.enable_dev_mode)
    enable_python = st.toggle("Enable Python Analysis", value=env_cfg.ca.enable_python_analysis)

    st.divider()
    st.subheader("Progressive Benchmark (Q01–Q10)")
    questions = load_golden_questions()
    selected_prompt = ""
    for q in questions:
      badge = "🟢" if q["planned_in_lookml"] else "🟠 GAP"
      if st.button(
          f"{q['id']} {badge}: {q['question'][:48]}...",
          key=f"kc_bench_{q['id']}",
          use_container_width=True,
      ):
        selected_prompt = q["question"]

    if st.button("Clear Conversation", use_container_width=True):
      st.session_state["kc_messages"] = []
      st.rerun()

  if "kc_messages" not in st.session_state:
    st.session_state["kc_messages"] = []

  for msg in st.session_state["kc_messages"]:
    with st.chat_message(msg["role"]):
      st.markdown(msg["content"])
      if msg["role"] == "assistant":
        render_turn_artifacts(msg)

  user_input = st.chat_input(
      "Ask a question enriched by Knowledge Catalog + Looker (or pick Q01–Q10)..."
  )
  prompt = selected_prompt or user_input
  if not prompt:
    return

  st.session_state["kc_messages"].append({"role": "user", "content": prompt})
  with st.chat_message("user"):
    st.markdown(prompt)

  runtime_cfg = KCCAConfig(
      ca=env_cfg.ca,
      kc_mode=kc_mode,
      kc_project_id=gcp_project.strip(),
      kc_location=env_cfg.kc_location,
      kc_glossary_id=kc_glossary_id.strip(),
      kc_glossary_location=env_cfg.kc_glossary_location,
      dataplex_mcp_url=dataplex_mcp_url.strip(),
  )
  runtime_cfg.ca.gcp_project_id = gcp_project.strip()
  runtime_cfg.ca.looker_instance_uri = looker_uri.strip()
  runtime_cfg.ca.looker_client_id = looker_client_id.strip()
  runtime_cfg.ca.looker_client_secret = looker_client_secret.strip()
  runtime_cfg.ca.enable_dev_mode = enable_dev_mode
  runtime_cfg.ca.enable_python_analysis = enable_python

  with st.chat_message("assistant"):
    with st.spinner("Stage 1: Knowledge Catalog lookup -> Stage 2: Looker CA query..."):
      try:
        client = KnowledgeCatalogLookerCAClient(runtime_cfg)
        history = [
            {"role": m["role"], "content": m["content"]}
            for m in st.session_state["kc_messages"][:-1]
        ]
        res = client.ask(prompt, history=history)
        answer = res.answer_text or "_No text answer returned._"
        st.markdown(answer)
        st.caption(
            f"Total: {res.latency_ms:,} ms "
            f"(Knowledge Catalog: {res.kc_latency_ms:,} ms · "
            f"Looker CA: {res.ca_latency_ms:,} ms · "
            f"Source: `{res.kc_bundle.kc_source}`)"
        )

        record = {
            "role": "assistant",
            "content": answer,
            "tables": res.tables,
            "vega_charts": res.vega_charts,
            "looker_queries": res.looker_queries,
            "thoughts": res.thoughts,
            "errors": res.errors,
            "kc_latency_ms": res.kc_latency_ms,
            "ca_latency_ms": res.ca_latency_ms,
            "kc_meta": {
                "kc_source": res.kc_bundle.kc_source,
                "kc_query": res.kc_bundle.kc_query,
                "matched_entries": res.kc_bundle.matched_entries,
                "glossary_terms": res.kc_bundle.glossary_terms,
                "glossary_terms_count": len(res.kc_bundle.glossary_terms),
                "lookup_context_yaml": res.kc_bundle.lookup_context_yaml,
                "warnings": res.kc_bundle.warnings,
            },
        }
        render_turn_artifacts(record)
        st.session_state["kc_messages"].append(record)
      except Exception as exc:
        st.error(f"Knowledge Catalog + CA API request failed: {exc}")


if __name__ == "__main__":
  main()
