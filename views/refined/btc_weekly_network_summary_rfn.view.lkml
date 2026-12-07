include: "/views/raw/btc_weekly_network_summary.view.lkml"

view: +btc_weekly_network_summary {
  # ============================================================================
  # 1. KEYS
  # ============================================================================

  dimension_group: week {
    label: "Network Week"
    description: "Sunday-anchored calendar week matching Google Trends weekly grain."
  }

  # ============================================================================
  # 2. DIMENSIONS
  # ============================================================================

  dimension: blocks_mined {
    hidden: yes
    label: "Weekly Blocks Mined (Raw)"
  }

  dimension: is_complete_week {
    label: "Is Complete Week?"
    description: "Yes for completed Sunday-to-Saturday weeks prior to the current partial calendar week."
    type: yesno
    sql: ${week_raw} < DATE_TRUNC(CURRENT_DATE(), WEEK(SUNDAY)) ;;
  }

  dimension: max_block_number {
    group_label: "Block Range"
    label: "Week Ending Block Height"
    description: "Highest Bitcoin block height mined during this week."
    value_format_name: decimal_0
  }

  dimension: min_block_number {
    group_label: "Block Range"
    label: "Week Starting Block Height"
    description: "Lowest Bitcoin block height mined during this week."
    value_format_name: decimal_0
  }

  dimension: pop_period_group {
    view_label: "_PoP"
    label: "Comparison Period"
    description: "Categorizes weeks into Selected Period, Previous Period, or Not in time period."
    type: string
    case: {
      when: {
        sql: ${week_raw} >= ${pop_filter_start_raw} AND ${week_raw} < ${pop_filter_end_raw} ;;
        label: "Selected Period"
      }
      when: {
        sql: ${week_raw} >= ${pop_previous_start_raw} AND ${week_raw} < ${pop_previous_end_raw} ;;
        label: "Previous Period"
      }
      else: "Not in time period"
    }
  }

  dimension: total_block_size_bytes {
    hidden: yes
  }

  dimension: total_block_weight {
    hidden: yes
  }

  dimension: total_stripped_size_bytes {
    hidden: yes
  }

  dimension: total_transactions {
    hidden: yes
  }

  # Hidden PoP Helper Dimensions (Sunday-week aligned)
  dimension_group: pop_filter_start {
    hidden: yes
    type: time
    datatype: date
    convert_tz: no
    timeframes: [raw, date]
    sql: COALESCE(CAST({% date_start pop_date_filter %} AS DATE), DATE_SUB(CURRENT_DATE(), INTERVAL 12 WEEK)) ;;
  }

  dimension_group: pop_filter_end {
    hidden: yes
    type: time
    datatype: date
    convert_tz: no
    timeframes: [raw, date]
    sql: COALESCE(CAST({% date_end pop_date_filter %} AS DATE), DATE_ADD(CURRENT_DATE(), INTERVAL 1 DAY)) ;;
  }

  dimension: pop_interval_days {
    hidden: yes
    type: number
    sql: GREATEST(DATE_DIFF(${pop_filter_end_raw}, ${pop_filter_start_raw}, DAY), 7) ;;
  }

  dimension_group: pop_previous_start {
    hidden: yes
    type: time
    datatype: date
    convert_tz: no
    timeframes: [raw, date]
    sql:
      DATE_SUB(${pop_filter_start_raw}, INTERVAL
        {% if pop_compare_to._parameter_value == "'Quarter'" %} 13 WEEK
        {% elsif pop_compare_to._parameter_value == "'Year'" %} 52 WEEK
        {% else %} ${pop_interval_days} DAY
        {% endif %}
      ) ;;
  }

  dimension_group: pop_previous_end {
    hidden: yes
    type: time
    datatype: date
    convert_tz: no
    timeframes: [raw, date]
    sql:
      DATE_SUB(${pop_filter_end_raw}, INTERVAL
        {% if pop_compare_to._parameter_value == "'Quarter'" %} 13 WEEK
        {% elsif pop_compare_to._parameter_value == "'Year'" %} 52 WEEK
        {% else %} ${pop_interval_days} DAY
        {% endif %}
      ) ;;
  }

  # ============================================================================
  # 3. MEASURES
  # ============================================================================

  measure: avg_block_size_mb {
    group_label: "Network Capacity & SegWit"
    label: "Avg Block Size (MB)"
    description: "Weighted average Bitcoin block size in megabytes across mined blocks."
    type: number
    sql: SAFE_DIVIDE(${total_block_size_bytes_amount}, ${blocks_mined_total} * 1000000.0) ;;
    value_format: "#,##0.00 \"MB\""
    drill_fields: []
    link: {
      label: "Weekly Block Size Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_weekly_network_summary.week_date,btc_weekly_network_summary.avg_block_size_mb&sorts=btc_weekly_network_summary.week_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: avg_block_utilization_pct {
    group_label: "Network Capacity & SegWit"
    label: "Avg Block Weight Utilization (%)"
    description: "Weighted average percentage of the 4M weight-unit Bitcoin block limit utilized."
    type: number
    sql: SAFE_DIVIDE(${total_block_weight_amount}, ${blocks_mined_total} * 4000000.0) ;;
    value_format_name: percent_1
    drill_fields: []
    link: {
      label: "Weekly Utilization Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_weekly_network_summary.week_date,btc_weekly_network_summary.avg_block_utilization_pct&sorts=btc_weekly_network_summary.week_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Utilization vs Search Interest Table"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=btc_weekly_network_summary.week_date,btc_weekly_network_summary.transactions_total,btc_weekly_network_summary.avg_block_utilization_pct,gtrends_btc_weekly_signals.average_search_interest_score&sorts=btc_weekly_network_summary.week_date+desc&limit=52&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: avg_transactions_per_block {
    group_label: "On-Chain Throughput"
    label: "Avg Transactions per Block"
    description: "Total confirmed transactions divided by total blocks mined in the period."
    type: number
    sql: SAFE_DIVIDE(${transactions_total}, ${blocks_mined_total}) ;;
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Weekly Avg Tx/Block Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_weekly_network_summary.week_date,btc_weekly_network_summary.avg_transactions_per_block&sorts=btc_weekly_network_summary.week_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: avg_witness_share_pct {
    group_label: "Network Capacity & SegWit"
    label: "Avg SegWit Witness Share (%)"
    description: "Share of total block bytes attributable to SegWit witness data."
    type: number
    sql: SAFE_DIVIDE(${total_block_size_bytes_amount} - ${total_stripped_size_bytes_amount}, ${total_block_size_bytes_amount}) ;;
    value_format_name: percent_1
    drill_fields: []
    link: {
      label: "Weekly Witness Share Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_weekly_network_summary.week_date,btc_weekly_network_summary.avg_witness_share_pct&sorts=btc_weekly_network_summary.week_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: blocks_mined_total {
    group_label: "On-Chain Throughput"
    label: "Total Blocks Mined"
    description: "Total number of Bitcoin blocks mined across selected weeks."
    type: sum
    sql: ${blocks_mined} ;;
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Weekly Blocks Mined Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_weekly_network_summary.week_date,btc_weekly_network_summary.blocks_mined_total&sorts=btc_weekly_network_summary.week_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: total_block_size_bytes_amount {
    hidden: yes
    type: sum
    sql: ${total_block_size_bytes} ;;
  }

  measure: total_block_weight_amount {
    hidden: yes
    type: sum
    sql: ${total_block_weight} ;;
  }

  measure: total_stripped_size_bytes_amount {
    hidden: yes
    type: sum
    sql: ${total_stripped_size_bytes} ;;
  }

  measure: transactions_total {
    group_label: "On-Chain Throughput"
    label: "Total Confirmed Transactions"
    description: "Total confirmed Bitcoin on-chain transactions across selected weeks."
    type: sum
    sql: ${total_transactions} ;;
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "Weekly Confirmed Transactions Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_weekly_network_summary.week_date,btc_weekly_network_summary.transactions_total&sorts=btc_weekly_network_summary.week_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Weekly Transactions vs Google Search Table"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=btc_weekly_network_summary.week_date,btc_weekly_network_summary.transactions_total,btc_weekly_network_summary.blocks_mined_total,gtrends_btc_weekly_signals.average_search_interest_score&sorts=btc_weekly_network_summary.week_date+desc&limit=52&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: weeks_count {
    group_label: "On-Chain Throughput"
    label: "Weeks Count"
    description: "Count of distinct weeks included in the query."
    type: count
    value_format_name: decimal_0
  }

  # PoP Scorecard Measures
  measure: pop_transactions_total_selected {
    view_label: "_PoP"
    label: "On-Chain Transactions (Selected Period)"
    description: "Total confirmed Bitcoin transactions during the selected PoP window."
    type: sum
    filters: [pop_period_group: "Selected Period"]
    sql: ${total_transactions} ;;
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "Weekly Transactions Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_weekly_network_summary.week_date,btc_weekly_network_summary.transactions_total&sorts=btc_weekly_network_summary.week_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_transactions_total_previous {
    view_label: "_PoP"
    hidden: yes
    type: sum
    filters: [pop_period_group: "Previous Period"]
    sql: ${total_transactions} ;;
  }

  measure: pop_transactions_total_change {
    view_label: "_PoP"
    label: "On-Chain Transactions PoP % Change"
    description: "Period-over-period % change in confirmed Bitcoin transactions."
    type: number
    sql: SAFE_DIVIDE(${pop_transactions_total_selected} - ${pop_transactions_total_previous}, ${pop_transactions_total_previous}) ;;
    value_format_name: percent_1
  }

  measure: pop_weight_selected {
    view_label: "_PoP"
    hidden: yes
    type: sum
    filters: [pop_period_group: "Selected Period"]
    sql: ${total_block_weight} ;;
  }

  measure: pop_blocks_selected {
    view_label: "_PoP"
    hidden: yes
    type: sum
    filters: [pop_period_group: "Selected Period"]
    sql: ${blocks_mined} ;;
  }

  measure: pop_weight_previous {
    view_label: "_PoP"
    hidden: yes
    type: sum
    filters: [pop_period_group: "Previous Period"]
    sql: ${total_block_weight} ;;
  }

  measure: pop_blocks_previous {
    view_label: "_PoP"
    hidden: yes
    type: sum
    filters: [pop_period_group: "Previous Period"]
    sql: ${blocks_mined} ;;
  }

  measure: pop_utilization_selected {
    view_label: "_PoP"
    label: "Avg Block Utilization % (Selected Period)"
    description: "Weighted average block weight utilization % during the selected PoP window."
    type: number
    sql: SAFE_DIVIDE(${pop_weight_selected}, ${pop_blocks_selected} * 4000000.0) ;;
    value_format_name: percent_1
    drill_fields: []
    link: {
      label: "Weekly Block Utilization Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_weekly_network_summary.week_date,btc_weekly_network_summary.avg_block_utilization_pct&sorts=btc_weekly_network_summary.week_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_utilization_previous {
    view_label: "_PoP"
    hidden: yes
    type: number
    sql: SAFE_DIVIDE(${pop_weight_previous}, ${pop_blocks_previous} * 4000000.0) ;;
  }

  measure: pop_utilization_change {
    view_label: "_PoP"
    label: "Avg Block Utilization PoP % Change"
    description: "Period-over-period % change in weighted block utilization."
    type: number
    sql: SAFE_DIVIDE(${pop_utilization_selected} - ${pop_utilization_previous}, ${pop_utilization_previous}) ;;
    value_format_name: percent_1
  }

  # ============================================================================
  # 4. FILTERS & PARAMETERS
  # ============================================================================

  filter: pop_date_filter {
    view_label: "_PoP"
    label: "Comparison Date Filter"
    description: "Select the weekly range to compare against the previous period."
    type: date
    default_value: "12 weeks"
  }

  parameter: pop_compare_to {
    view_label: "_PoP"
    label: "Compare To"
    description: "Select the offset interval for the previous period comparison."
    type: string
    allowed_value: { value: "Previous Period" }
    allowed_value: { value: "Quarter" }
    allowed_value: { value: "Year" }
    default_value: "Previous Period"
  }

  # ============================================================================
  # 5. SETS
  # ============================================================================

  set: weekly_network_detail {
    fields: [
      week_date,
      blocks_mined_total,
      transactions_total,
      avg_transactions_per_block,
      avg_block_utilization_pct,
      avg_witness_share_pct
    ]
  }
}
