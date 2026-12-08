# Conversational Analytics Benchmark Suite (`benchmark/`)

> **Demo Disclaimer:** This is a **demo project** using **publicly available datasets and data** exclusively from Google BigQuery Public Datasets (`bigquery-public-data.crypto_bitcoin` and `bigquery-public-data.google_trends`). It contains no private, confidential, or customer data.

Everything related to Conversational Analytics over the root LookML semantic layer (`demo_conversational_analytics_model`) lives in this folder:

```text
benchmark/
├── ca_agent/     # Shared 4-part YAML system instructions & Looker-native agent payload
├── ca_app/       # App v1 (ca_api): Managed Conversational Analytics API (geminidataanalytics)
├── mcp_app/      # App v2 (mcp):    Direct Gemini + Official Looker MCP Toolbox (--prebuilt=looker)
├── adk_app/      # App v3 (adk):    Multi-Agent Google ADK + Looker McpToolset + Gap Advisor
├── kc_ca_app/    # App v4 (kc_ca):  Managed CA API + Knowledge Catalog (Dataplex) + Looker
├── eval/         # 10-question progressive golden dataset (Q01–Q10) & 4-way eval runner
└── deploy/       # Cloud Run deploy script, Cloud Build & local 6-service docker-compose
```

---

## Scenario Comparison & Platform Limitations

All 4 scenarios enforce **strict LookML semantic-layer governance** (zero raw BigQuery SQL fallback), but each carries distinct hard platform limits and operational trade-offs:

| Scenario | Explore Scale | Hard Platform & API Limits | Architectural / Operational Limitations |
| :--- | :--- | :--- | :--- |
| **App v1 (`ca_api`)**<br>Managed CA API + Looker | **Max 5 Looker Explores** per agent/request | • **1 Explore per query** (no cross-Explore join; `QueryData` unsupported on Looker)<br>• **5,000 rows** / **3 MB** `DataResult` / **8,192 output tokens** (`MAX_TOKENS`) / max **3 retries**<br>• **30 QPM** chat quota per project & per user (8 quota units/chat)<br>• **1.9 MB** total Data Agent cap; **250 KB** API instruction cap (**4,800 chars** in Looker UI)<br>• LookML `parameter` filter-only fields unsupported; no pivots/custom fields in verified queries<br>• Private-IP Looker Core with **CMEK or VPC-SC** unsupported | • Public `:chat` streams omit client token `usage_metadata` (requires 60 s Cloud Monitoring DELTA buckets)<br>• Higher token volume (~43K tok/turn) & latency overhead from built-in Vega-Lite & multi-step scaffolding<br>• Single-chart focus (7 Vega types); forecasting/correlation require Python analysis or external tools |
| **App v2 (`mcp`)**<br>Gemini + Looker MCP Toolbox | **Unbounded** (dynamic `get_models` / `get_explores`) | • **1 Explore per `query`** call (no cross-Explore SQL join)<br>• Looker API query row limits (5,000 browser default) & instance concurrency/timeouts<br>• Tool-call round budget (`MCP_MAX_TOOL_ROUNDS`, default `12`) | • Wide catalogs add discovery round-trips & prompt tokens; higher risk of grain over-grouping (`Q03`, `Q08`), relative-date off-by-one (`Q07`), and Looker filter-escaping slips (`OP^_RETURN`)<br>• No built-in Vega-Lite charts, verified-query routing, or Python sandbox<br>• Must host & secure MCP Toolbox (`--prebuilt=looker`); shared API3 creds unless per-user `use_client_oauth` is configured<br>• Sensitive to MCP SDK schema shifts (e.g., `mcp` v2 `input_schema`/`is_error`) |
| **App v3 (`adk`)**<br>Multi-Agent ADK + Looker MCP | **Unbounded** via `McpToolset` | • **1 Explore per `query`** call; same Looker API row & timeout bounds as MCP<br>• Looker Query API silently drops invalid dimensions when valid measures exist (causes row collapse unless fields are verified first—observed on `Q04`)<br>• If wrapping CA API in ADK: `google-adk 2.15.1` `DataAgentToolset` omits per-request Looker credentials; outer `LlmAgent` adds +28% latency (use `BaseAgent` proxy instead) | • Highest latency (**18.95 s P50 / 23.18 s avg**) when sub-agent transfers run without `context_cache_config` and Explore schema caching<br>• Requires shared persistent `asyncio` event loop for `McpToolset` HTTP sessions<br>• Must operate both ADK runtime and MCP Toolbox + build custom chart rendering |
| **App v4 (`kc_ca`)**<br>CA API + Knowledge Catalog + Looker | **Max 5 Looker Explores** (inherits CA API cap) | • **Inherits all App v1 CA API limits** (5 Explores, 1 Explore/query, 5,000 rows, 30 QPM chat, no LookML `parameter` fields, no private-IP CMEK/VPC-SC)<br>• **`AgentContextReference` (`context_set_id`) not yet supported on `LookerExploreReferences`** in `geminidataanalytics` `v1`/`v1beta` (BigQuery/DBs only) — bridged via 2-stage `SearchEntries` + `LookupContext` + `GlossaryTerm` injection<br>• Dataplex `LookupContext` capped at **10 resources per call** & **same location** per request<br>• `GlossaryTerm` capped at **256 B** (`display_name`) / **5,000 B** (`description`) | • Adds Stage-1 serial latency (`kc_latency_ms`) and extra prompt tokens before CA API executes (must bound with `context_budget` to stay within CA's 250 KB / 1.9 MB limits)<br>• Value depends on keeping Dataplex Business Glossary & Looker/BigQuery catalog entries curated and synced (`setup_knowledge_catalog.py`)<br>• Requires `dataplex.googleapis.com` + `roles/dataplex.catalogViewer` (or `catalogEditor` for glossary sync) |

---

## Quick Start (Run From Repo Root)

```bash
# 1. Dry-run schema & dataset validation across all 4 scenarios (0 API calls)
python3 benchmark/eval/run_eval.py --backends ca_api,mcp,adk,kc_ca --dry-run

# 2. Optional: provision domain Business Glossary in Knowledge Catalog (Dataplex)
python3 benchmark/kc_ca_app/setup_knowledge_catalog.py --dry-run
GCP_PROJECT_ID=mlanciau-looker-project python3 benchmark/kc_ca_app/setup_knowledge_catalog.py

# 3. Run the 4-way live benchmark across Q01–Q10
python3 benchmark/eval/run_eval.py --backends ca_api,mcp,adk,kc_ca

# 4. Run all 4 apps + Looker & Dataplex MCP Toolboxes locally via Docker Compose
docker compose -f benchmark/deploy/docker-compose.yml up --build

# 5. Deploy to Cloud Run (dry-run preview first)
PROJECT_ID=mlanciau-looker-project REGION=us-central1 ./benchmark/deploy/deploy_cloud_run.sh --dry-run
```

## App Guides
- **App v1 (`ca_api`) — Managed CA API + Looker:** [`ca_app/README.md`](ca_app/README.md)
- **App v2 (`mcp`) — Direct Gemini + Looker MCP:** [`mcp_app/README.md`](mcp_app/README.md)
- **App v3 (`adk`) — Multi-Agent ADK + Looker MCP:** [`adk_app/README.md`](adk_app/README.md)
- **App v4 (`kc_ca`) — CA API + Knowledge Catalog (Dataplex) + Looker:** [`kc_ca_app/README.md`](kc_ca_app/README.md)
