/**
 * @title Bitcoin Intelligence Command Center
 * @description Interactive Looker Data App unifying BigQuery crypto_bitcoin on-chain telemetry (transactions, fees, whales, nested UTXO UNNEST, halving eras) with global Google Trends Bitcoin search momentum.
 * @toolkit-version 1.3.0
 * @looker-instance https://a368ab02-44d7-4635-97f8-238a0f549cb9.looker.app
 * @looker-dashboard-id 26
 * @looker-extension-id db::004edb6b-4134-44f2-b35b-9c8a6770c08c
 */

import {
  DataApp,
  html,
  nothing,
  formatValue,
  createNumericCol,
  createPercentageCol,
  createBadgeCol,
} from 'https://www.gstatic.com/looker-data-apps/versions/1.3.0/data-app.js';

export const elementName = 'bitcoin-intelligence-command-center';

const MODEL_NAME = 'demo_conversational_analytics_model';

const PULSE_HORIZON_OPTIONS = [
  { label: 'Last 12 Complete Weeks', value: '13 weeks ago for 13 weeks' },
  { label: 'Last 26 Complete Weeks', value: '27 weeks ago for 27 weeks' },
  { label: 'Last 52 Complete Weeks', value: '53 weeks ago for 53 weeks' },
];

const PULSE_LIMIT_BY_HORIZON = {
  '13 weeks ago for 13 weeks': '12',
  '27 weeks ago for 27 weeks': '26',
  '53 weeks ago for 53 weeks': '52',
};

const TRENDS_FEED_OPTIONS = [
  { label: 'All Feeds (Top + Rising)', value: 'All' },
  { label: 'Top Terms Only', value: 'Top Term' },
  { label: 'Rising Breakouts Only', value: 'Rising Term' },
];

const TX_WINDOW_OPTIONS = [
  { label: 'Last 7 Complete Days', value: '7 days ago for 7 days' },
  { label: 'Last 14 Complete Days', value: '14 days ago for 14 days' },
  { label: 'Last 30 Complete Days', value: '30 days ago for 30 days' },
];

const TX_LIMIT_BY_WINDOW = {
  '7 days ago for 7 days': '7',
  '14 days ago for 14 days': '14',
  '30 days ago for 30 days': '30',
};

const UTXO_WINDOW_OPTIONS = [
  { label: 'Last 2 Days', value: '2 days ago for 2 days' },
  { label: 'Last 3 Days', value: '3 days ago for 3 days' },
  { label: 'Last 7 Days', value: '7 days ago for 7 days' },
];

const TX_METRIC_OPTIONS = [
  { label: 'Gross On-Chain Volume (BTC)', value: 'btc_transactions.total_output_btc_amount' },
  { label: 'Confirmed Transactions', value: 'btc_transactions.transactions_count' },
  { label: 'Weighted Fee Rate (sat/vB)', value: 'btc_transactions.weighted_avg_fee_rate_sat_vb' },
  { label: 'Total Miner Fees (BTC)', value: 'btc_transactions.total_fees_btc_amount' },
  { label: 'SegWit Adoption Rate (%)', value: 'btc_transactions.segwit_adoption_rate' },
];

const TX_METRIC_FORMATS = {
  'btc_transactions.total_output_btc_amount': 'decimal1',
  'btc_transactions.transactions_count': 'int',
  'btc_transactions.weighted_avg_fee_rate_sat_vb': 'decimal1',
  'btc_transactions.total_fees_btc_amount': 'decimal2',
  'btc_transactions.segwit_adoption_rate': 'percent1',
};

const CROSS_FILTER_LABELS = {
  'gtrends_btc_weekly_signals.country_name': 'Country',
  'gtrends_btc_weekly_signals.normalized_search_intent': 'Search Intent',
  'btc_transactions.transaction_value_tier': 'Value Tier',
  'btc_transactions.fee_priority_tier': 'Fee Priority',
  'btc_transactions__outputs.script_category': 'Output Script',
};

const SCOPE_PREFIXES = {
  pulse: ['btc_weekly_network_summary.', 'gtrends_btc_weekly_signals.'],
  transactions: ['btc_transactions.', 'btc_blocks.'],
  utxo: ['btc_transactions.', 'btc_transactions__outputs.', 'btc_transactions__outputs__addresses.', 'btc_blocks.'],
  blocks: ['btc_blocks.'],
};

const SEARCH_INTENT_COLORS = {
  'Price & FX Conversion': 'var(--btc-blue)',
  'General Bitcoin Interest': 'var(--btc-accent)',
  'Market Volatility & News': 'var(--btc-red)',
  'Broader Crypto': 'var(--btc-green)',
};

const SCRIPT_CATEGORY_COLORS = {
  'Native SegWit (P2WPKH)': 'var(--btc-blue)',
  'Taproot (P2TR / SegWit v1)': 'var(--btc-accent)',
  'SegWit Script (P2WSH)': 'var(--btc-purple)',
  'OP_RETURN (Data / Runes)': 'var(--btc-green)',
  'Script Hash (P2SH)': 'var(--btc-teal)',
  'Legacy (P2PKH)': 'var(--btc-muted-chart)',
};

const FEE_BADGE_MAP = {
  '1. Economy (<5 sat/vB)': 'badge-green',
  '2. Standard (5-20 sat/vB)': 'badge-blue',
  '3. Priority (20-50 sat/vB)': 'badge-amber',
  '4. Urgent (>=50 sat/vB)': 'badge-red',
  'Coinbase (Miner Reward)': 'badge-neutral',
};

