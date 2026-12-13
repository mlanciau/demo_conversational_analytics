# App v4: Managed CA API + Knowledge Catalog (Dataplex) + Looker

> **Demo Disclaimer:** This is a **demo project** using **publicly available datasets and data** exclusively from Google BigQuery Public Datasets (`bigquery-public-data.crypto_bitcoin` and `bigquery-public-data.google_trends`). It contains no private, confidential, or customer data.

## Architecture

App v4 adds a **Knowledge Catalog (Dataplex Universal Catalog)** enrichment layer in front of **Google Cloud's Managed Conversational Analytics API (`geminidataanalytics` v1)** and **Looker's LookML semantic layer** (`demo_conversational_analytics_model`), with **zero raw BigQuery SQL fallback**:

```text
User Question (Q01–Q10)
        │
        ▼
┌───────────────────────────────────────────────────────────────┐
│ Stage 1: Knowledge Catalog Enrichment (Dataplex v1 / MCP)     │
│  • SearchEntries(semantic_search=True) -> discovers catalog   │
│    entries, lineage, and data assets                          │
│  • LookupContext(format="yaml") -> fetches LLM-ready metadata │
│  • BusinessGlossaryService -> hydrates GlossaryTerms          │
│    (supports native Dataplex API or MCP --prebuilt=dataplex)  │
└───────────────────────────────┬───────────────────────────────┘
                                │ Enriched gda.Context:
                                │  • LookerExploreReferences (5 Explores)
                                │  • system_instruction + LookupContext YAML
                                │  • native gda.GlossaryTerm list
                                │  • 5 verified LookerGoldenQuery seeds
                                ▼
┌───────────────────────────────────────────────────────────────┐
│ Stage 2: Managed Conversational Analytics API + Looker        │
│  • DataChatServiceClient.chat() strictly via LookML Explores  │
│  • Returns answer, Looker query, tables, Vega-Lite charts,    │
│    and split latency telemetry (kc_latency_ms + ca_latency_ms)│
└───────────────────────────────────────────────────────────────┘
```

### Why Test This Scenario Against v1 (`ca_api`), v2 (`mcp`), and v3 (`adk`)?
- **Enterprise Governance Grounding:** Combines Looker's deterministic LookML formulas with Knowledge Catalog's enterprise **Business Glossary** (`geminidataanalytics.GlossaryTerm`) and **`LookupContext` metadata** (descriptions, lineage, usage patterns).
- **Measured Latency Tax:** Separately measures `kc_latency_ms` (Knowledge Catalog retrieval) vs. `ca_latency_ms` (Managed CA + Looker execution) so teams can quantify the exact latency vs. semantic-grounding trade-off.
- **Two Retrieval Modes:** Supports both direct **Dataplex v1 Python API** (`KC_MODE=dataplex_api`, configured with `transport="rest"`) and official **MCP Toolbox `--prebuilt=dataplex`** (`KC_MODE=dataplex_mcp`).

---

## Quick Start

### 1. Optional: Provision the Domain Business Glossary in Knowledge Catalog
```bash
# Enable Dataplex API if not already enabled
gcloud services enable dataplex.googleapis.com --project="mlanciau-looker-project"

# Preview glossary & 10 domain terms without writing to GCP
python3 benchmark/kc_ca_app/setup_knowledge_catalog.py --dry-run

# Create / sync glossary 'btc-trends-looker-glossary' in Knowledge Catalog
GCP_PROJECT_ID=mlanciau-looker-project python3 benchmark/kc_ca_app/setup_knowledge_catalog.py
```

### 2. Run the Streamlit Chat App Locally
```bash
cd benchmark/kc_ca_app
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
# Edit .env with GCP_PROJECT_ID, LOOKER_CLIENT_ID, and LOOKER_CLIENT_SECRET
streamlit run app.py
```

### 3. Run in the 4-Way Benchmark Harness
```bash
# Dry-run schema check across all 4 scenarios (0 API calls)
python3 benchmark/eval/run_eval.py --backends ca_api,mcp,adk,kc_ca --dry-run

# Run App v4 alone (with KC_MODE=dataplex_api or KC_MODE=dataplex_mcp)
python3 benchmark/eval/run_eval.py --backends kc_ca

# Full 4-way side-by-side benchmark
python3 benchmark/eval/run_eval.py --backends ca_api,mcp,adk,kc_ca
```

