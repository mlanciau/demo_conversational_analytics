# App v2: Direct Gemini + Official Looker MCP Toolbox

> **Demo Disclaimer:** This is a **demo project** using **publicly available datasets and data** exclusively from Google BigQuery Public Datasets (`bigquery-public-data.crypto_bitcoin` and `bigquery-public-data.google_trends`). It contains no private, confidential, or customer data.

## Architecture
App v2 connects **Gemini (`google-genai`)** directly to **Google's official MCP Toolbox for Databases** (`googleapis/mcp-toolbox --prebuilt=looker`) over Streamable HTTP (`/mcp`), enforcing **strict LookML semantic-layer governance**:

- **Zero raw BigQuery SQL:** Only read-only Looker MCP tools (`get_models`, `get_explores`, `get_explore`, `get_dimensions`, `get_measures`, `get_filters`, `get_parameters`, `get_field_value_suggestions`, `query`, `query_sql`, `query_url`) are allowed.
- **Full MCP Transparency:** Every live MCP tool call, JSON argument map, returned table, and clickable Looker `/x/<slug>` verification link is inspectable directly in the Streamlit UI.
- **Graceful Tier-4 Boundary Handling:** Shares `benchmark/ca_agent/system_instructions.yaml` so `Q09` and `Q10` clearly report missing LookML metrics without hallucinating USD prices or unmodeled fields.

## Run Locally
1. Start the Looker MCP Toolbox server:
   ```bash
   docker run --rm -p 8081:8080 \
     -e LOOKER_BASE_URL="https://a368ab02-44d7-4635-97f8-238a0f549cb9.looker.app" \
     -e LOOKER_CLIENT_ID="YOUR_LOOKER_CLIENT_ID" \
     -e LOOKER_CLIENT_SECRET="YOUR_LOOKER_CLIENT_SECRET" \
     us-central1-docker.pkg.dev/database-toolbox/toolbox/toolbox:latest \
     --prebuilt=looker --address=0.0.0.0 --port=8080
   ```
2. Run the Streamlit app:
   ```bash
   cd benchmark/mcp_app
   python3 -m venv .venv && source .venv/bin/activate
   pip install -r requirements.txt
   cp .env.example .env
   streamlit run app.py
   ```

## Known Limitations (Gemini + Looker MCP Toolbox)
- **No 5-Explore cap, but discovery overhead grows with catalog size:** Dynamic `get_models`/`get_explores`/`get_dimensions`/`get_measures` scales beyond 5 Explores, but adds extra LLM round-trips and tokens when field catalogs are wide.
- **Prompt & Looker-syntax sensitivity:** Without CA API's native LookML grounding and golden-query routing, Gemini can over-group rollups (`Q03`, `Q08`), hit `12` vs. `13` complete-week off-by-one filters (`Q07`), miss Looker filter escaping (`OP^_RETURN`), or return a URL-only closing reply after `query_url` (`Q05`).
- **No built-in BI features:** Vega-Lite chart generation, golden-query matching, conversation memory, and Python analytics sandboxes must be implemented in application code.
- **Sidecar operations & per-user row-level security:** Requires hosting and securing the MCP Toolbox server (`--prebuilt=looker`). Default API3 credentials run under a shared service identity—enable `--use-client-oauth` if per-user Looker access filters / row-level security are required.
- **Single-Explore query execution:** Each Looker MCP `query` targets one Explore; cross-Explore comparisons require multiple tool calls and client-side synthesis.
