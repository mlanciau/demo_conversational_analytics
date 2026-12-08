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