---

## Live Benchmark Result (Dec 9, 2026)

Executed across `Q01`–`Q10` at commit `d51bb67` (`KC_MODE=dataplex_api`, `gemini-2.5-flash`, `entryGroups/@looker` in `europe-west4` + `btc-trends-looker-glossary` in `global`):

- **Accuracy:** **10/10** automated pass, **10/10** strict audited exact, **1.000** avg LookML field recall (`Q01`–`Q08`), **2/2** Tier-4 anti-hallucination (`Q09`–`Q10`), **0** errors, **0** KC warnings.
- **Retrieved context (every question):** `5` synced `@looker` entries, `4,500` chars `LookupContext` YAML, `10` live Dataplex Business Glossary terms (`kc_source=dataplex_api+business_glossary`).

| Stage | Min | P50 | Avg | Max | Total (10 Q) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Stage 1: Knowledge Catalog (`kc_latency_ms`)** | 1.00 s | 1.97 s | 1.94 s (`1.70 s` warm `Q02`–`Q10`) | 4.09 s (cold `Q01`) | 19.4 s |
| **Stage 2: Looker CA API (`ca_latency_ms`)** | 8.85 s | 15.84 s | 15.85 s | 22.08 s | 158.5 s |
| **End-to-end (`kc_ca`)** | 9.85 s | 17.59 s | 17.80 s | 24.03 s | 178.0 s |

See [`benchmark/README.md`](../README.md#live-4-way-benchmark-results-q01q10) for the full 4-way comparison against `ca_api`, `mcp`, and `adk`.

---

## Known Limitations (CA API + Knowledge Catalog + Looker)
- **Inherits all Managed CA API + Looker limits:** Max **5 Looker Explores** per agent/request, single-Explore query execution, no LookML `parameter` filter-only fields, **5,000-row** / **3 MB** / **8,192-token** caps, **30 QPM** chat quota, and no private-IP Looker Core with CMEK/VPC-SC.
- **No native `AgentContextReference` (`context_set_id`) on Looker yet:** In `geminidataanalytics` `v1`/`v1beta`, `AgentContextReference` is supported on BigQuery, AlloyDB, Cloud SQL, and Spanner—**not** on `LookerExploreReferences`—requiring App v4's two-stage bridge (`SearchEntries` + `LookupContext` + `BusinessGlossaryService` -> `system_instruction` + native `GlossaryTerm`s).
- **Dataplex Knowledge Catalog API caps:** `LookupContextRequest` accepts at most **10 resources per call**, and every resource in a single call must share the **same location** (handled by location grouping in `kc_client.py`); `GlossaryTerm` fields are limited to **256 bytes** (`display_name`) and **5,000 bytes** (`description`).
- **Dataplex gRPC 8 KB error-metadata limit (use REST transport):** Default gRPC calls on `CatalogServiceClient` and `BusinessGlossaryServiceClient` can fail when Dataplex returns detailed error metadata exceeding gRPC's 8 KB `grpc-status-details-bin` header ceiling. Both `kc_client.py` and `setup_knowledge_catalog.py` explicitly pass `transport="rest"` (and `setup_knowledge_catalog.py` lists existing terms once before upserting) as of commit `d51bb67`.
- **Added Stage-1 latency & context budget pressure:** Pre-query Knowledge Catalog RPCs add serial latency (`kc_latency_ms`: **+1.94 s avg**, `1.70 s` warm `Q02`–`Q10`, `4.09 s` cold `Q01` in the Dec 9 live run) and extra prompt tokens; `KC_CONTEXT_BUDGET_CHARS` must remain bounded to stay well under CA API's 250 KB instruction / 1.9 MB agent limit.
- **Catalog curation & governance prerequisites:** Requires `dataplex.googleapis.com`, IAM `roles/dataplex.catalogViewer` (or `catalogEditor` for `setup_knowledge_catalog.py`), and ongoing sync between LookML changes and Knowledge Catalog glossaries/entries.