const SCRIPT_BADGE_MAP = {
  'Taproot (P2TR / SegWit v1)': 'badge-amber',
  'Native SegWit (P2WPKH)': 'badge-blue',
  'SegWit Script (P2WSH)': 'badge-blue',
  'OP_RETURN (Data / Runes)': 'badge-green',
  'Script Hash (P2SH)': 'badge-neutral',
  'Legacy (P2PKH)': 'badge-neutral',
};

export class BitcoinIntelligenceCommandCenter extends DataApp {
  static properties = {
    activeTab: { type: String },
    pulseHorizon: { type: String },
    trendsFeed: { type: String },
    txWindow: { type: String },
    utxoWindow: { type: String },
    selectedTxMetric: { type: String },
    inspectedWhale: { type: Object },
  };

  constructor() {
    super();
    this.lookerModel = MODEL_NAME;
    this.explore = 'btc_trends_pulse';
    this.isDark = true;
    this.activeTab = 'pulse';
    this.pulseHorizon = '27 weeks ago for 27 weeks';
    this.trendsFeed = 'All';
    this.txWindow = '7 days ago for 7 days';
    this.utxoWindow = '3 days ago for 3 days';
    this.selectedTxMetric = 'btc_transactions.total_output_btc_amount';
    this.inspectedWhale = null;
  }

  switchTab(tab) {
    if (this.activeTab === tab) return;
    this.activeTab = tab;
    this.inspectedWhale = null;
    this.clearCrossFilters();
  }

  getEffectiveFilters(local = {}, { scope = 'pulse', includeDate = true } = {}) {
    const allowedPrefixes = SCOPE_PREFIXES[scope] || [];
    const combined = { ...(this.dashboardFilters || {}), ...(this.crossFilters || {}) };
    const scoped = {};

    for (const [key, val] of Object.entries(combined)) {
      if (allowedPrefixes.some((prefix) => key.startsWith(prefix))) {
        scoped[key] = val;
      }
    }

    if (scope === 'pulse') {
      if (includeDate) {
        scoped['btc_weekly_network_summary.week_date'] = this.pulseHorizon;
        scoped['btc_weekly_network_summary.is_complete_week'] = 'Yes';
      }
      if (this.trendsFeed !== 'All') {
        scoped['gtrends_btc_weekly_signals.source_type'] = this.trendsFeed;
      }
    } else if (scope === 'transactions') {
      if (includeDate) {
        scoped['btc_transactions.block_timestamp_date'] = this.txWindow;
      }
    } else if (scope === 'utxo') {
      if (includeDate) {
        scoped['btc_transactions.block_timestamp_date'] = this.utxoWindow;
      }
    }

    return { ...scoped, ...local };
  }

  _renderCrossFilterBar() {
    const activeEntries = Object.entries(this.crossFilters || {});
    if (!activeEntries.length) return nothing;

    return html`
      <div class="btc-cf-bar">
        <span class="btc-cf-label">Active Cross-Filters:</span>
        ${activeEntries.map(([field, value]) => html`
          <button
            class="btc-cf-chip"
            @click=${() => this.clearCrossFilter(field)}
            title="Click to remove filter"
          >
            <span>${CROSS_FILTER_LABELS[field] || field}: <strong>${value}</strong></span>
            <span class="btc-cf-close">×</span>
          </button>
        `)}
        <button class="btc-cf-clear" @click=${() => this.clearCrossFilters()}>
          Reset All
        </button>
      </div>
    `;
  }

