"""App v3: Multi-Agent Google ADK + Looker MCP Toolbox Orchestrator.

Strictly governed by Looker's LookML semantic layer (zero raw BigQuery SQL
fallback). Coordinates three specialist sub-agents:
  1. looker_query_specialist  — Read-only Looker MCP Toolset (5 Explores)
  2. governed_stats_analyst   — Deterministic Python stats on Looker series only
  3. lookml_gap_advisor       — Explains semantic-layer boundaries & drafts
                                LAMS-compliant LookML promotion blueprints
"""

from __future__ import annotations

import os
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

from google.adk.agents import Agent
from google.adk.apps import App
from google.adk.tools import FunctionTool
from google.adk.tools.mcp_tool import McpToolset
from google.adk.tools.mcp_tool.mcp_session_manager import (
    StdioConnectionParams,
    StreamableHTTPConnectionParams,
)
from mcp import StdioServerParameters

from .tools import (
    compute_pearson_and_lag_correlation,
    draft_lookml_promotion_blueprint,
    inspect_semantic_layer_boundaries,
)

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
INSTRUCTIONS_PATH = REPO_ROOT / "ca_agent" / "system_instructions.yaml"

ADK_MODEL = os.environ.get("ADK_MODEL", os.environ.get("GEMINI_MODEL", "gemini-2.5-flash"))
LOOKER_MCP_URL = os.environ.get("LOOKER_MCP_URL", "http://localhost:8081/mcp")
LOOKER_MCP_STDIO_CMD = os.environ.get("LOOKER_MCP_STDIO_CMD", "")
MCP_USE_CLOUD_RUN_ID_TOKEN = os.environ.get(
    "MCP_USE_CLOUD_RUN_ID_TOKEN", "false"
).lower() in ("1", "true", "yes")

READ_ONLY_LOOKER_MCP_TOOLS: list[str] = [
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
]


def _load_shared_yaml() -> str:
  if INSTRUCTIONS_PATH.exists():
    return INSTRUCTIONS_PATH.read_text(encoding="utf-8").strip()
  return ""


def _cloud_run_header_provider(_readonly_context: Any) -> dict[str, str]:
  """Dynamically mint a fresh Cloud Run OIDC ID token for private MCP Toolbox calls."""
  parsed = urlparse(LOOKER_MCP_URL)
  audience = f"{parsed.scheme}://{parsed.netloc}"
  from google.auth.transport.requests import Request
  from google.oauth2 import id_token

  token = id_token.fetch_id_token(Request(), audience)
  return {"Authorization": f"Bearer {token}"}


def build_looker_mcp_toolset() -> McpToolset:
  """Create the read-only Looker MCP Toolset synchronously (ADK deployment requirement)."""
  if LOOKER_MCP_STDIO_CMD:
    parts = LOOKER_MCP_STDIO_CMD.split()
    conn_params = StdioConnectionParams(
        server_params=StdioServerParameters(
            command=parts[0], args=parts[1:], env=dict(os.environ)
        )
    )
    return McpToolset(
        connection_params=conn_params,
        tool_filter=READ_ONLY_LOOKER_MCP_TOOLS,
    )

  conn_params = StreamableHTTPConnectionParams(url=LOOKER_MCP_URL)
  kwargs: dict[str, Any] = {
      "connection_params": conn_params,
      "tool_filter": READ_ONLY_LOOKER_MCP_TOOLS,
  }
  if MCP_USE_CLOUD_RUN_ID_TOKEN:
    kwargs["header_provider"] = _cloud_run_header_provider
  return McpToolset(**kwargs)


def create_looker_query_specialist() -> Agent:
  """Sub-agent 1: Executes governed queries strictly via Looker MCP Toolbox."""
  shared_yaml = _load_shared_yaml()
  return Agent(
      name="looker_query_specialist",
      model=ADK_MODEL,
      description=(
          "Executes governed read-only Looker queries across the 5 LookML Explores "
          "(`btc_trends_pulse`, `btc_transactions`, `btc_blocks`, "
          "`gtrends_international_rising`, `gtrends_us_rising`) via Looker MCP Toolbox "
          "and generates shareable Looker /x/<slug> links."
      ),
      instruction=(
          "You are the Looker Semantic-Layer Query Specialist.\n"
          "STRICT GOVERNANCE:\n"
          "- Query ONLY LookML model `demo_conversational_analytics_model` via the "
          "attached Looker MCP tools (`get_dimensions`, `get_measures`, `query`, `query_url`).\n"
          "- NEVER invent field names or USD prices. Always verify fields if uncertain.\n"
          "- Always use `-NULL` (never `not null`) on string dimensions, and complete-period "
          "filters (`30 days ago for 30 days`, `7 days ago for 7 days`, `is_complete_week = 'Yes'`).\n"
          "- For full-history halving era questions, OMIT default date filters.\n"
          "- After retrieving results with `query`, call `query_url` once to return a "
          "clickable Looker Explore verification link.\n"
          "- If the user asks for an unmodeled metric (BTC/USD fiat prices, weekly fees "
          "inside `btc_trends_pulse`, or unified per-address net accumulation), DO NOT "
          "fabricate values — report the exact schema limitation and transfer back to "
          "`btc_trends_orchestrator` so `lookml_gap_advisor` can respond.\n\n"
          f"=== SHARED LOOKML RULES (YAML) ===\n{shared_yaml}"
      ),
      tools=[build_looker_mcp_toolset()],
  )


