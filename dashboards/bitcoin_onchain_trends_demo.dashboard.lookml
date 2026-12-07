- dashboard: bitcoin_onchain_trends_demo
  title: "Bitcoin On-Chain Intelligence × Google Trends"
  description: "Enterprise Looker + BigQuery Public Datasets demo combining crypto_bitcoin (blocks, transactions, nested UTXO inputs/outputs) with google_trends (international & US search momentum)."
  layout: newspaper
  preferred_viewer: dashboards-next
  crossfilter_enabled: true
  preferred_slug: "BtcOnchainTrendsDemo01"

  tabs:
    - name: executive_pulse
      label: "Executive Pulse"
    - name: transactions_fees
      label: "Transactions, Fees & Whales"
    - name: utxo_segwit
      label: "UTXO & Network Capacity"
    - name: global_search_trends
      label: "Global Search Radar"

  filters:
    - name: pulse_period
      title: "Weekly Pulse Window (Tabs 1 & 4)"
      type: field_filter
      default_value: "12 weeks ago for 12 weeks"
      allow_multiple_values: true
      required: false
      ui_config:
        type: advanced
        display: inline
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      field: btc_weekly_network_summary.pop_date_filter

    - name: tx_period
      title: "Transactions Window (Tabs 2 & 3)"
      type: field_filter
      default_value: "7 days"
      allow_multiple_values: true
      required: false
      ui_config:
        type: advanced
        display: inline
      model: demo_conversational_analytics_model
      explore: btc_transactions
      field: btc_transactions.pop_date_filter

    - name: country_filter
      title: "Country (Google Trends)"
      type: field_filter
      default_value: ""
      allow_multiple_values: true
      required: false
      ui_config:
        type: tag_list
        display: popover
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      field: gtrends_btc_weekly_signals.country_name

    - name: trends_feed
      title: "Trends Feed"
      type: field_filter
      default_value: ""
      allow_multiple_values: true
      required: false
      ui_config:
        type: button_group
        display: popover
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      field: gtrends_btc_weekly_signals.source_type

    - name: pop_compare_offset
      title: "PoP Comparison Offset"
      type: field_filter
      default_value: "Previous Period"
      allow_multiple_values: false
      required: false
      ui_config:
        type: dropdown_menu
        display: popover
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      field: btc_weekly_network_summary.pop_compare_to

  elements:
    # ==========================================================================
    # TAB 1: EXECUTIVE PULSE (ON-CHAIN x GOOGLE TRENDS)
    # ==========================================================================

    - name: header_executive_pulse
      type: text
      title_text: "<font color='#0A0909' size='5' weight='bold'>Bitcoin On-Chain Intelligence</font> <font color='#F7931A' size='5' weight='bold'>×</font> <font color='#1A73E8' size='5'>Google Trends Executive Pulse</font>"
      body_text: "Live cross-dataset federation joining <b>bigquery-public-data.crypto_bitcoin</b> with <b>bigquery-public-data.google_trends</b> across 40+ markets. Click any metric value to explore visual drill-downs."
      tab_name: executive_pulse
      row: 0
      col: 0
      width: 24
      height: 2

    - name: kpi_weekly_btc_tx
      title: "Confirmed Bitcoin Transactions"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: single_value
      fields: [btc_weekly_network_summary.pop_transactions_total_selected, btc_weekly_network_summary.pop_transactions_total_change]
      listen:
        pulse_period: btc_weekly_network_summary.pop_date_filter
        pop_compare_offset: btc_weekly_network_summary.pop_compare_to
      custom_color_enabled: true
      custom_color: "#F7931A"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: executive_pulse
      row: 2
      col: 0
      width: 6
      height: 4

    - name: kpi_weekly_block_util
      title: "Avg Block Capacity Utilization"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: single_value
      fields: [btc_weekly_network_summary.pop_utilization_selected, btc_weekly_network_summary.pop_utilization_change]
      listen:
        pulse_period: btc_weekly_network_summary.pop_date_filter
        pop_compare_offset: btc_weekly_network_summary.pop_compare_to
      custom_color_enabled: true
      custom_color: "#1A73E8"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: executive_pulse
      row: 2
      col: 6
      width: 6
      height: 4

    - name: kpi_global_search_score
      title: "Global BTC Search Score (0-100)"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: single_value
      fields: [gtrends_btc_weekly_signals.pop_avg_search_score_selected, gtrends_btc_weekly_signals.pop_avg_search_score_change]
      listen:
        pulse_period: gtrends_btc_weekly_signals.pop_date_filter
        pop_compare_offset: gtrends_btc_weekly_signals.pop_compare_to
        country_filter: gtrends_btc_weekly_signals.country_name
        trends_feed: gtrends_btc_weekly_signals.source_type
      custom_color_enabled: true
      custom_color: "#0F9D58"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: executive_pulse
      row: 2
      col: 12
      width: 6
      height: 4

    - name: kpi_high_interest_regions
      title: "High-Interest Region-Weeks (>=50)"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: single_value
      fields: [gtrends_btc_weekly_signals.pop_high_interest_regions_selected, gtrends_btc_weekly_signals.pop_high_interest_regions_change]
      listen:
        pulse_period: gtrends_btc_weekly_signals.pop_date_filter
        pop_compare_offset: gtrends_btc_weekly_signals.pop_compare_to
        country_filter: gtrends_btc_weekly_signals.country_name
        trends_feed: gtrends_btc_weekly_signals.source_type
      custom_color_enabled: true
      custom_color: "#9334E6"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: executive_pulse
      row: 2
      col: 18
      width: 6
      height: 4

    - name: chart_onchain_vs_trends_dual
      title: "52-Week Correlation: Bitcoin On-Chain Transactions vs. Global Google Search Score"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: looker_line
      fields: [btc_weekly_network_summary.week_date, btc_weekly_network_summary.transactions_total, gtrends_btc_weekly_signals.average_search_interest_score]
      filters:
        btc_weekly_network_summary.week_date: "52 weeks ago for 52 weeks"
      listen:
        country_filter: gtrends_btc_weekly_signals.country_name
        trends_feed: gtrends_btc_weekly_signals.source_type
      sorts: [btc_weekly_network_summary.week_date asc]
      limit: 60
      show_view_names: false
      x_axis_gridlines: false
      y_axis_gridlines: true
      show_y_axis_labels: true
      show_y_axis_ticks: true
      show_x_axis_label: false
      show_x_axis_ticks: true
      legend_position: center
      interpolation: monotone
      point_style: none
      series_types:
        btc_weekly_network_summary.transactions_total: column
        gtrends_btc_weekly_signals.average_search_interest_score: line
      series_colors:
        btc_weekly_network_summary.transactions_total: "#FBD09D"
        gtrends_btc_weekly_signals.average_search_interest_score: "#1A73E8"
      y_axes:
        - label: "Weekly Confirmed Transactions"
          orientation: left
          series:
            - id: btc_weekly_network_summary.transactions_total
              name: "Weekly Confirmed Transactions"
        - label: "Avg Google Search Score (0-100)"
          orientation: right
          series:
            - id: gtrends_btc_weekly_signals.average_search_interest_score
              name: "Global BTC Search Score"
      tab_name: executive_pulse
      row: 6
      col: 0
      width: 16
      height: 8

    - name: chart_search_intent_donut
      title: "Global Bitcoin Search Intent Mix"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: looker_pie
      fields: [gtrends_btc_weekly_signals.normalized_search_intent, gtrends_btc_weekly_signals.signal_observations_count]
      filters:
        gtrends_btc_weekly_signals.normalized_search_intent: "-NULL"
      listen:
        pulse_period: btc_weekly_network_summary.week_date
        country_filter: gtrends_btc_weekly_signals.country_name
        trends_feed: gtrends_btc_weekly_signals.source_type
      sorts: [gtrends_btc_weekly_signals.signal_observations_count desc]
      limit: 10
      value_labels: legend
      label_type: labPer
      inner_radius: 55
      series_colors:
        "Price & FX Conversion": "#1A73E8"
        "General Bitcoin Interest": "#F7931A"
        "Market Volatility & News": "#EA4335"
        "Broader Crypto": "#34A853"
      tab_name: executive_pulse
      row: 6
      col: 16
      width: 8
      height: 8

    - name: chart_top_countries_momentum
      title: "Top 15 Markets by Bitcoin Search Interest Score"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: looker_bar
      fields: [gtrends_btc_weekly_signals.country_name, gtrends_btc_weekly_signals.average_search_interest_score]
      filters:
        gtrends_btc_weekly_signals.country_name: "-NULL"
      listen:
        pulse_period: btc_weekly_network_summary.week_date
        country_filter: gtrends_btc_weekly_signals.country_name
        trends_feed: gtrends_btc_weekly_signals.source_type
      sorts: [gtrends_btc_weekly_signals.average_search_interest_score desc]
      limit: 15
      show_view_names: false
      show_value_labels: true
      x_axis_gridlines: false
      y_axis_gridlines: true
      series_colors:
        gtrends_btc_weekly_signals.average_search_interest_score: "#1A73E8"
      tab_name: executive_pulse
      row: 14
      col: 0
      width: 12
      height: 8

    - name: grid_weekly_pulse_summary
      title: "Weekly Network Throughput × Search Pulse Scorecard"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: looker_grid
      fields: [btc_weekly_network_summary.week_date, btc_weekly_network_summary.blocks_mined_total, btc_weekly_network_summary.transactions_total, btc_weekly_network_summary.avg_block_utilization_pct, gtrends_btc_weekly_signals.average_search_interest_score, gtrends_btc_weekly_signals.trending_countries_count]
      listen:
        pulse_period: btc_weekly_network_summary.week_date
        country_filter: gtrends_btc_weekly_signals.country_name
        trends_feed: gtrends_btc_weekly_signals.source_type
      sorts: [btc_weekly_network_summary.week_date desc]
      limit: 26
      show_view_names: false
      show_row_numbers: true
      size_to_fit: true
      table_theme: white
      tab_name: executive_pulse
      row: 14
      col: 12
      width: 12
      height: 8

    # ==========================================================================
    # TAB 2: TRANSACTIONS, FEES & WHALES
    # ==========================================================================

    - name: header_transactions_fees
      type: text
      title_text: "<font color='#0A0909' size='5' weight='bold'>Bitcoin Transactions :</font> <font color='#F7931A' size='5'>Economics, Fee Pressure & Whale Activity</font>"
      body_text: "Partition-pruned BigQuery analytics over <b>crypto_bitcoin.transactions</b> tracking daily BTC settlement volume, sat/vB fee markets, and >=100 BTC whale transfers."
      tab_name: transactions_fees
      row: 0
      col: 0
      width: 24
      height: 2

    - name: kpi_tx_count
      title: "Confirmed Transactions"
      model: demo_conversational_analytics_model
      explore: btc_transactions
      type: single_value
      fields: [btc_transactions.pop_transactions_count_selected, btc_transactions.pop_transactions_count_change]
      listen:
        tx_period: btc_transactions.pop_date_filter
      custom_color_enabled: true
      custom_color: "#1A73E8"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: transactions_fees
      row: 2
      col: 0
      width: 6
      height: 4

    - name: kpi_btc_volume
      title: "Gross On-Chain Volume (BTC)"
      model: demo_conversational_analytics_model
      explore: btc_transactions
      type: single_value
      fields: [btc_transactions.pop_total_output_btc_selected, btc_transactions.pop_total_output_btc_change]
      listen:
        tx_period: btc_transactions.pop_date_filter
      custom_color_enabled: true
      custom_color: "#F7931A"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: transactions_fees
      row: 2
      col: 6
      width: 6
      height: 4

    - name: kpi_miner_fees_btc
      title: "Total Miner Fees (BTC)"
      model: demo_conversational_analytics_model
      explore: btc_transactions
      type: single_value
      fields: [btc_transactions.pop_total_fees_btc_selected, btc_transactions.pop_total_fees_btc_change]
      listen:
        tx_period: btc_transactions.pop_date_filter
      custom_color_enabled: true
      custom_color: "#0F9D58"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: transactions_fees
      row: 2
      col: 12
      width: 6
      height: 4

    - name: kpi_fee_rate_sat_vb
      title: "Weighted Network Fee Rate"
      model: demo_conversational_analytics_model
      explore: btc_transactions
      type: single_value
      fields: [btc_transactions.pop_weighted_fee_rate_selected, btc_transactions.pop_weighted_fee_rate_change]
      listen:
        tx_period: btc_transactions.pop_date_filter
      custom_color_enabled: true
      custom_color: "#EA4335"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: true
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: transactions_fees
      row: 2
      col: 18
      width: 6
      height: 4

    - name: chart_daily_volume_vs_feerate
      title: "Daily On-Chain BTC Volume vs. Weighted Fee Rate (sat/vB)"
      model: demo_conversational_analytics_model
      explore: btc_transactions
      type: looker_line
      fields: [btc_transactions.block_timestamp_date, btc_transactions.total_output_btc_amount, btc_transactions.weighted_avg_fee_rate_sat_vb]
      listen:
        tx_period: btc_transactions.block_timestamp_date
      sorts: [btc_transactions.block_timestamp_date asc]
      limit: 90
      show_view_names: false
      x_axis_gridlines: false
      y_axis_gridlines: true
      legend_position: center
      interpolation: monotone
      series_types:
        btc_transactions.total_output_btc_amount: column
        btc_transactions.weighted_avg_fee_rate_sat_vb: line
      series_colors:
        btc_transactions.total_output_btc_amount: "#FBD09D"
        btc_transactions.weighted_avg_fee_rate_sat_vb: "#EA4335"
      y_axes:
        - label: "Total On-Chain Volume (BTC)"
          orientation: left
          series:
            - id: btc_transactions.total_output_btc_amount
              name: "On-Chain Volume (BTC)"
        - label: "Weighted Fee Rate (sat/vB)"
          orientation: right
          series:
            - id: btc_transactions.weighted_avg_fee_rate_sat_vb
              name: "Fee Rate (sat/vB)"
      tab_name: transactions_fees
      row: 6
      col: 0
      width: 16
      height: 8

    - name: chart_tx_value_tiers_donut
      title: "Transactions by Value Tier"
      model: demo_conversational_analytics_model
      explore: btc_transactions
      type: looker_pie
      fields: [btc_transactions.transaction_value_tier, btc_transactions.transactions_count]
      filters:
        btc_transactions.transaction_value_tier: "-NULL"
      listen:
        tx_period: btc_transactions.block_timestamp_date
      sorts: [btc_transactions.transaction_value_tier asc]
      limit: 10
      value_labels: legend
      label_type: labPer
      inner_radius: 55
      tab_name: transactions_fees
      row: 6
      col: 16
      width: 8
      height: 8

    - name: chart_fee_priority_tiers
      title: "Fee Market Distribution: Tx Count vs. Total Miner Fees (BTC)"
      model: demo_conversational_analytics_model
      explore: btc_transactions
      type: looker_column
      fields: [btc_transactions.fee_priority_tier, btc_transactions.transactions_count, btc_transactions.total_fees_btc_amount]
      filters:
        btc_transactions.fee_priority_tier: "-NULL"
      listen:
        tx_period: btc_transactions.block_timestamp_date
      sorts: [btc_transactions.fee_priority_tier asc]
      limit: 10
      show_view_names: false
      legend_position: center
      series_types:
        btc_transactions.transactions_count: column
        btc_transactions.total_fees_btc_amount: line
      series_colors:
        btc_transactions.transactions_count: "#1A73E8"
        btc_transactions.total_fees_btc_amount: "#0F9D58"
      y_axes:
        - label: "Transactions Count"
          orientation: left
          series:
            - id: btc_transactions.transactions_count
              name: "Transactions Count"
        - label: "Total Miner Fees (BTC)"
          orientation: right
          series:
            - id: btc_transactions.total_fees_btc_amount
              name: "Miner Fees (BTC)"
      tab_name: transactions_fees
      row: 14
      col: 0
      width: 10
      height: 8

    - name: grid_recent_whales
      title: "Largest Whale Transactions (>=100 BTC) — Click Hash for Mempool.space"
      model: demo_conversational_analytics_model
      explore: btc_transactions
      type: looker_grid
      fields: [btc_transactions.block_timestamp_time, btc_transactions.hash, btc_transactions.output_value_btc, btc_transactions.fee_btc, btc_transactions.fee_sat_per_vbyte, btc_transactions.input_count, btc_transactions.output_count]
      filters:
        btc_transactions.is_whale_transaction: "Yes"
      listen:
        tx_period: btc_transactions.block_timestamp_date
      sorts: [btc_transactions.output_value_btc desc]
      limit: 25
      show_view_names: false
      show_row_numbers: true
      size_to_fit: true
      table_theme: white
      tab_name: transactions_fees
      row: 14
      col: 10
      width: 14
      height: 8

    # ==========================================================================
    # TAB 3: UTXO FLOWS & NETWORK CAPACITY (BIGQUERY UNNEST)
    # ==========================================================================

    - name: header_utxo_segwit
      type: text
      title_text: "<font color='#0A0909' size='5' weight='bold'>UTXO Flows & Network Capacity :</font> <font color='#0F9D58' size='5'>BigQuery UNNEST & SegWit Adoption</font>"
      body_text: "Showcases Looker's native BigQuery <b>LEFT JOIN UNNEST</b> on repeated <code>ARRAY&lt;RECORD&gt;</code> outputs & addresses alongside full-history Bitcoin halving era telemetry."
      tab_name: utxo_segwit
      row: 0
      col: 0
      width: 24
      height: 2

    - name: kpi_blocks_mined
      title: "Blocks Mined (30d)"
      model: demo_conversational_analytics_model
      explore: btc_blocks
      type: single_value
      fields: [btc_blocks.pop_blocks_count_selected, btc_blocks.pop_blocks_count_change]
      filters:
        btc_blocks.pop_date_filter: "30 days"
      custom_color_enabled: true
      custom_color: "#1A73E8"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Prior 30d"
      tab_name: utxo_segwit
      row: 2
      col: 0
      width: 6
      height: 4

    - name: kpi_avg_tx_per_block
      title: "Avg Tx per Block (30d)"
      model: demo_conversational_analytics_model
      explore: btc_blocks
      type: single_value
      fields: [btc_blocks.pop_avg_tx_per_block_selected, btc_blocks.pop_avg_tx_per_block_change]
      filters:
        btc_blocks.pop_date_filter: "30 days"
      custom_color_enabled: true
      custom_color: "#F7931A"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Prior 30d"
      tab_name: utxo_segwit
      row: 2
      col: 6
      width: 6
      height: 4

    - name: kpi_segwit_adoption
      title: "SegWit Adoption Rate"
      model: demo_conversational_analytics_model
      explore: btc_transactions
      type: single_value
      fields: [btc_transactions.pop_segwit_adoption_selected, btc_transactions.pop_segwit_adoption_change]
      listen:
        tx_period: btc_transactions.pop_date_filter
      custom_color_enabled: true
      custom_color: "#0F9D58"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: utxo_segwit
      row: 2
      col: 12
      width: 6
      height: 4

    - name: kpi_witness_share
      title: "Avg SegWit Witness Share (30d)"
      model: demo_conversational_analytics_model
      explore: btc_blocks
      type: single_value
      fields: [btc_blocks.pop_avg_witness_share_selected, btc_blocks.pop_avg_witness_share_change]
      filters:
        btc_blocks.pop_date_filter: "30 days"
      custom_color_enabled: true
      custom_color: "#9334E6"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Prior 30d"
      tab_name: utxo_segwit
      row: 2
      col: 18
      width: 6
      height: 4

    - name: chart_output_scripts_donut
      title: "UTXO Output Standards (BigQuery UNNEST — Last 3 Days)"
      model: demo_conversational_analytics_model
      explore: btc_transactions
      type: looker_pie
      fields: [btc_transactions__outputs.script_category, btc_transactions__outputs.outputs_count]
      filters:
        btc_transactions.block_timestamp_date: "3 days"
        btc_transactions__outputs.script_category: "-NULL"
      sorts: [btc_transactions__outputs.outputs_count desc]
      limit: 10
      value_labels: legend
      label_type: labPer
      inner_radius: 55
      tab_name: utxo_segwit
      row: 6
      col: 0
      width: 10
      height: 8

    - name: chart_output_scripts_btc_volume
      title: "BTC Volume Moved by Output Script Standard (BigQuery UNNEST)"
      model: demo_conversational_analytics_model
      explore: btc_transactions
      type: looker_column
      fields: [btc_transactions__outputs.script_category, btc_transactions__outputs.total_output_utxo_btc_amount]
      filters:
        btc_transactions.block_timestamp_date: "3 days"
        btc_transactions__outputs.script_category: "-NULL"
      sorts: [btc_transactions__outputs.total_output_utxo_btc_amount desc]
      limit: 10
      show_view_names: false
      show_value_labels: true
      series_colors:
        btc_transactions__outputs.total_output_utxo_btc_amount: "#F7931A"
      tab_name: utxo_segwit
      row: 6
      col: 10
      width: 14
      height: 8

    - name: chart_halving_era_evolution
      title: "Bitcoin Evolution Across All 5 Halving Eras: Tx/Block vs. SegWit Witness Share"
      model: demo_conversational_analytics_model
      explore: btc_blocks
      type: looker_column
      fields: [btc_blocks.halving_era, btc_blocks.average_transactions_per_block, btc_blocks.average_witness_share_pct]
      sorts: [btc_blocks.halving_era asc]
      limit: 10
      show_view_names: false
      legend_position: center
      series_types:
        btc_blocks.average_transactions_per_block: column
        btc_blocks.average_witness_share_pct: line
      series_colors:
        btc_blocks.average_transactions_per_block: "#1A73E8"
        btc_blocks.average_witness_share_pct: "#0F9D58"
      y_axes:
        - label: "Avg Transactions per Block"
          orientation: left
          series:
            - id: btc_blocks.average_transactions_per_block
              name: "Avg Tx / Block"
        - label: "Avg SegWit Witness Share (%)"
          orientation: right
          series:
            - id: btc_blocks.average_witness_share_pct
              name: "SegWit Witness Share (%)"
      tab_name: utxo_segwit
      row: 14
      col: 0
      width: 12
      height: 8

    - name: grid_top_recipient_addresses
      title: "Top 20 Active Recipient Addresses (Double UNNEST — Last 2 Days)"
      model: demo_conversational_analytics_model
      explore: btc_transactions
      type: looker_grid
      fields: [btc_transactions__outputs__addresses.address, btc_transactions__outputs.script_category, btc_transactions__outputs.outputs_count, btc_transactions__outputs.total_output_utxo_btc_amount]
      filters:
        btc_transactions.block_timestamp_date: "2 days"
        btc_transactions__outputs__addresses.address: "-NULL"
      sorts: [btc_transactions__outputs.total_output_utxo_btc_amount desc]
      limit: 20
      show_view_names: false
      show_row_numbers: true
      size_to_fit: true
      table_theme: white
      tab_name: utxo_segwit
      row: 14
      col: 12
      width: 12
      height: 8

    # ==========================================================================
    # TAB 4: GLOBAL SEARCH RADAR (GOOGLE TRENDS)
    # ==========================================================================

    - name: header_global_search_trends
      type: text
      title_text: "<font color='#0A0909' size='5' weight='bold'>Google Trends Crypto Radar :</font> <font color='#1A73E8' size='5'>Global Breakout Demand & Regional Heat</font>"
      body_text: "Tracks multilingual Bitcoin search momentum across <b>international_top_terms</b>, <b>international_top_rising_terms</b>, and <b>US top_rising_terms</b>."
      tab_name: global_search_trends
      row: 0
      col: 0
      width: 24
      height: 2

    - name: kpi_radar_search_score
      title: "Global Avg Search Score"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: single_value
      fields: [gtrends_btc_weekly_signals.pop_avg_search_score_selected, gtrends_btc_weekly_signals.pop_avg_search_score_change]
      listen:
        pulse_period: gtrends_btc_weekly_signals.pop_date_filter
        pop_compare_offset: gtrends_btc_weekly_signals.pop_compare_to
        country_filter: gtrends_btc_weekly_signals.country_name
        trends_feed: gtrends_btc_weekly_signals.source_type
      custom_color_enabled: true
      custom_color: "#1A73E8"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: global_search_trends
      row: 2
      col: 0
      width: 6
      height: 4

    - name: kpi_radar_rising_score
      title: "Rising Terms Avg Score"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: single_value
      fields: [gtrends_btc_weekly_signals.pop_rising_score_selected, gtrends_btc_weekly_signals.pop_rising_score_change]
      listen:
        pulse_period: gtrends_btc_weekly_signals.pop_date_filter
        pop_compare_offset: gtrends_btc_weekly_signals.pop_compare_to
        country_filter: gtrends_btc_weekly_signals.country_name
      custom_color_enabled: true
      custom_color: "#F7931A"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: global_search_trends
      row: 2
      col: 6
      width: 6
      height: 4

    - name: kpi_radar_high_interest
      title: "High-Interest Region-Weeks (>=50)"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: single_value
      fields: [gtrends_btc_weekly_signals.pop_high_interest_regions_selected, gtrends_btc_weekly_signals.pop_high_interest_regions_change]
      listen:
        pulse_period: gtrends_btc_weekly_signals.pop_date_filter
        pop_compare_offset: gtrends_btc_weekly_signals.pop_compare_to
        country_filter: gtrends_btc_weekly_signals.country_name
        trends_feed: gtrends_btc_weekly_signals.source_type
      custom_color_enabled: true
      custom_color: "#0F9D58"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: global_search_trends
      row: 2
      col: 12
      width: 6
      height: 4

    - name: kpi_radar_peak_surge
      title: "Peak Surge Region-Weeks (>=75)"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: single_value
      fields: [gtrends_btc_weekly_signals.pop_peak_score_regions_selected, gtrends_btc_weekly_signals.pop_peak_score_regions_change]
      listen:
        pulse_period: gtrends_btc_weekly_signals.pop_date_filter
        pop_compare_offset: gtrends_btc_weekly_signals.pop_compare_to
        country_filter: gtrends_btc_weekly_signals.country_name
        trends_feed: gtrends_btc_weekly_signals.source_type
      custom_color_enabled: true
      custom_color: "#EA4335"
      show_single_value_title: true
      show_comparison: true
      comparison_type: change
      comparison_reverse_colors: false
      show_comparison_label: true
      comparison_label: "vs Previous Period"
      tab_name: global_search_trends
      row: 2
      col: 18
      width: 6
      height: 4

    - name: map_global_btc_search
      title: "Global Bitcoin Search Interest Heatmap (40+ Countries)"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: looker_geo_choropleth
      fields: [gtrends_btc_weekly_signals.country_name, gtrends_btc_weekly_signals.average_search_interest_score]
      filters:
        gtrends_btc_weekly_signals.country_name: "-NULL"
      listen:
        pulse_period: btc_weekly_network_summary.week_date
        country_filter: gtrends_btc_weekly_signals.country_name
        trends_feed: gtrends_btc_weekly_signals.source_type
      sorts: [gtrends_btc_weekly_signals.average_search_interest_score desc]
      limit: 100
      map: world
      map_projection: mercator
      quantize_colors: false
      colors: ["#E8F0FE", "#669DF6", "#1A73E8", "#174EA6"]
      tab_name: global_search_trends
      row: 6
      col: 0
      width: 14
      height: 8

    - name: chart_rising_breakout_countries
      title: "Top Breakout Markets by Peak Rising % Gain"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: looker_bar
      fields: [gtrends_btc_weekly_signals.country_name, gtrends_btc_weekly_signals.max_percent_gain]
      filters:
        gtrends_btc_weekly_signals.country_name: "-NULL"
        gtrends_btc_weekly_signals.source_type: "Rising Term"
      listen:
        pulse_period: btc_weekly_network_summary.week_date
        country_filter: gtrends_btc_weekly_signals.country_name
      sorts: [gtrends_btc_weekly_signals.max_percent_gain desc]
      limit: 15
      show_view_names: false
      show_value_labels: true
      series_colors:
        gtrends_btc_weekly_signals.max_percent_gain: "#F7931A"
      tab_name: global_search_trends
      row: 6
      col: 14
      width: 10
      height: 8

    - name: chart_country_trends_timeseries
      title: "52-Week Bitcoin Search Momentum Across Key Markets"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: looker_line
      fields: [btc_weekly_network_summary.week_date, gtrends_btc_weekly_signals.country_name, gtrends_btc_weekly_signals.average_search_interest_score]
      pivots: [gtrends_btc_weekly_signals.country_name]
      filters:
        btc_weekly_network_summary.week_date: "52 weeks ago for 52 weeks"
        gtrends_btc_weekly_signals.country_name: "Australia, Brazil, Canada, France, Germany, United Kingdom"
      listen:
        trends_feed: gtrends_btc_weekly_signals.source_type
      sorts: [btc_weekly_network_summary.week_date asc, gtrends_btc_weekly_signals.country_name]
      limit: 60
      column_limit: 10
      show_view_names: false
      legend_position: center
      interpolation: monotone
      point_style: none
      tab_name: global_search_trends
      row: 14
      col: 0
      width: 14
      height: 8

    - name: grid_global_terms_leaderboard
      title: "Multilingual Bitcoin Search Terms Leaderboard"
      model: demo_conversational_analytics_model
      explore: btc_trends_pulse
      type: looker_grid
      fields: [gtrends_btc_weekly_signals.country_name, gtrends_btc_weekly_signals.term, gtrends_btc_weekly_signals.source_type, gtrends_btc_weekly_signals.average_search_interest_score, gtrends_btc_weekly_signals.max_percent_gain, gtrends_btc_weekly_signals.best_search_rank]
      filters:
        gtrends_btc_weekly_signals.country_name: "-NULL"
      listen:
        pulse_period: btc_weekly_network_summary.week_date
        country_filter: gtrends_btc_weekly_signals.country_name
        trends_feed: gtrends_btc_weekly_signals.source_type
      sorts: [gtrends_btc_weekly_signals.max_percent_gain desc, gtrends_btc_weekly_signals.average_search_interest_score desc]
      limit: 30
      show_view_names: false
      show_row_numbers: true
      size_to_fit: true
      table_theme: white
      tab_name: global_search_trends
      row: 14
      col: 14
      width: 10
      height: 8

    - name: grid_us_rising_context
      title: "US Google Trends Context: Top 20 Rising Terms Across 210 US DMAs (Latest Refresh)"
      model: demo_conversational_analytics_model
      explore: gtrends_us_rising
      type: looker_grid
      fields: [gtrends_top_rising_terms.term, gtrends_top_rising_terms.is_crypto_or_finance_term, gtrends_top_rising_terms.distinct_dmas_count, gtrends_top_rising_terms.max_percent_gain, gtrends_top_rising_terms.average_search_score]
      filters:
        gtrends_top_rising_terms.week_date: "4 weeks"
        gtrends_top_rising_terms.term: "-NULL"
      sorts: [gtrends_top_rising_terms.distinct_dmas_count desc, gtrends_top_rising_terms.max_percent_gain desc]
      limit: 20
      show_view_names: false
      show_row_numbers: true
      size_to_fit: true
      table_theme: white
      tab_name: global_search_trends
      row: 22
      col: 0
      width: 24
      height: 7