  _renderPulseTab() {
    const pulseLimit = PULSE_LIMIT_BY_HORIZON[this.pulseHorizon] || '26';
    const pulseFilters = this.getEffectiveFilters({}, { scope: 'pulse' });

    return html`
      <section class="da-kpi-grid">
        <app-kpi
          id="kpi-pulse-weekly-tx"
          looker-model=${MODEL_NAME}
          explore="btc_trends_pulse"
          label="Weekly Transactions"
          subtitle="Latest complete week"
          format="int"
          sparkline
          color="var(--btc-accent)"
          .query=${{
            fields: [
              'btc_weekly_network_summary.week_date',
              'btc_weekly_network_summary.transactions_total',
            ],
            sorts: ['btc_weekly_network_summary.week_date desc'],
            limit: pulseLimit,
          }}
          .filters=${pulseFilters}
        ></app-kpi>

        <app-kpi
          id="kpi-pulse-block-util"
          looker-model=${MODEL_NAME}
          explore="btc_trends_pulse"
          label="Block Utilization"
          subtitle="4M WU consensus cap"
          format="percent1"
          sparkline
          color="var(--btc-blue)"
          .query=${{
            fields: [
              'btc_weekly_network_summary.week_date',
              'btc_weekly_network_summary.avg_block_utilization_pct',
            ],
            sorts: ['btc_weekly_network_summary.week_date desc'],
            limit: pulseLimit,
          }}
          .filters=${pulseFilters}
        ></app-kpi>

        <app-kpi
          id="kpi-pulse-search-score"
          looker-model=${MODEL_NAME}
          explore="btc_trends_pulse"
          label="Global BTC Search"
          subtitle="Google Trends 0-100"
          format="decimal1"
          sparkline
          color="var(--btc-green)"
          .query=${{
            fields: [
              'btc_weekly_network_summary.week_date',
              'gtrends_btc_weekly_signals.average_search_interest_score',
            ],
            sorts: ['btc_weekly_network_summary.week_date desc'],
            limit: pulseLimit,
          }}
          .filters=${pulseFilters}
        ></app-kpi>

        <app-kpi
          id="kpi-pulse-countries"
          looker-model=${MODEL_NAME}
          explore="btc_trends_pulse"
          label="Trending Markets"
          subtitle="Countries with BTC terms"
          format="int"
          query-field="gtrends_btc_weekly_signals.trending_countries_count"
          .filters=${pulseFilters}
        ></app-kpi>
      </section>

      <section class="da-grid-1">
        <app-chart
          id="chart-pulse-correlation"
          looker-model=${MODEL_NAME}
          explore="btc_trends_pulse"
          title="Bitcoin On-Chain Transactions vs. Global Google Search Score"
          type="areaspline"
          height="340px"
          .query=${{
            fields: [
              'btc_weekly_network_summary.week_date',
              'btc_weekly_network_summary.transactions_total',
              'gtrends_btc_weekly_signals.average_search_interest_score',
            ],
            sorts: ['btc_weekly_network_summary.week_date asc'],
            limit: '60',
          }}
          .filters=${pulseFilters}
          .options=${{
            chart: { spacing: [12, 16, 12, 16] },
            colors: ['var(--btc-accent)', 'var(--btc-blue)'],
            yAxis: [
              {
                title: { text: 'Weekly Confirmed Transactions' },
                labels: { format: '{value:,.0f}' },
              },
              {
                title: { text: 'Avg Google Search Score (0-100)' },
                labels: { format: '{value:,.1f}' },
                opposite: true,
              },
            ],
            series: [
              { name: 'Weekly Transactions', type: 'column', yAxis: 0 },
              { name: 'Global Search Score', type: 'areaspline', yAxis: 1 },
            ],
          }}
        ></app-chart>
      </section>

      <section class="da-grid-2-1">
        <app-chart
          id="chart-pulse-countries"
          looker-model=${MODEL_NAME}
          explore="btc_trends_pulse"
          title="Top 12 Markets by Bitcoin Search Score (Click to Cross-Filter)"
          type="bar"
          height="350px"
          cross-filter
          color="var(--btc-blue)"
          value-format="decimal1"
          .query=${{
            fields: [
              'gtrends_btc_weekly_signals.country_name',
              'gtrends_btc_weekly_signals.average_search_interest_score',
            ],
            sorts: ['gtrends_btc_weekly_signals.average_search_interest_score desc'],
            limit: '12',
          }}
          .filters=${this.getEffectiveFilters(
            { 'gtrends_btc_weekly_signals.country_name': '-NULL' },
            { scope: 'pulse' }
          )}
          .options=${{
            chart: { spacing: [10, 16, 10, 10] },
            xAxis: { reversed: true },
            legend: { enabled: false },
          }}
        ></app-chart>

        <app-chart
          id="chart-pulse-intent"
          looker-model=${MODEL_NAME}
          explore="btc_trends_pulse"
          title="Search Intent Mix (Click to Cross-Filter)"
          type="donut"
          height="350px"
          cross-filter
          value-format="int"
          .categoryColors=${SEARCH_INTENT_COLORS}
          .query=${{
            fields: [
              'gtrends_btc_weekly_signals.normalized_search_intent',
              'gtrends_btc_weekly_signals.signal_observations_count',
            ],
            sorts: ['gtrends_btc_weekly_signals.signal_observations_count desc'],
            limit: '10',
          }}
          .filters=${this.getEffectiveFilters(
            { 'gtrends_btc_weekly_signals.normalized_search_intent': '-NULL' },
            { scope: 'pulse' }
          )}
        ></app-chart>
      </section>

      <section class="da-grid-1-2">
        <app-chart
          id="chart-pulse-breakouts"
          looker-model=${MODEL_NAME}
          explore="btc_trends_pulse"
          title="Breakout Markets by Peak Rising % Gain"
          type="bar"
          height="380px"
          cross-filter="gtrends_btc_weekly_signals.country_name"
          color="var(--btc-accent)"
          value-format="int"
          .query=${{
            fields: [
              'gtrends_btc_weekly_signals.country_name',
              'gtrends_btc_weekly_signals.max_percent_gain',
            ],
            sorts: ['gtrends_btc_weekly_signals.max_percent_gain desc'],
            limit: '10',
          }}
          .filters=${this.getEffectiveFilters(
            {
              'gtrends_btc_weekly_signals.country_name': '-NULL',
              'gtrends_btc_weekly_signals.source_type': 'Rising Term',
            },
            { scope: 'pulse' }
          )}
          .options=${{
            chart: { spacing: [10, 16, 10, 10] },
            xAxis: { reversed: true },
            yAxis: { labels: { format: '+{value:,.0f}%' } },
            legend: { enabled: false },
          }}
        ></app-chart>

        <app-grid
          id="grid-pulse-weekly"
          looker-model=${MODEL_NAME}
          explore="btc_trends_pulse"
          title="Weekly On-Chain Throughput & Global Search Scorecard"
          height="380px"
          show-row-count
          .query=${{
            fields: [
              'btc_weekly_network_summary.week_date',
              'btc_weekly_network_summary.blocks_mined_total',
              'btc_weekly_network_summary.transactions_total',
              'btc_weekly_network_summary.avg_block_utilization_pct',
              'gtrends_btc_weekly_signals.average_search_interest_score',
              'gtrends_btc_weekly_signals.trending_countries_count',
            ],
            sorts: ['btc_weekly_network_summary.week_date desc'],
            limit: pulseLimit,
          }}
          .filters=${pulseFilters}
          .columnDefs=${[
            { field: 'btc_weekly_network_summary.week_date', headerName: 'Week (Sun)', width: 120 },
            createNumericCol({
              field: 'btc_weekly_network_summary.blocks_mined_total',
              headerName: 'Blocks',
              format: 'int',
              minWidth: 95,
            }),
            createNumericCol({
              field: 'btc_weekly_network_summary.transactions_total',
              headerName: 'Transactions',
              format: 'int',
              minWidth: 130,
            }),
            createPercentageCol({
              field: 'btc_weekly_network_summary.avg_block_utilization_pct',
              headerName: 'Block Util %',
              format: 'percent1',
              colorScale: true,
              warningThreshold: 0.7,
              goodThreshold: 0.9,
              minWidth: 125,
            }),
            createNumericCol({
              field: 'gtrends_btc_weekly_signals.average_search_interest_score',
              headerName: 'Search Score',
              format: 'decimal1',
              minWidth: 120,
            }),
            createNumericCol({
              field: 'gtrends_btc_weekly_signals.trending_countries_count',
              headerName: 'Markets',
              format: 'int',
              minWidth: 95,
            }),
          ]}
        ></app-grid>
      </section>
    `;
  }