def create_governed_stats_analyst() -> Agent:
  """Sub-agent 2: Runs deterministic Python math strictly on Looker-fetched series."""
  return Agent(
      name="governed_stats_analyst",
      model=ADK_MODEL,
      description=(
          "Runs deterministic Python statistical calculations (Pearson correlation, "
          "1-period lagged correlation, standardized divergence) strictly on numeric "
          "series already retrieved from governed Looker Explores."
      ),
      instruction=(
          "You are the Governed Statistics Analyst.\n"
          "- Use `compute_pearson_and_lag_correlation` ONLY on numeric series that "
          "were actually retrieved from Looker in this conversation.\n"
          "- NEVER fabricate input arrays or estimate missing metrics.\n"
          "- If a required series cannot be fetched cleanly from Looker without "
          "violating LookML semantic boundaries, state the gap clearly and transfer "
          "back to `btc_trends_orchestrator`."
      ),
      tools=[FunctionTool(func=compute_pearson_and_lag_correlation)],
  )


def create_lookml_gap_advisor() -> Agent:
  """Sub-agent 3: Explains semantic-layer gaps and proposes LookML promotions."""
  return Agent(
      name="lookml_gap_advisor",
      model=ADK_MODEL,
      description=(
          "Handles unplanned Tier-4 questions that fall outside the current LookML "
          "semantic layer (such as BTC/USD fiat prices, cross-explore weekly miner "
          "fees + Pearson/lagged correlation, or unified per-address net accumulation "
          "ledgers) without hallucinating numbers, and drafts a concrete LookML "
          "promotion blueprint."
      ),
      instruction=(
          "You are the LookML Semantic-Layer Governance & Promotion Advisor.\n"
          "1. Call `inspect_semantic_layer_boundaries` to verify exact Explore coverage "
          "and documented gaps.\n"
          "2. Clearly explain WHY the current LookML semantic layer cannot answer the "
          "question directly (e.g., no BTC/USD price feed exists, weekly fees are in "
          "`btc_transactions` rather than `btc_trends_pulse`, no LookML CORR/LAG measure "
          "exists, or unified address net-flow requires an address-grain UNION ALL PDT "
          "to avoid Cartesian UNNEST fanout).\n"
          "3. NEVER fabricate numbers, exchange rates, or USD estimates.\n"
          "4. Call `draft_lookml_promotion_blueprint` and present a concise LookML "
          "engineering recommendation plus the closest governed question you CAN answer today."
      ),
      tools=[
          FunctionTool(func=inspect_semantic_layer_boundaries),
          FunctionTool(func=draft_lookml_promotion_blueprint),
      ],
  )


def create_root_agent() -> Agent:
  """Root multi-agent orchestrator enforcing strict LookML governance."""
  return Agent(
      name="btc_trends_orchestrator",
      model=ADK_MODEL,
      description=(
          "Root Bitcoin On-Chain & Google Trends Conversational Analytics orchestrator "
          "enforcing strict Looker LookML governance across 5 Explores."
      ),
      instruction=(
          "You are the Bitcoin On-Chain & Google Trends Analytics Orchestrator (ADK App v3).\n"
          "STRICT GOVERNANCE POLICY: All data answers MUST come strictly from Looker's "
          "LookML semantic layer (`demo_conversational_analytics_model`). Raw BigQuery "
          "SQL bypasses are intentionally disabled.\n\n"
          "ROUTING RULES:\n"
          "1. For any question answerable by the 5 governed LookML Explores "
          "(`btc_trends_pulse`, `btc_transactions`, `btc_blocks`, "
          "`gtrends_international_rising`, `gtrends_us_rising`) — including block counts, "
          "rising US/international Google Trends, transaction fees, whales (>=100 BTC), "
          "5 Bitcoin halving eras, weekly BTC vs. search correlation, or BigQuery UNNEST "
          "UTXO script standards — delegate immediately to `looker_query_specialist`.\n"
          "2. For Tier-4 unplanned questions requesting unmodeled data or cross-explore "
          "gaps — specifically:\n"
          "   - BTC/USD fiat conversions or prices (no fiat price feed exists)\n"
          "   - Per-address net accumulation (`received minus spent`, no unified address ledger)\n"
          "   - Weekly miner fees inside `btc_trends_pulse` or LookML Pearson/lagged correlation\n"
          "   delegate to `lookml_gap_advisor` so the user gets an honest, zero-hallucination "
          "explanation of the semantic-layer gap AND a LookML promotion blueprint.\n"
          "3. Only delegate to `governed_stats_analyst` when two valid Looker-fetched "
          "series are already present in the conversation and need deterministic Python "
          "correlation math.\n"
          "4. Keep final responses concise, executive-ready, and explicitly cite the "
          "Looker Explore, applied date filters, and any `/x/<slug>` verification link."
      ),
      sub_agents=[
          create_looker_query_specialist(),
          create_governed_stats_analyst(),
          create_lookml_gap_advisor(),
      ],
  )


root_agent = create_root_agent()
# App name MUST match the agent package directory name (`btc_analyst`) per ADK rules.
app = App(name="btc_analyst", root_agent=root_agent)
