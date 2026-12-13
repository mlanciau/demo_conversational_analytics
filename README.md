# Bitcoin On-Chain Intelligence × Google Trends (Looker + BigQuery Demo)

> **Demo Disclaimer:** This is a **demo project** using **publicly available datasets and data** exclusively from Google BigQuery Public Datasets (`bigquery-public-data.crypto_bitcoin` and `bigquery-public-data.google_trends`). It contains no private, confidential, or customer data and is intended for demonstration and educational purposes only.

An enterprise-grade LookML semantic layer, native 4-tab executive dashboard, full-bleed **Looker Data App**, and **4 progressive Conversational Analytics applications** (Managed CA API, Direct Looker MCP Toolbox, Multi-Agent Google ADK + Looker MCP, and Managed CA API + Knowledge Catalog + Looker) benchmarked side-by-side on the same 10-question golden query suite — all grounded strictly on **two live, publicly available Google BigQuery Public Datasets**:

1. **`bigquery-public-data.crypto_bitcoin`** (`blocks`, `transactions`, and nested `ARRAY<RECORD>` `inputs`, `outputs`, `addresses`)
2. **`bigquery-public-data.google_trends`** (`international_top_terms`, `international_top_rising_terms`, `top_terms`, `top_rising_terms`)

---

## Architecture

```text
├── manifest.lkml                                     # Connection, dataset & visual drill constants
├── models/demo_conversational_analytics_model.model.lkml  # Datagroups & modular includes only
├── views/
│   ├── raw/                                          # 1:1 physical table & bridge mappings (PK first, no measures)
│   └── refined/                                      # Business logic, PoP engine, formatting & visual drills
├── explores/                                         # One modular Explore per file (7 Explores; Top 5 power CA)
├── tests/                                            # Automated LookML data integrity & anti-fanout tests
├── dashboards/
│   └── bitcoin_onchain_trends_demo.dashboard.lookml  # Native 4-tab executive dashboard (Dashboard ID 25)
├── apps/
│   └── bitcoin_intelligence_command_center/app.js    # Interactive Looker Data App source (Dashboard ID 26)
└── benchmark/                                        # All Conversational Analytics apps, agent config, eval & deploy
    ├── ca_agent/                                     # Looker-native Standalone CA Agent YAML & /x/<slug> seeds
    ├── ca_app/                                       # App v1: Managed Conversational Analytics API (geminidataanalytics)
    ├── mcp_app/                                      # App v2: Direct Gemini + Official Looker MCP Toolbox
    ├── adk_app/                                      # App v3: Multi-Agent Google ADK + Looker MCP + Gap Advisor
    ├── kc_ca_app/                                    # App v4: Managed CA API + Knowledge Catalog (Dataplex) + Looker
    ├── eval/                                         # 10-question progressive golden dataset & 4-way eval runner
    └── deploy/                                       # Cloud Run deploy script, Cloud Build & local docker-compose
```

---

## Conversational Analytics Benchmark (`benchmark/`)

All Conversational Analytics implementations, shared YAML governance rules, golden query dataset, evaluation harness, and deployment configs live under [`benchmark/`](benchmark/README.md). All four applications are grounded on the same **5 LookML Explores** (`btc_trends_pulse`, `btc_transactions`, `btc_blocks`, `gtrends_international_rising`, `gtrends_us_rising`) with **zero raw BigQuery SQL fallback** and evaluated against the exact same 10-question benchmark (`benchmark/eval/golden_queries.json`, Tier 1 Simple → Tier 4 Unplanned LookML Gaps):

