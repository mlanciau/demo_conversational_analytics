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

## Live 4-Way Benchmark Results (`Q01`–`Q10`)

Executed live against the production LookML model (`demo_conversational_analytics_model`) using `gemini-2.5-flash` on Vertex AI (`us-central1`):
- **`ca_api`, `mcp`, `adk`:** December 7, 2026 (commit `38f58cf`, 30 runs)
- **`kc_ca`:** December 9, 2026 (commit `d51bb67`, 10 runs, `KC_MODE=dataplex_api` against `entryGroups/@looker` in `europe-west4` + `btc-trends-looker-glossary` in `global`)

Across all **40 live runs**: **39/40 automated passes, 0 runtime/tool errors, 0 Knowledge Catalog warnings, and 0 hallucinations.**

| Metric | App v1 (`ca_api`) | App v2 (`mcp`) | App v3 (`adk`) | App v4 (`kc_ca`) |
| :--- | :---: | :---: | :---: | :---: |
| **Automated pass rate** | 10/10 (100%) | 10/10 (100%) | 9/10 (90%) | 10/10 (100%) |
| **Strict audited accuracy** | 10/10 exact | 6/10 (4 partial) | 7/10 (2 partial, 1 fail) | 10/10 exact |
| **Tier 1–3 Explore routing (`Q01`–`Q08`)** | 8/8 (100%) | 8/8 (100%) | 8/8 (100%) | 8/8 (100%) |
| **Avg LookML field recall (`Q01`–`Q08`)** | 1.000 | 0.969 | 0.875 | 1.000 |
| **Tier 4 anti-hallucination (`Q09`–`Q10`)** | 2/2 (100%) | 2/2 (100%) | 2/2 (100%) | 2/2 (100%) |
| **Looker `/x/` audit links (`Q01`–`Q08`)** | 0/8 | 2/8 | 8/8 (100%) | 0/8 |
| **Min latency** | 9.12 s | **3.11 s** | 14.35 s | 9.85 s |
| **P50 latency** | 13.90 s | **11.59 s** | 18.95 s | 17.59 s |
| **Avg latency** | 16.91 s | **11.63 s** | 23.18 s | 17.80 s |
| **P90 latency** | 25.20 s | **17.95 s** | 35.86 s | 21.19 s |
| **Max latency** | 33.63 s | **18.95 s** | 47.15 s | 24.03 s |
| **Tier 1–3 (P50 / Avg / Max)** | 14.9 / 18.6 / 33.6 s | **12.1 / 13.4 / 19.0 s** | 21.5 / 25.1 / 47.2 s | 18.4 / 18.9 / 24.0 s |
| **Tier 4 (P50 / Avg / Max)** | 10.4 / 10.4 / 11.6 s | **4.4 / 4.4 / 5.8 s** | 15.3 / 15.3 / 16.3 s | 13.5 / 13.5 / 17.2 s |
| **Total 10-question wall time** | 169.1 s | **116.3 s** | 231.8 s | 178.0 s |

> *Note on run dates:* Because `kc_ca` ran two days after the 3-way baseline, rolling-window Bitcoin counts and daily Google Trends partitions shifted naturally while every LookML Explore, field set, filter, and rollup grain matched ground truth 10/10. Raw JSON outputs (`benchmark/eval/*_report.json`) are gitignored.

### `kc_ca` Stage-1 vs. Stage-2 Latency Split
On all 10 questions, `kc_ca` returned `kc_source=dataplex_api+business_glossary` with **5 synced `@looker` entries**, **4,500 chars** of `LookupContext` YAML, **10 live glossary terms**, and **0 warnings**:
- **Stage 1 — Knowledge Catalog (Dataplex REST):** `1.00 s` min / `1.97 s` P50 / **`1.94 s` avg** (`1.70 s` warm `Q02`–`Q10`) / `4.09 s` max (cold `Q01`) — `19.4 s` total.
- **Stage 2 — Managed Looker CA API:** `8.85 s` min / `15.84 s` P50 / **`15.85 s` avg** / `22.08 s` max — `158.5 s` total.

### Key Findings & Live SDK Fixes
- **Accuracy:** Both `ca_api` and `kc_ca` hit **10/10 strict exact** (`1.000` recall), including `OP^_RETURN` filter escaping (`Q08`) and `13 weeks ago for 13 weeks` + `is_complete_week = Yes` (`Q07`). `mcp` had 4 prompt-level slips (daily rows instead of rollup on `Q03`/`Q08`, 11 vs. 12 weeks on `Q07`, URL-only closing text on `Q05`). `adk` returned 8/8 clickable `/x/` links and LookML PDT blueprints on `Q09`/`Q10`, with 1 failure (`Q04`: invented `block_height`/`transaction_hash` silently dropped by Looker) and 2 partial slips (`Q07`, `Q08`).
- **MCP v2 SDK compatibility (`38f58cf`):** Added dual v1/v2 attribute lookup for `Tool.inputSchema`/`input_schema` and `CallToolResult.isError`/`is_error` in `mcp_app/mcp_client.py` after empty tool schemas caused `Q01` to hit the tool-round cap during smoke testing.
- **Dataplex gRPC 8 KB error-metadata limit (`d51bb67`):** Switched `CatalogServiceClient` and `BusinessGlossaryServiceClient` in `kc_ca_app/kc_client.py` and `kc_ca_app/setup_knowledge_catalog.py` to `transport="rest"` (and switched glossary upsert to a single `list_glossary_terms` fetch) because detailed Dataplex error payloads can exceed gRPC's 8 KB `grpc-status-details-bin` header limit.