  _renderTransactionsTab() {
    const txLimit = TX_LIMIT_BY_WINDOW[this.txWindow] || '7';
    const txFilters = this.getEffectiveFilters({}, { scope: 'transactions' });
    const metricObj = TX_METRIC_OPTIONS.find((m) => m.value === this.selectedTxMetric);
    const metricLabel = metricObj ? metricObj.label : 'On-Chain Metric';
    const metricFormat = TX_METRIC_FORMATS[this.selectedTxMetric] || 'decimal1';

    return html`
      <section class="da-kpi-grid">
        <app-kpi
          id="kpi-tx-count"
          looker-model=${MODEL_NAME}
          explore="btc_transactions"
          label="Confirmed Tx"
          subtitle="Complete-day total"
          format="int"
          sparkline
          sparkline-agg="sum"
          color="var(--btc-blue)"
          .query=${{
            fields: [
              'btc_transactions.block_timestamp_date',
              'btc_transactions.transactions_count',
            ],
            sorts: ['btc_transactions.block_timestamp_date desc'],
            limit: txLimit,
          }}
          .filters=${txFilters}
        ></app-kpi>

        <app-kpi
          id="kpi-tx-volume"
          looker-model=${MODEL_NAME}
          explore="btc_transactions"
          label="BTC Settled"
          subtitle="Gross output volume"
          format="decimal1"
          sparkline
          sparkline-agg="sum"
          color="var(--btc-accent)"
          .query=${{
            fields: [
              'btc_transactions.block_timestamp_date',
              'btc_transactions.total_output_btc_amount',
            ],
            sorts: ['btc_transactions.block_timestamp_date desc'],
            limit: txLimit,
          }}
          .filters=${txFilters}
        ></app-kpi>

        <app-kpi
          id="kpi-tx-fees"
          looker-model=${MODEL_NAME}
          explore="btc_transactions"
          label="Miner Fees (BTC)"
          subtitle="Total fees collected"
          format="decimal2"
          sparkline
          sparkline-agg="sum"
          color="var(--btc-green)"
          .query=${{
            fields: [
              'btc_transactions.block_timestamp_date',
              'btc_transactions.total_fees_btc_amount',
            ],
            sorts: ['btc_transactions.block_timestamp_date desc'],
            limit: txLimit,
          }}
          .filters=${txFilters}
        ></app-kpi>

        <app-kpi
          id="kpi-tx-feerate"
          looker-model=${MODEL_NAME}
          explore="btc_transactions"
          label="Fee Rate (sat/vB)"
          subtitle="Latest day weighted"
          format="decimal1"
          sparkline
          polarity="lower-better"
          color="var(--btc-red)"
          .query=${{
            fields: [
              'btc_transactions.block_timestamp_date',
              'btc_transactions.weighted_avg_fee_rate_sat_vb',
            ],
            sorts: ['btc_transactions.block_timestamp_date desc'],
            limit: txLimit,
          }}
          .filters=${txFilters}
        ></app-kpi>
      </section>

      <section class="da-grid-1">
        <div class="da-section-card btc-switcher-card">
          <div class="btc-switcher-header">
            <div>
              <h3 class="btc-card-title">Daily ${metricLabel}</h3>
              <p class="btc-card-sub">Switch on-chain economics metrics live — partition-pruned on BigQuery</p>
            </div>
            <app-select
              label="Metric"
              .value=${this.selectedTxMetric}
              .options=${TX_METRIC_OPTIONS}
              @change=${(e) => { this.selectedTxMetric = e.detail.value; }}
            ></app-select>
          </div>

          <app-chart
            id="chart-tx-metric-trend"
            bare
            looker-model=${MODEL_NAME}
            explore="btc_transactions"
            type="areaspline"
            height="280px"
            color="var(--btc-accent)"
            value-format=${metricFormat}
            .query=${{
              fields: ['btc_transactions.block_timestamp_date', this.selectedTxMetric],
              sorts: ['btc_transactions.block_timestamp_date asc'],
              limit: txLimit,
            }}
            .filters=${txFilters}
            .options=${{
              chart: { spacing: [10, 16, 10, 10] },
              legend: { enabled: false },
            }}
          ></app-chart>
        </div>
      </section>

      <section class="da-grid-2">
        <app-chart
          id="chart-tx-value-tiers"
          looker-model=${MODEL_NAME}
          explore="btc_transactions"
          title="Transactions by Value Tier (Click to Cross-Filter)"
          type="donut"
          height="330px"
          cross-filter
          value-format="int"
          .query=${{
            fields: [
              'btc_transactions.transaction_value_tier',
              'btc_transactions.transactions_count',
            ],
            sorts: ['btc_transactions.transaction_value_tier asc'],
            limit: '10',
          }}
          .filters=${this.getEffectiveFilters(
            { 'btc_transactions.transaction_value_tier': '-NULL' },
            { scope: 'transactions' }
          )}
        ></app-chart>

        <app-chart
          id="chart-tx-fee-priority"
          looker-model=${MODEL_NAME}
          explore="btc_transactions"
          title="Fee Priority Distribution (Click to Cross-Filter)"
          type="column"
          height="330px"
          cross-filter
          color="var(--btc-blue)"
          value-format="int"
          .query=${{
            fields: [
              'btc_transactions.fee_priority_tier',
              'btc_transactions.transactions_count',
            ],
            sorts: ['btc_transactions.fee_priority_tier asc'],
            limit: '10',
          }}
          .filters=${this.getEffectiveFilters(
            { 'btc_transactions.fee_priority_tier': '-NULL' },
            { scope: 'transactions' }
          )}
          .options=${{
            chart: { spacing: [10, 16, 10, 10] },
            legend: { enabled: false },
          }}
        ></app-chart>
      </section>

      ${this.inspectedWhale ? this._renderWhaleInspector(this.inspectedWhale) : nothing}

      <section class="da-grid-1">
        <app-grid
          id="grid-tx-whales"
          looker-model=${MODEL_NAME}
          explore="btc_transactions"
          title="Largest Whale Transactions (>=100 BTC) — Click Any Row to Inspect Details"
          height="400px"
          show-row-count
          .query=${{
            fields: [
              'btc_transactions.block_timestamp_time',
              'btc_transactions.block_number',
              'btc_transactions.hash',
              'btc_transactions.output_value_btc',
              'btc_transactions.fee_btc',
              'btc_transactions.fee_sat_per_vbyte',
              'btc_transactions.fee_priority_tier',
              'btc_transactions.input_count',
              'btc_transactions.output_count',
            ],
            sorts: ['btc_transactions.output_value_btc desc'],
            limit: '30',
          }}
          .filters=${this.getEffectiveFilters(
            { 'btc_transactions.is_whale_transaction': 'Yes' },
            { scope: 'transactions' }
          )}
          .columnDefs=${[
            { field: 'btc_transactions.block_timestamp_time', headerName: 'Timestamp (UTC)', width: 170 },
            { field: 'btc_transactions.block_number', headerName: 'Block', width: 100 },
            { field: 'btc_transactions.hash', headerName: 'Transaction Hash', flex: 2, minWidth: 200 },
            createNumericCol({
              field: 'btc_transactions.output_value_btc',
              headerName: 'Output (BTC)',
              format: 'decimal2',
              minWidth: 130,
            }),
            createNumericCol({
              field: 'btc_transactions.fee_sat_per_vbyte',
              headerName: 'Fee (sat/vB)',
              format: 'decimal1',
              minWidth: 115,
            }),
            createBadgeCol({
              field: 'btc_transactions.fee_priority_tier',
              headerName: 'Priority',
              badgeClassMap: FEE_BADGE_MAP,
              minWidth: 160,
            }),
            createNumericCol({
              field: 'btc_transactions.input_count',
              headerName: 'Inputs',
              format: 'int',
              minWidth: 85,
            }),
            createNumericCol({
              field: 'btc_transactions.output_count',
              headerName: 'Outputs',
              format: 'int',
              minWidth: 90,
            }),
          ]}
          @app-grid-row-click=${(e) => {
            this.inspectedWhale = e.detail?.row || null;
          }}
        ></app-grid>
      </section>
    `;
  }

