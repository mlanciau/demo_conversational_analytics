# Bitcoin On-Chain Intelligence × Google Trends (Looker + BigQuery Demo)

An enterprise-grade LookML semantic layer, native 4-tab executive dashboard, and interactive full-bleed **Looker Data App** combining **two live Google BigQuery Public Datasets**:

1. **`bigquery-public-data.crypto_bitcoin`** (`blocks`, `transactions`, and nested `ARRAY<RECORD>` `inputs`, `outputs`, `addresses`)
2. **`bigquery-public-data.google_trends`** (`international_top_terms`, `international_top_rising_terms`, `top_terms`, `top_rising_terms`)

---

## Architecture

This project follows Looker Architect enterprise modeling standards:

```text
├── manifest.lkml                                     # Connection, dataset & visual drill constants
├── models/demo_conversational_analytics_model.model.lkml  # Datagroups & modular includes only
├── views/
│   ├── raw/                                          # 1:1 physical table & bridge mappings (PK first, no measures)
│   │   ├── btc_blocks.view.lkml
│   │   ├── btc_transactions.view.lkml
│   │   ├── btc_transactions_inputs.view.lkml
│   │   ├── btc_transactions_outputs.view.lkml
│   │   ├── btc_weekly_network_summary.view.lkml
│   │   ├── gtrends_btc_weekly_signals.view.lkml
│   │   ├── gtrends_international_top_terms.view.lkml
│   │   ├── gtrends_international_top_rising_terms.view.lkml
│   │   ├── gtrends_top_terms.view.lkml
│   │   └── gtrends_top_rising_terms.view.lkml
│   └── refined/                                      # Business logic, PoP engine, formatting & visual drills
│       └── *_rfn.view.lkml
├── explores/                                         # One modular Explore per file
│   ├── btc_trends_pulse.explore.lkml                 # Cross-dataset weekly Bitcoin × Google Trends federation
│   ├── btc_transactions.explore.lkml                 # Partition-pruned transactions + BigQuery UNNEST
│   ├── btc_blocks.explore.lkml                       # Full-history blocks & halving eras
│   ├── gtrends_international_top.explore.lkml
│   ├── gtrends_international_rising.explore.lkml
│   ├── gtrends_us_top.explore.lkml
│   └── gtrends_us_rising.explore.lkml
├── tests/                                            # Automated LookML data integrity & anti-fanout tests
│   ├── btc_blocks.test.lkml
│   ├── btc_transactions.test.lkml
│   ├── btc_trends_pulse.test.lkml
│   └── gtrends_us_rising.test.lkml
├── dashboards/
│   └── bitcoin_onchain_trends_demo.dashboard.lookml  # Native 4-tab executive dashboard (Dashboard ID 25)
└── apps/
    └── bitcoin_intelligence_command_center/
        └── app.js                                    # Interactive Looker Data App source (Dashboard ID 26)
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
- **3 Interactive Views**:
  1. **Executive Pulse**: Complete-week sparkline KPI strip, dual-axis Confirmed Transactions vs. Google Search Score chart, interactive cross-filtering on Top 12 Markets / Search Intent Mix / Breakout Markets, and Weekly Scorecard AG Grid.
  2. **Transactions, Fees & Whales**: Complete-day KPI sparklines, live **Metric Switcher** (BTC volume, tx count, sat/vB fee rate, miner fees, SegWit adoption), interactive Value Tier & Fee Priority cross-filters, and an interactive **Whale Transaction Inspector** drawer triggered on clicking any `>=100 BTC` row.
  3. **UTXO & Halving Eras**: BigQuery `UNNEST` Output Script Standards (Taproot, Native SegWit, OP_RETURN / Runes, Legacy), full-history dual-axis evolution across all **5 Bitcoin Halving Eras (2009–Present)**, and Top 25 Active Recipient Addresses (double `UNNEST`).

---

## Native Dashboard Overview (`bitcoin_onchain_trends_demo`)

| Tab | Focus | Data Sources |
| :--- | :--- | :--- |
| **1. Executive Pulse** | 52-week Bitcoin transactions vs. Global Google Search correlation, search intent mix, top 15 markets | `crypto_bitcoin.blocks` × `google_trends` |
| **2. Transactions, Fees & Whales** | Daily BTC settlement volume vs. sat/vB fee rate, value & fee priority tiers, >=100 BTC whale tracker | `crypto_bitcoin.transactions` |
| **3. UTXO & Network Capacity** | Taproot/SegWit output script share & BTC volume via `UNNEST`, 5 halving eras, top active recipient addresses | `crypto_bitcoin.transactions` (`UNNEST`) + `blocks` |
| **4. Global Search Radar** | World choropleth heatmap (40+ countries), breakout rising markets, 52-week country comparison, US DMA context | `google_trends` (International & US) |

---

## Suggested Conversational Analytics Prompts

1. *"Compare weekly confirmed Bitcoin transactions and global Bitcoin Google search score over the last 26 weeks."*
2. *"Which countries had the highest rising percentage gain for Bitcoin searches in the last 12 weeks?"*
3. *"What was the weighted average fee rate in sat/vB and total miner fees in BTC over the last 7 days?"*
4. *"Show me the top 10 whale transactions above 100 BTC in the last 7 days."*
5. *"Break down Bitcoin output UTXO volume by script category (Taproot vs Native SegWit vs Legacy) over the last 3 days."*
6. *"How have average transactions per block and SegWit witness share evolved across the 5 Bitcoin halving eras?"*
