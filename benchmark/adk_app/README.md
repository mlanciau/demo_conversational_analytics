# App v3: Multi-Agent Google ADK + Looker MCP Toolbox

> **Demo Disclaimer:** This is a **demo project** using **publicly available datasets and data** exclusively from Google BigQuery Public Datasets (`bigquery-public-data.crypto_bitcoin` and `bigquery-public-data.google_trends`). It contains no private, confidential, or customer data.

## Multi-Agent Architecture (Strict LookML Governance)
App v3 uses **Google Agent Development Kit (`google-adk`)** connected to **Looker MCP Toolbox** (`--prebuilt=looker`) with **zero raw BigQuery SQL fallback**:

```text
User Question (Q01–Q10)
        │
        ▼
┌──────────────────────────────────────────┐
│  root_agent: btc_trends_orchestrator     │
└──────┬───────────────────┬───────────────┘
       │                   │                    │
       ▼                   ▼                    ▼
looker_query_specialist   governed_stats_      lookml_gap_advisor
  (McpToolset -> Looker    analyst              (inspect_semantic_layer_boundaries
   read-only tools only)   (Python Pearson /     + draft_lookml_promotion_blueprint
   Q01–Q08 + /x/<slug>      lag-1 math ONLY      for Tier-4 gaps Q09 & Q10 —
   verification links)      on Looker series)    zero fabricated USD/metrics!)
```

## Run Locally
1. Start Looker MCP Toolbox (`--prebuilt=looker`, port `8081`) — see `benchmark/deploy/docker-compose.yml` or `benchmark/mcp_app/README.md`.
2. Launch the built-in **ADK Web UI**:
   ```bash
   cd benchmark/adk_app
   python3 -m venv .venv && source .venv/bin/activate
   pip install -r requirements.txt
   cp .env.example .env
   adk web .
   ```
   Or start the Cloud Run FastAPI + Web UI server directly (from `benchmark/`):
   ```bash
   cd benchmark && uvicorn adk_app.server:app --host 0.0.0.0 --port 8080
   ```

## Known Limitations (Multi-Agent Google ADK + Looker MCP)
- **Multi-agent latency & uncached prefix tax:** Each sub-agent transfer (`btc_trends_orchestrator` -> specialist) swaps system instructions and tool declarations, making ADK the slowest architecture in our live run (**18.95 s P50 / 23.18 s avg**, `47.2 s` cold start on `Q01`) unless `context_cache_config` and Explore schema caching are enabled.
- **Looker silent dimension-drop trap:** If `looker_query_specialist` guesses an invalid dimension alongside valid measures (observed on `adk:Q04` with `block_height`/`transaction_hash`), Looker silently drops the invalid dimensions and collapses rows into 1 aggregate—strict `get_dimensions`/`get_measures` verification before `query` is mandatory.
- **Do not wrap CA API in an outer `LlmAgent` for single-source Looker chat:** Empirical testing shows an outer ADK `LlmAgent` over CA API adds +28% latency and double-LLM billing (use a zero-LLM `BaseAgent` proxy instead; note `google-adk 2.15.1` `DataAgentToolset` also omits per-request Looker credentials).
- **Async `McpToolset` lifecycle & operational footprint:** Requires a shared persistent `asyncio` event loop across batch turns to avoid HTTP session cleanup warnings, plus operating both the ADK runtime and the MCP Toolbox server (and custom chart rendering).
