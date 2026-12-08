# Conversational Analytics Benchmark Suite (`benchmark/`)

> **Demo Disclaimer:** This is a **demo project** using **publicly available datasets and data** exclusively from Google BigQuery Public Datasets (`bigquery-public-data.crypto_bitcoin` and `bigquery-public-data.google_trends`). It contains no private, confidential, or customer data.

Everything related to Conversational Analytics over the root LookML semantic layer (`demo_conversational_analytics_model`) lives in this folder:

```text
benchmark/
├── ca_agent/     # Shared 4-part YAML system instructions & Looker-native agent payload
├── ca_app/       # App v1: Managed Conversational Analytics API (geminidataanalytics)
├── mcp_app/      # App v2: Direct Gemini + Official Looker MCP Toolbox (--prebuilt=looker)
├── adk_app/      # App v3: Multi-Agent Google ADK + Looker McpToolset + Gap Advisor
├── eval/         # 10-question progressive golden dataset (Q01–Q10) & 3-way eval runner
└── deploy/       # Cloud Run deploy script, Cloud Build & local 4-service docker-compose
```

## Quick Start (Run From Repo Root)

```bash
# 1. Dry-run schema & dataset validation (0 API calls)
python3 benchmark/eval/run_eval.py --backends ca_api,mcp,adk --dry-run

# 2. Run the 3-way live benchmark across Q01–Q10
python3 benchmark/eval/run_eval.py --backends ca_api,mcp,adk

# 3. Run all 3 apps + Looker MCP Toolbox locally via Docker Compose
docker compose -f benchmark/deploy/docker-compose.yml up --build

# 4. Deploy to Cloud Run (dry-run preview first)
PROJECT_ID=mlanciau-looker-project REGION=us-central1 ./benchmark/deploy/deploy_cloud_run.sh --dry-run
```

## App Guides
- **App v1 (Managed CA API):** [`ca_app/README.md`](ca_app/README.md)
- **App v2 (Direct Looker MCP):** [`mcp_app/README.md`](mcp_app/README.md)
- **App v3 (Multi-Agent ADK + MCP):** [`adk_app/README.md`](adk_app/README.md)
