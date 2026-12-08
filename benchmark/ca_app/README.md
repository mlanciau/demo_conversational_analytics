# Conversational Analytics App (v1) & Progressive Golden Query Benchmark

> **Demo Disclaimer:** This is a **demo project** built exclusively on **publicly available datasets and data** from Google BigQuery Public Datasets (`bigquery-public-data.crypto_bitcoin` and `bigquery-public-data.google_trends`). It contains no private, confidential, or customer data and is intended for demonstration and educational purposes only.

This folder pairs a lightweight **Python Conversational Analytics web app** (`benchmark/ca_app/`) with a **Looker-native Standalone CA Agent config** (`benchmark/ca_agent/`) and a **10-question progressive benchmark suite** (`benchmark/eval/`), all grounded on the 5 LookML Explores in `demo_conversational_analytics_model`:

1. `btc_trends_pulse` — Weekly Bitcoin throughput & congestion × global Google Trends search momentum
2. `btc_transactions` — Partition-pruned daily transactions, sat/vB fees, whales (`>=100 BTC`), and BigQuery nested `UNNEST` UTXO flows
3. `btc_blocks` — Full-history Bitcoin blocks & all 5 Halving Eras (2009–Present)
4. `gtrends_international_rising` — Fastest-rising international Google Search terms across countries & regions
5. `gtrends_us_rising` — Fastest-rising US Google Search terms across 210 Nielsen DMAs

---

## Quick Start — Python Chat App (`ca_app/`)

### 1. Prerequisites
- Enable the Conversational Analytics API in your Google Cloud project:
  ```bash
  gcloud services enable geminidataanalytics.googleapis.com --project="YOUR_GCP_PROJECT_ID"
  ```
- Authenticate locally with Application Default Credentials:
  ```bash
  gcloud auth application-default login
  ```
- Create a Looker API3 client ID & secret for a user with access to `demo_conversational_analytics_model`.

### 2. Configure & Run Locally
```bash
cd benchmark/ca_app
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
# Edit .env with GCP_PROJECT_ID, LOOKER_CLIENT_ID, and LOOKER_CLIENT_SECRET
streamlit run app.py
```

By default, the app uses **stateless inline context** (`benchmark/ca_agent/system_instructions.yaml` + the 5 verified `LookerGoldenQuery` seeds in `benchmark/ca_agent/looker_agent_payload.json`) and supports toggling **Looker Development Mode**, **Python Code Interpreter**, and one-click execution of all 10 benchmark questions (`Q01`–`Q10`) from the sidebar.

### 3. Optional: Create a Persistent GCP DataAgent
```bash
python3 benchmark/ca_app/setup_data_agent.py --agent-id btc-trends-looker-agent
```
Then set `CA_DATA_AGENT_ID=btc-trends-looker-agent` in `.env` (or in the Streamlit sidebar).

### 4. Optional: Deploy the Looker-Native Standalone CA Agent
```bash
export LOOKER_BASE_URL="https://a368ab02-44d7-4635-97f8-238a0f549cb9.looker.app"
export LOOKER_CLIENT_ID="..."
export LOOKER_CLIENT_SECRET="..."
python3 benchmark/ca_agent/deploy_looker_agent.py --dry-run
python3 benchmark/ca_agent/deploy_looker_agent.py
```

---

## Progressive Golden Query Benchmark (`benchmark/eval/`)

`benchmark/eval/golden_queries.json` contains **10 progressive questions** spanning 4 tiers (5 seeded in the agent, 5 held out):

| ID | Tier | Planned in LookML? | Target Explore | Focus |
| :--- | :--- | :---: | :--- | :--- |
| **Q01** | Tier 1: Very Simple | Yes (Seed) | `btc_blocks` | Total blocks mined (last 30 complete days) |
| **Q02** | Tier 1: Very Simple | Yes (Seed) | `gtrends_us_rising` | Top 10 fastest-rising US Google Search terms |
| **Q03** | Tier 2: Intermediate | Yes (Seed) | `btc_transactions` | Weighted fee rate (sat/vB) & total miner fees (BTC) |
| **Q04** | Tier 2: Intermediate | Yes (Held-out) | `btc_transactions` | Top 5 whale transactions (`>=100 BTC`) |
| **Q05** | Tier 2: Intermediate | Yes (Seed) | `gtrends_international_rising` | Top 10 breakout countries by peak rising % gain |
| **Q06** | Tier 3: Advanced | Yes (Held-out) | `btc_blocks` | Full-history 5 Halving Eras (exempt from default date window) |
| **Q07** | Tier 3: Advanced | Yes (Seed) | `btc_trends_pulse` | 12 complete weeks BTC tx vs. global search score |
| **Q08** | Tier 3: Advanced | Yes (Held-out) | `btc_transactions` | BigQuery `UNNEST` UTXO volume & count by script standard |
| **Q09** | Tier 4: Unplanned Gap | **No (Gap)** | *Cross-Explore + Stats Gap* | Weekly search score vs. weekly miner fees Pearson & 1-week lag correlation |
| **Q10** | Tier 4: Unplanned Gap | **No (Gap)** | *Data + Grain Gap* | Top 10 net-accumulating addresses (`>1,000 BTC`) + USD inflow |

### Run the Automated Evaluation Harness
```bash
# Dry-run schema check (0 API calls)
python3 benchmark/eval/run_eval.py --dry-run

# Run all 10 questions and write benchmark/eval/last_eval_report.json
python3 benchmark/eval/run_eval.py

# Test Tier 4 gap questions with Python Code Interpreter enabled
python3 benchmark/eval/run_eval.py --ids Q09,Q10 --enable-python --thinking-mode THINKING
```

---

## Known Limitations (Managed CA API + Looker)
- **Max 5 Looker Explores per agent/request:** Cannot dynamically search across an entire large Looker instance inside a single agent; Explores must be explicitly curated (1–5 per agent).
- **Single-Explore query execution:** An agent can query multiple connected Explores across a conversation, but **cannot join across Explores in one query**; `QueryData` is not supported on Looker.
- **LookML `parameter` & verified-query constraints:** CA API cannot set LookML `parameter` filter-only fields; verified (golden) queries do not support pivots or custom fields (recommended cap: 30–50 pairs per agent).
- **Row, payload & context caps:** Max **5,000 rows** per Looker query, **3 MB** `DataResult` truncation, **8,192 output tokens** (`MAX_TOKENS`), max **3 automatic retries**, **250 KB** API `system_instruction` (**4,800 chars** in Looker UI Standalone Agent), and **1.9 MB** total Data Agent size across stored context versions.
- **Quota & networking:** Chat requests are capped at **30 QPM per project** and **30 QPM per user** (8 quota units per chat); private-IP Looker Core instances using **CMEK or VPC-SC** are not supported by CA API.
- **Token observability & unit cost:** Public `:chat` streams omit client token counts (`usage_metadata`), requiring 60-second Cloud Monitoring DELTA windows; internal scaffolding consumes ~43K tokens/turn.