---

## Scenario Comparison & Platform Limitations

All 4 scenarios enforce **strict LookML semantic-layer governance** (zero raw BigQuery SQL fallback), but each carries distinct hard platform limits and operational trade-offs:

| Scenario | Explore Scale | Hard Platform & API Limits | Architectural / Operational Limitations |
| :--- | :--- | :--- | :--- |
| **App v1 (`ca_api`)**<br>Managed CA API + Looker | **Max 5 Looker Explores** per agent/request | • **1 Explore per query** (no cross-Explore join; `QueryData` unsupported on Looker)<br>• **5,000 rows** / **3 MB** `DataResult` / **8,192 output tokens** (`MAX_TOKENS`) / max **3 retries**<br>• **30 QPM** chat quota per project & per user (8 quota units/chat)<br>• **1.9 MB** total Data Agent cap; **250 KB** API instruction cap (**4,800 chars** in Looker UI)<br>• LookML `parameter` filter-only fields unsupported; no pivots/custom fields in verified queries<br>• Private-IP Looker Core with **CMEK or VPC-SC** unsupported | • Public `:chat` streams omit client token `usage_metadata` (requires 60 s Cloud Monitoring DELTA buckets)<br>• Higher token volume (~43K tok/turn) & latency overhead from built-in Vega-Lite & multi-step scaffolding<br>• Single-chart focus (7 Vega types); forecasting/correlation require Python analysis or external tools |
| **App v2 (`mcp`)**<br>Gemini + Looker MCP Toolbox | **Unbounded** (dynamic `get_models` / `get_explores`) | • **1 Explore per `query`** call (no cross-Explore SQL join)<br>• Looker API query row limits (5,000 browser default) & instance concurrency/timeouts<br>• Tool-call round budget (`MCP_MAX_TOOL_ROUNDS`, default `12`) | • Wide catalogs add discovery round-trips & prompt tokens; higher risk of grain over-grouping (`Q03`, `Q08`), relative-date off-by-one (`Q07`), and Looker filter-escaping slips (`OP^_RETURN`)<br>• No built-in Vega-Lite charts, verified-query routing, or Python sandbox<br>• Must host & secure MCP Toolbox (`--prebuilt=looker`); shared API3 creds unless per-user `use_client_oauth` is configured<br>• Sensitive to MCP SDK schema shifts (e.g., `mcp` v2 `input_schema`/`is_error`) |
| **App v3 (`adk`)**<br>Multi-Agent ADK + Looker MCP | **Unbounded** via `McpToolset` | • **1 Explore per `query`** call; same Looker API row & timeout bounds as MCP<br>• Looker Query API silently drops invalid dimensions when valid measures exist (causes row collapse unless fields are verified first—observed on `Q04`)<br>• If wrapping CA API in ADK: `google-adk 2.15.1` `DataAgentToolset` omits per-request Looker credentials; outer `LlmAgent` adds +28% latency (use `BaseAgent` proxy instead) | • Highest latency (**18.95 s P50 / 23.18 s avg**) when sub-agent transfers run without `context_cache_config` and Explore schema caching<br>• Requires shared persistent `asyncio` event loop for `McpToolset` HTTP sessions<br>• Must operate both ADK runtime and MCP Toolbox + build custom chart rendering |
| **App v4 (`kc_ca`)**<br>CA API + Knowledge Catalog + Looker | **Max 5 Looker Explores** (inherits CA API cap) | • **Inherits all App v1 CA API limits** (5 Explores, 1 Explore/query, 5,000 rows, 30 QPM chat, no LookML `parameter` fields, no private-IP CMEK/VPC-SC)<br>• **`AgentContextReference` (`context_set_id`) not yet supported on `LookerExploreReferences`** in `geminidataanalytics` `v1`/`v1beta` (BigQuery/DBs only) — bridged via 2-stage `SearchEntries` + `LookupContext` + `GlossaryTerm` injection<br>• Dataplex `LookupContext` capped at **10 resources per call** & **same location** per request<br>• Dataplex **gRPC 8 KB error-metadata cap** (`grpc-status-details-bin`) — use `transport="rest"` (commit `d51bb67`)<br>• `GlossaryTerm` capped at **256 B** (`display_name`) / **5,000 B** (`description`) | • Adds Stage-1 serial latency (**+1.94 s avg** measured; **17.59 s P50 / 17.80 s avg** end-to-end) and extra prompt tokens before CA API executes (must bound with `context_budget` to stay within CA's 250 KB / 1.9 MB limits)<br>• Value depends on keeping Dataplex Business Glossary & Looker/BigQuery catalog entries curated and synced (`setup_knowledge_catalog.py`)<br>• Requires `dataplex.googleapis.com` + `roles/dataplex.catalogViewer` (or `catalogEditor` for glossary sync) |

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