  _renderWhaleInspector(row) {
    const btcVal = parseFloat(row['btc_transactions.output_value_btc']) || 0;
    const feeBtc = parseFloat(row['btc_transactions.fee_btc']) || 0;
    const feeRate = parseFloat(row['btc_transactions.fee_sat_per_vbyte']) || 0;
    const inCnt = parseFloat(row['btc_transactions.input_count']) || 0;
    const outCnt = parseFloat(row['btc_transactions.output_count']) || 0;

    return html`
      <div class="btc-inspector">
        <div class="btc-inspector-head">
          <div>
            <span class="btc-inspector-eyebrow">Whale Transaction Inspector</span>
            <div class="btc-inspector-hash">${row['btc_transactions.hash']}</div>
          </div>
          <button class="btc-cf-clear" @click=${() => { this.inspectedWhale = null; }}>
            Close ×
          </button>
        </div>
        <div class="btc-inspector-metrics">
          <div class="btc-inspector-stat">
            <span class="btc-stat-label">Output Value</span>
            <span class="btc-stat-value">${formatValue(btcVal, 'decimal2')} BTC</span>
          </div>
          <div class="btc-inspector-stat">
            <span class="btc-stat-label">Block Height</span>
            <span class="btc-stat-value">${row['btc_transactions.block_number']}</span>
          </div>
          <div class="btc-inspector-stat">
            <span class="btc-stat-label">Confirmed At</span>
            <span class="btc-stat-value">${row['btc_transactions.block_timestamp_time']}</span>
          </div>
          <div class="btc-inspector-stat">
            <span class="btc-stat-label">Miner Fee</span>
            <span class="btc-stat-value">${feeBtc.toFixed(6)} BTC (${formatValue(feeRate, 'decimal1')} sat/vB)</span>
          </div>
          <div class="btc-inspector-stat">
            <span class="btc-stat-label">UTXO Fan-In / Fan-Out</span>
            <span class="btc-stat-value">${formatValue(inCnt, 'int')} in / ${formatValue(outCnt, 'int')} out</span>
          </div>
        </div>
      </div>
    `;
  }