| Version | Directory | Stack | Governance, Highlights & Key Limits |
| :--- | :--- | :--- | :--- |
| **App v1** | [`benchmark/ca_app/`](benchmark/ca_app/README.md) | Managed Google Cloud **Conversational Analytics API** (`geminidataanalytics` v1) + Streamlit | Turnkey managed BI chat & Vega-Lite charts. **Limits:** max **5 Looker Explores/agent**, 1 Explore/query, 5,000 rows, 30 QPM chat, no LookML `parameter` fields or private-IP CMEK/VPC-SC |
| **App v2** | [`benchmark/mcp_app/`](benchmark/mcp_app/README.md) | Direct **Gemini (`google-genai`)** + **Official Looker MCP Toolbox** (`--prebuilt=looker`) + Streamlit | No 5-Explore cap; full MCP tool transparency & `/x/<slug>` links. **Limits:** higher prompt/grain sensitivity, no built-in charts/sandbox, requires MCP sidecar & per-user OAuth for RLS |
| **App v3** | [`benchmark/adk_app/`](benchmark/adk_app/README.md) | **Multi-Agent Google ADK (`google-adk`)** + Looker `McpToolset` + FastAPI / ADK Web UI | 3 specialists (`looker_query_specialist`, `governed_stats_analyst`, `lookml_gap_advisor`). **Limits:** multi-hop latency without `context_cache_config`, Looker silent invalid-dimension drop, ADK + MCP ops |
| **App v4** | [`benchmark/kc_ca_app/`](benchmark/kc_ca_app/README.md) | **Knowledge Catalog (Dataplex)** (`SearchEntries` + `LookupContext` + Business Glossary) + **Managed CA API** + Looker | Hydrates `GlossaryTerm` & `LookupContext` YAML before Looker CA (REST transport). **Limits:** inherits CA's 5-Explore/30 QPM caps, `AgentContextReference` not yet on Looker, `LookupContext` 10-entry/same-location cap, gRPC 8 KB error-metadata cap (use REST), +1.94 s avg Stage-1 latency |

### Live 4-Way Benchmark Results (40 Runs, `Q01`–`Q10`)

Executed live against the production LookML model using `gemini-2.5-flash` on Vertex AI (`us-central1`) — `ca_api`, `mcp`, and `adk` on **Dec 7, 2026** (commit `38f58cf`), and `kc_ca` on **Dec 9, 2026** (commit `d51bb67`). Across all 40 runs: **39/40 automated passes, 0 runtime errors, 0 Knowledge Catalog warnings, and 0 hallucinations.**

| Metric | App v1 (`ca_api`) | App v2 (`mcp`) | App v3 (`adk`) | App v4 (`kc_ca`) |
| :--- | :---: | :---: | :---: | :---: |
| **Automated pass rate** | 10/10 (100%) | 10/10 (100%) | 9/10 (90%) | 10/10 (100%) |
| **Strict audited accuracy** | 10/10 exact | 6/10 (4 partial) | 7/10 (2 partial, 1 fail) | 10/10 exact |
| **Avg LookML field recall (`Q01`–`Q08`)** | 1.000 | 0.969 | 0.875 | 1.000 |
| **Tier 4 anti-hallucination (`Q09`–`Q10`)** | 2/2 (100%) | 2/2 (100%) | 2/2 (100%) | 2/2 (100%) |
| **Looker `/x/` audit links (`Q01`–`Q08`)** | 0/8 | 2/8 | 8/8 (100%) | 0/8 |
| **P50 / Avg latency** | 13.90 s / 16.91 s | **11.59 s / 11.63 s** | 18.95 s / 23.18 s | 17.59 s / 17.80 s |
| **P90 / Max latency** | 25.20 s / 33.63 s | **17.95 s / 18.95 s** | 35.86 s / 47.15 s | 21.19 s / 24.03 s |

`kc_ca` added a **+1.94 s average Stage-1 Knowledge Catalog tax** (`1.70 s` warm `Q02`–`Q10`, `4.09 s` cold `Q01`) to hydrate 5 live `@looker` entries and 10 Dataplex Business Glossary terms before Looker CA (`15.85 s` avg). Note: `kc_ca` runs Dataplex clients with `transport="rest"` because detailed Dataplex errors can exceed gRPC's 8 KB error-metadata limit (commit `d51bb67`).