  _renderUtxoTab() {
    const utxoFilters = this.getEffectiveFilters({}, { scope: 'utxo' });
    const blocks30dFilters = this.getEffectiveFilters(
      { 'btc_blocks.timestamp_date': '30 days ago for 30 days' },
      { scope: 'blocks', includeDate: false }
    );

    return html`
      <section class="da-kpi-grid">
        <app-kpi
          id="kpi-utxo-blocks"
          looker-model=${MODEL_NAME}
          explore="btc_blocks"
          label="Blocks Mined"
          subtitle="Last 30 complete days"
          format="int"
          sparkline
          sparkline-agg="sum"
          color="var(--btc-blue)"
          .query=${{
            fields: ['btc_blocks.timestamp_date', 'btc_blocks.blocks_count'],
            sorts: ['btc_blocks.timestamp_date desc'],
            limit: '30',
          }}
          .filters=${blocks30dFilters}
        ></app-kpi>

        <app-kpi
          id="kpi-utxo-tx-block"
          looker-model=${MODEL_NAME}
          explore="btc_blocks"
          label="Avg Tx / Block"
          subtitle="Latest complete day"
          format="int"
          sparkline
          color="var(--btc-accent)"
          .query=${{
            fields: ['btc_blocks.timestamp_date', 'btc_blocks.average_transactions_per_block'],
            sorts: ['btc_blocks.timestamp_date desc'],
            limit: '30',
          }}
          .filters=${blocks30dFilters}
        ></app-kpi>

        <app-kpi
          id="kpi-utxo-segwit"
          looker-model=${MODEL_NAME}
          explore="btc_transactions"
          label="SegWit Adoption"
          subtitle="Share of confirmed tx"
          format="percent1"
          query-field="btc_transactions.segwit_adoption_rate"
          .filters=${utxoFilters}
        ></app-kpi>

        <app-kpi
          id="kpi-utxo-witness"
          looker-model=${MODEL_NAME}
          explore="btc_blocks"
          label="Witness Data Share"
          subtitle="SegWit block byte share"
          format="percent1"
          sparkline
          color="var(--btc-purple)"
          .query=${{
            fields: ['btc_blocks.timestamp_date', 'btc_blocks.average_witness_share_pct'],
            sorts: ['btc_blocks.timestamp_date desc'],
            limit: '30',
          }}
          .filters=${blocks30dFilters}
        ></app-kpi>
      </section>

      <section class="da-grid-2">
        <app-chart
          id="chart-utxo-scripts"
          looker-model=${MODEL_NAME}
          explore="btc_transactions"
          title="UTXO Output Script Standards (BigQuery UNNEST)"
          type="donut"
          height="340px"
          cross-filter
          value-format="int"
          .categoryColors=${SCRIPT_CATEGORY_COLORS}
          .query=${{
            fields: [
              'btc_transactions__outputs.script_category',
              'btc_transactions__outputs.outputs_count',
            ],
            sorts: ['btc_transactions__outputs.outputs_count desc'],
            limit: '10',
          }}
          .filters=${this.getEffectiveFilters(
            { 'btc_transactions__outputs.script_category': '-NULL' },
            { scope: 'utxo' }
          )}
        ></app-chart>

        <app-chart
          id="chart-utxo-volume"
          looker-model=${MODEL_NAME}
          explore="btc_transactions"
          title="BTC Moved by Output Script Standard (BigQuery UNNEST)"
          type="bar"
          height="340px"
          cross-filter
          color="var(--btc-accent)"
          value-format="decimal1"
          .query=${{
            fields: [
              'btc_transactions__outputs.script_category',
              'btc_transactions__outputs.total_output_utxo_btc_amount',
            ],
            sorts: ['btc_transactions__outputs.total_output_utxo_btc_amount desc'],
            limit: '10',
          }}
          .filters=${this.getEffectiveFilters(
            { 'btc_transactions__outputs.script_category': '-NULL' },
            { scope: 'utxo' }
          )}
          .options=${{
            chart: { spacing: [10, 16, 10, 10] },
            xAxis: { reversed: true },
            legend: { enabled: false },
          }}
        ></app-chart>
      </section>

      <section class="da-grid-1">
        <app-chart
          id="chart-halving-eras"
          looker-model=${MODEL_NAME}
          explore="btc_blocks"
          title="Full-History Evolution Across All 5 Bitcoin Halving Eras (2009–Present)"
          type="column"
          height="320px"
          .query=${{
            fields: [
              'btc_blocks.halving_era',
              'btc_blocks.average_transactions_per_block',
              'btc_blocks.average_witness_share_pct',
            ],
            sorts: ['btc_blocks.halving_era asc'],
            limit: '10',
          }}
          .filters=${this.getEffectiveFilters({}, { scope: 'blocks', includeDate: false })}
          .options=${{
            chart: { spacing: [12, 16, 12, 16] },
            colors: ['var(--btc-blue)', 'var(--btc-green)'],
            yAxis: [
              {
                title: { text: 'Avg Transactions / Block' },
                labels: { format: '{value:,.0f}' },
              },
              {
                title: { text: 'SegWit Witness Share (%)' },
                labels: {
                  formatter() {
                    return `${(this.value * 100).toFixed(0)}%`;
                  },
                },
                opposite: true,
              },
            ],
            series: [
              { name: 'Avg Tx / Block', type: 'column', yAxis: 0 },
              { name: 'SegWit Witness Share', type: 'spline', yAxis: 1 },
            ],
          }}
        ></app-chart>
      </section>

      <section class="da-grid-1">
        <app-grid
          id="grid-utxo-addresses"
          looker-model=${MODEL_NAME}
          explore="btc_transactions"
          title="Top 25 Active Recipient Addresses (Double BigQuery UNNEST)"
          height="380px"
          show-row-count
          .query=${{
            fields: [
              'btc_transactions__outputs__addresses.address',
              'btc_transactions__outputs.script_category',
              'btc_transactions__outputs.outputs_count',
              'btc_transactions__outputs.total_output_utxo_btc_amount',
            ],
            sorts: ['btc_transactions__outputs.total_output_utxo_btc_amount desc'],
            limit: '25',
          }}
          .filters=${this.getEffectiveFilters(
            { 'btc_transactions__outputs__addresses.address': '-NULL' },
            { scope: 'utxo' }
          )}
          .columnDefs=${[
            {
              field: 'btc_transactions__outputs__addresses.address',
              headerName: 'Recipient Bitcoin Address',
              flex: 2,
              minWidth: 260,
            },
            createBadgeCol({
              field: 'btc_transactions__outputs.script_category',
              headerName: 'Script Standard',
              badgeClassMap: SCRIPT_BADGE_MAP,
              minWidth: 185,
            }),
            createNumericCol({
              field: 'btc_transactions__outputs.outputs_count',
              headerName: 'UTXO Outputs',
              format: 'int',
              minWidth: 120,
            }),
            createNumericCol({
              field: 'btc_transactions__outputs.total_output_utxo_btc_amount',
              headerName: 'Received Volume (BTC)',
              format: 'decimal2',
              minWidth: 165,
            }),
          ]}
        ></app-grid>
      </section>
    `;
  }

  render() {
    return html`
      <style>
        :root {
          --btc-accent: #f7931a;
          --btc-accent-soft: rgba(247, 147, 26, 0.14);
          --btc-blue: #1a73e8;
          --btc-green: #0f9d58;
          --btc-red: #d93025;
          --btc-purple: #9334e6;
          --btc-teal: #00897b;
          --btc-muted-chart: #80868b;
          --btc-hero-bg: linear-gradient(135deg, rgba(247, 147, 26, 0.09), rgba(26, 115, 232, 0.08));
          --btc-hero-border: rgba(247, 147, 26, 0.28);
          --btc-pill-bg: rgba(26, 115, 232, 0.10);
          --btc-pill-border: rgba(26, 115, 232, 0.30);
          --btc-code-bg: rgba(15, 23, 42, 0.06);
        }

        .dark-theme {
          --btc-accent: #f7931a;
          --btc-accent-soft: rgba(247, 147, 26, 0.18);
          --btc-blue: #60a5fa;
          --btc-green: #34d399;
          --btc-red: #f87171;
          --btc-purple: #c084fc;
          --btc-teal: #2dd4bf;
          --btc-muted-chart: #94a3b8;
          --btc-hero-bg: linear-gradient(135deg, rgba(247, 147, 26, 0.14), rgba(59, 130, 246, 0.14));
          --btc-hero-border: rgba(247, 147, 26, 0.35);
          --btc-pill-bg: rgba(96, 165, 250, 0.16);
          --btc-pill-border: rgba(96, 165, 250, 0.35);
          --btc-code-bg: rgba(255, 255, 255, 0.07);
        }

        .btc-shell {
          --app-primary: var(--btc-accent);
        }

        .btc-hero {
          display: flex;
          flex-wrap: wrap;
          justify-content: space-between;
          align-items: center;
          gap: 16px;
          padding: 18px 22px;
          border-radius: 16px;
          background: var(--btc-hero-bg);
          border: 1px solid var(--btc-hero-border);
        }

        .btc-title-group {
          display: flex;
          flex-direction: column;
          gap: 4px;
        }

        .btc-eyebrow-row {
          display: flex;
          align-items: center;
          gap: 8px;
          flex-wrap: wrap;
        }

        .btc-badge {
          display: inline-flex;
          align-items: center;
          padding: 2px 10px;
          border-radius: 999px;
          font-size: 11px;
          font-weight: 700;
          letter-spacing: 0.04em;
          text-transform: uppercase;
          background: var(--btc-accent-soft);
          color: var(--btc-accent);
        }

        .btc-badge-alt {
          background: var(--btc-pill-bg);
          color: var(--btc-blue);
        }

        .btc-hero-title {
          margin: 0;
          font-size: 22px;
          font-weight: 800;
          color: var(--app-text);
          letter-spacing: -0.02em;
        }

        .btc-hero-sub {
          margin: 0;
          font-size: 13px;
          color: var(--app-muted);
        }

        .btc-controls {
          display: flex;
          flex-wrap: wrap;
          align-items: center;
          gap: 12px;
        }

        .btc-nav-row {
          display: flex;
          flex-wrap: wrap;
          justify-content: space-between;
          align-items: center;
          gap: 12px;
        }

        .btc-cf-bar {
          display: flex;
          flex-wrap: wrap;
          align-items: center;
          gap: 8px;
          padding: 10px 14px;
          border-radius: 12px;
          background: var(--app-card-bg);
          border: 1px solid var(--btc-pill-border);
        }

        .btc-cf-label {
          font-size: 12px;
          font-weight: 600;
          color: var(--app-muted);
        }

        .btc-cf-chip {
          display: inline-flex;
          align-items: center;
          gap: 6px;
          padding: 4px 10px;
          border-radius: 999px;
          border: 1px solid var(--btc-pill-border);
          background: var(--btc-pill-bg);
          color: var(--app-text);
          font-size: 12px;
          cursor: pointer;
        }

        .btc-cf-close {
          font-weight: 700;
          color: var(--btc-blue);
        }

        .btc-cf-clear {
          padding: 4px 10px;
          border-radius: 8px;
          border: 1px solid var(--app-border);
          background: transparent;
          color: var(--app-muted);
          font-size: 12px;
          font-weight: 600;
          cursor: pointer;
        }

        .btc-switcher-card {
          padding: 16px 18px;
        }

        .btc-switcher-header {
          display: flex;
          flex-wrap: wrap;
          justify-content: space-between;
          align-items: center;
          gap: 12px;
          margin-bottom: 12px;
        }

        .btc-card-title {
          margin: 0;
          font-size: 15px;
          font-weight: 700;
          color: var(--app-text);
        }

        .btc-card-sub {
          margin: 2px 0 0;
          font-size: 12px;
          color: var(--app-muted);
        }

        .btc-inspector {
          padding: 16px 20px;
          border-radius: 16px;
          background: var(--app-card-bg);
          border: 1px solid var(--btc-hero-border);
          display: flex;
          flex-direction: column;
          gap: 14px;
        }

        .btc-inspector-head {
          display: flex;
          justify-content: space-between;
          align-items: flex-start;
          gap: 12px;
        }

        .btc-inspector-eyebrow {
          font-size: 11px;
          font-weight: 700;
          text-transform: uppercase;
          letter-spacing: 0.05em;
          color: var(--btc-accent);
        }

        .btc-inspector-hash {
          margin-top: 4px;
          font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace;
          font-size: 12px;
          word-break: break-all;
          padding: 4px 8px;
          border-radius: 6px;
          background: var(--btc-code-bg);
          color: var(--app-text);
        }

        .btc-inspector-metrics {
          display: grid;
          grid-template-columns: repeat(auto-fit, minmax(min(170px, 100%), 1fr));
          gap: 12px;
        }

        .btc-inspector-stat {
          display: flex;
          flex-direction: column;
          gap: 3px;
          padding: 10px 12px;
          border-radius: 10px;
          background: var(--btc-code-bg);
        }

        .btc-stat-label {
          font-size: 11px;
          color: var(--app-muted);
        }

        .btc-stat-value {
          font-size: 13px;
          font-weight: 700;
          color: var(--app-text);
        }
      </style>

      <div class="da-container btc-shell ${this.isDark ? 'dark-theme' : ''}">
        <header class="btc-hero">
          <div class="btc-title-group">
            <div class="btc-eyebrow-row">
              <span class="btc-badge">crypto_bitcoin</span>
              <span class="btc-badge btc-badge-alt">google_trends</span>
              <span class="btc-badge btc-badge-alt">BigQuery Public Data</span>
            </div>
            <h1 class="btc-hero-title">Bitcoin Intelligence Command Center</h1>
            <p class="btc-hero-sub">
              Live Looker Data App unifying on-chain Bitcoin telemetry, BigQuery nested UTXO flows, and global search momentum
            </p>
          </div>
          <div class="btc-controls">
            ${this.renderThemeToggle({ lightLabel: 'Light', darkLabel: 'Dark' })}
          </div>
        </header>

        <div class="btc-nav-row">
          <div class="da-tabs">
            <button
              class="da-tab-btn ${this.activeTab === 'pulse' ? 'active' : ''}"
              @click=${() => this.switchTab('pulse')}
            >
              Executive Pulse
            </button>
            <button
              class="da-tab-btn ${this.activeTab === 'transactions' ? 'active' : ''}"
              @click=${() => this.switchTab('transactions')}
            >
              Transactions, Fees & Whales
            </button>
            <button
              class="da-tab-btn ${this.activeTab === 'utxo' ? 'active' : ''}"
              @click=${() => this.switchTab('utxo')}
            >
              UTXO & Halving Eras
            </button>
          </div>

          <div class="da-filter-bar">
            ${this.activeTab === 'pulse' ? html`
              <app-select
                label="Horizon"
                .value=${this.pulseHorizon}
                .options=${PULSE_HORIZON_OPTIONS}
                @change=${(e) => { this.pulseHorizon = e.detail.value; }}
              ></app-select>
              <app-select
                label="Feed"
                .value=${this.trendsFeed}
                .options=${TRENDS_FEED_OPTIONS}
                @change=${(e) => { this.trendsFeed = e.detail.value; }}
              ></app-select>
            ` : nothing}

            ${this.activeTab === 'transactions' ? html`
              <app-select
                label="Window"
                .value=${this.txWindow}
                .options=${TX_WINDOW_OPTIONS}
                @change=${(e) => { this.txWindow = e.detail.value; }}
              ></app-select>
            ` : nothing}

            ${this.activeTab === 'utxo' ? html`
              <app-select
                label="UNNEST Window"
                .value=${this.utxoWindow}
                .options=${UTXO_WINDOW_OPTIONS}
                @change=${(e) => { this.utxoWindow = e.detail.value; }}
              ></app-select>
            ` : nothing}
          </div>
        </div>

        ${this._renderCrossFilterBar()}

        ${this.activeTab === 'pulse' ? this._renderPulseTab() : nothing}
        ${this.activeTab === 'transactions' ? this._renderTransactionsTab() : nothing}
        ${this.activeTab === 'utxo' ? this._renderUtxoTab() : nothing}
      </div>
    `;
  }
}

if (!customElements.get(elementName)) {
  customElements.define(elementName, BitcoinIntelligenceCommandCenter);
}
export default BitcoinIntelligenceCommandCenter;