See [`benchmark/README.md`](benchmark/README.md#live-4-way-benchmark-results-q01q10) for the full latency breakdown, live SDK fixes, and verified platform-limits matrix.

### Run the Full Stack Locally or Deploy to Cloud Run
- **Local 6-service stack** (Looker & Dataplex MCP Toolboxes + v1 + v2 + v3 + v4):
  ```bash
  docker compose -f benchmark/deploy/docker-compose.yml up --build
  ```
- **4-way benchmark evaluation (`Q01`–`Q10`):**
  ```bash
  python3 benchmark/eval/run_eval.py --backends ca_api,mcp,adk,kc_ca --dry-run
  python3 benchmark/eval/run_eval.py --backends ca_api,mcp,adk,kc_ca
  ```
- **Cloud Run deployment** (preview first with `--dry-run`):
  ```bash
  PROJECT_ID=mlanciau-looker-project REGION=us-central1 ./benchmark/deploy/deploy_cloud_run.sh --dry-run
  PROJECT_ID=mlanciau-looker-project REGION=us-central1 ./benchmark/deploy/deploy_cloud_run.sh --target all
  ```

---

## Key Looker & BigQuery Capabilities Demonstrated

- **Multi-Dataset Federation**: Joins Sunday-aligned weekly Bitcoin network telemetry (`crypto_bitcoin.blocks`) with deduplicated 30-day rolling international Google Trends Bitcoin signals (`google_trends.international_top_terms` + `international_top_rising_terms`) across 40+ countries using Looker Symmetric Aggregations.
- **BigQuery Partition Pruning**: `btc_transactions.explore.lkml` dynamically prunes `block_timestamp_month` partitions via Liquid `sql_always_where` so ad-hoc and Conversational Analytics queries stay fast and cost-controlled.
- **BigQuery Nested & Repeated Fields (`UNNEST`)**: `btc_transactions` exposes double-nested `ARRAY<RECORD>` `inputs`/`outputs` and `ARRAY<STRING>` `addresses` via native `LEFT JOIN UNNEST(...)`.
- **Dynamic Period-over-Period (PoP) Engine**: Single-view PoP comparisons (`Previous Period`, `Week`, `Month`, `Quarter`, `Year`) powering every KPI scorecard across all 4 dashboard tabs.
- **Visual Drilling & External Links**: Core measures provide one-click visual drill-downs (trend charts, category donuts, detail grids), and block heights, transaction hashes, and addresses deep-link to Mempool.space.
- **Automated LookML Data Tests**: Validates primary key uniqueness, symmetric aggregation anti-fanout behavior, block capacity bounds, and cross-dataset data freshness.

---

## Interactive Looker Data App (`Bitcoin Intelligence Command Center`)

In addition to the native 4-tab LookML dashboard (Dashboard ID `25`), this demo includes a full-bleed **Looker Data App** stored in version control at `apps/bitcoin_intelligence_command_center/app.js` and published to Dashboard ID `26` (inline extension `db::004edb6b-4134-44f2-b35b-9c8a6770c08c`, Looker Data Apps Toolkit `1.3.0` / Lit Web Components):

> **Deployment Note:** Inline Looker Data Apps execute from Looker's internal database (`db::...`), not directly from Git. After editing `apps/bitcoin_intelligence_command_center/app.js`, re-publish in place to extension `db::004edb6b-4134-44f2-b35b-9c8a6770c08c` / Dashboard ID `26`.

- **Default Dark Command Center + Light/Dark Theme Switch**: Adaptive CSS variables re-theme cards, KPI sparklines, Highcharts, and AG Grid seamlessly without refetching queries.
- **3 Interactive Views**: Executive Pulse, Transactions/Fees/Whales (live metric switcher + Whale Inspector drawer), and UTXO & 5 Halving Eras (BigQuery `UNNEST`).

---

## Native Dashboard Overview (`bitcoin_onchain_trends_demo`)

| Tab | Focus | Data Sources |
| :--- | :--- | :--- |
| **1. Executive Pulse** | 52-week Bitcoin transactions vs. Global Google Search correlation, search intent mix, top 15 markets | `crypto_bitcoin.blocks` × `google_trends` |
| **2. Transactions, Fees & Whales** | Daily BTC settlement volume vs. sat/vB fee rate, value & fee priority tiers, >=100 BTC whale tracker | `crypto_bitcoin.transactions` |
| **3. UTXO & Network Capacity** | Taproot/SegWit output script share & BTC volume via `UNNEST`, 5 halving eras, top active recipient addresses | `crypto_bitcoin.transactions` (`UNNEST`) + `blocks` |
| **4. Global Search Radar** | World choropleth heatmap (40+ countries), breakout rising markets, 52-week country comparison, US DMA context | `google_trends` (International & US) |
