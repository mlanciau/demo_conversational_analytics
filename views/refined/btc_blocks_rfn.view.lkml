include: "/views/raw/btc_blocks.view.lkml"

view: +btc_blocks {
  # ============================================================================
  # 1. KEYS
  # ============================================================================

  dimension: number {
    label: "Block Height"
    description: "Sequential height (number) of the Bitcoin block on the main chain."
    value_format_name: decimal_0
    link: {
      label: "Inspect Block on Mempool.space"
      url: "https://mempool.space/block/{{ value }}"
      icon_url: "https://mempool.space/favicon.ico"
    }
  }

  # ============================================================================
  # 2. DIMENSIONS
  # ============================================================================

  dimension: block_size_mb {
    group_label: "Block Capacity & SegWit"
    label: "Block Size (MB)"
    description: "Total serialized size of the block in megabytes."
    type: number
    sql: ${size} / 1000000.0 ;;
    value_format: "#,##0.00 \"MB\""
  }

  dimension: block_utilization_pct {
    group_label: "Block Capacity & SegWit"
    label: "Block Weight Utilization (%)"
    description: "Ratio of block weight to the 4,000,000 weight-unit Bitcoin consensus ceiling."
    type: number
    sql: SAFE_DIVIDE(${weight}, 4000000.0) ;;
    value_format_name: percent_1
  }

  dimension: halving_era {
    group_label: "Network Protocol"
    label: "Halving Era"
    description: "Bitcoin subsidy epoch based on block height (halving every 210,000 blocks)."
    type: string
    sql:
      CASE
        WHEN ${number} < 210000 THEN 'Era 1: 50 BTC (2009-2012)'
        WHEN ${number} < 420000 THEN 'Era 2: 25 BTC (2012-2016)'
        WHEN ${number} < 630000 THEN 'Era 3: 12.5 BTC (2016-2020)'
        WHEN ${number} < 840000 THEN 'Era 4: 6.25 BTC (2020-2024)'
        ELSE 'Era 5: 3.125 BTC (2024+)'
      END ;;
  }

  dimension: hash {
    group_label: "Block Identifiers"
    label: "Block Hash"
    description: "Cryptographic SHA-256d hash uniquely identifying this block."
  }

  dimension: is_full_block {
    group_label: "Block Capacity & SegWit"
    label: "Is Near-Full Block (>=95% Weight)"
    description: "Indicates whether block weight reached at least 95% of the 4M WU capacity limit."
    type: yesno
    sql: ${block_utilization_pct} >= 0.95 ;;
  }

  dimension: pop_period_group {
    view_label: "_PoP"
    label: "Comparison Period"
    description: "Categorizes blocks into Selected Period, Previous Period, or Not in time period."
    type: string
    case: {
      when: {
        sql: ${pop_data_raw} >= ${pop_filter_start_raw} AND ${pop_data_raw} < ${pop_filter_end_raw} ;;
        label: "Selected Period"
      }
      when: {
        sql: ${pop_data_raw} >= ${pop_previous_start_raw} AND ${pop_data_raw} < ${pop_previous_end_raw} ;;
        label: "Previous Period"
      }
      else: "Not in time period"
    }
  }

  dimension: size {
    group_label: "Block Capacity & SegWit"
    label: "Block Size (Bytes)"
    description: "Total size of block data in bytes, including SegWit witness data."
    value_format_name: decimal_0
  }

  dimension: stripped_size {
    group_label: "Block Capacity & SegWit"
    label: "Stripped Size (Bytes)"
    description: "Base block size in bytes excluding SegWit witness data."
    value_format_name: decimal_0
  }

  dimension: transaction_count {
    group_label: "Block Activity"
    label: "Block Transaction Count"
    description: "Number of confirmed transactions included inside this block."
    value_format_name: decimal_0
  }

  dimension: weight {
    group_label: "Block Capacity & SegWit"
    label: "Block Weight (WU)"
    description: "BIP-141 block weight (3 * stripped_size + size); maximum consensus limit is 4,000,000 WU."
    value_format_name: decimal_0
  }

  dimension: witness_data_share_pct {
    group_label: "Block Capacity & SegWit"
    label: "SegWit Witness Data Share (%)"
    description: "Percentage of total block bytes occupied by SegWit witness data."
    type: number
    sql: SAFE_DIVIDE(${size} - ${stripped_size}, ${size}) ;;
    value_format_name: percent_1
  }

  # Hidden PoP Helper Dimensions
  dimension_group: pop_data {
    hidden: yes
    type: time
    datatype: date
    convert_tz: no
    timeframes: [raw, date]
    sql: DATE(${timestamp_raw}) ;;
  }

  dimension_group: pop_filter_start {
    hidden: yes
    type: time
    datatype: date
    convert_tz: no
    timeframes: [raw, date]
    sql: COALESCE(CAST({% date_start pop_date_filter %} AS DATE), DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY)) ;;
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
    sql: GREATEST(DATE_DIFF(${pop_filter_end_raw}, ${pop_filter_start_raw}, DAY), 1) ;;
  }

  dimension_group: pop_previous_start {
    hidden: yes
    type: time
    datatype: date
    convert_tz: no
    timeframes: [raw, date]
    sql:
      DATE_SUB(${pop_filter_start_raw}, INTERVAL
        {% if pop_compare_to._parameter_value == "'Week'" %} 7 DAY
        {% elsif pop_compare_to._parameter_value == "'Month'" %} 1 MONTH
        {% elsif pop_compare_to._parameter_value == "'Quarter'" %} 3 MONTH
        {% elsif pop_compare_to._parameter_value == "'Year'" %} 1 YEAR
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
        {% if pop_compare_to._parameter_value == "'Week'" %} 7 DAY
        {% elsif pop_compare_to._parameter_value == "'Month'" %} 1 MONTH
        {% elsif pop_compare_to._parameter_value == "'Quarter'" %} 3 MONTH
        {% elsif pop_compare_to._parameter_value == "'Year'" %} 1 YEAR
        {% else %} ${pop_interval_days} DAY
        {% endif %}
      ) ;;
  }

  # ============================================================================
  # 3. MEASURES
  # ============================================================================

  measure: average_block_size_mb {
    group_label: "Block Capacity & SegWit"
    label: "Avg Block Size (MB)"
    description: "Average serialized size per mined Bitcoin block in megabytes."
    type: average
    sql: ${block_size_mb} ;;
    value_format: "#,##0.00 \"MB\""
    drill_fields: []
    link: {
      label: "Block Size Trend Over Time"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_blocks.timestamp_month,btc_blocks.average_block_size_mb&sorts=btc_blocks.timestamp_month+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Block Size by Halving Era"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=btc_blocks.halving_era,btc_blocks.average_block_size_mb&sorts=btc_blocks.halving_era+asc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: average_block_utilization_pct {
    group_label: "Block Capacity & SegWit"
    label: "Avg Block Utilization (%)"
    description: "Average percentage of the 4,000,000 weight-unit block cap used per block."
    type: average
    sql: ${block_utilization_pct} ;;
    value_format_name: percent_1
    drill_fields: []
    link: {
      label: "Utilization Trend Over Time"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_blocks.timestamp_date,btc_blocks.average_block_utilization_pct&sorts=btc_blocks.timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Inspect Largest Blocks"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=btc_blocks.number,btc_blocks.timestamp_time,btc_blocks.transaction_count,btc_blocks.block_size_mb,btc_blocks.block_utilization_pct&sorts=btc_blocks.weight+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: average_transactions_per_block {
    group_label: "Block Activity"
    label: "Avg Transactions per Block"
    description: "Average number of confirmed transactions packed into each Bitcoin block."
    type: average
    sql: ${transaction_count} ;;
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Tx/Block Trend Over Time"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_blocks.timestamp_date,btc_blocks.average_transactions_per_block&sorts=btc_blocks.timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Breakdown by Halving Era"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=btc_blocks.halving_era,btc_blocks.average_transactions_per_block&sorts=btc_blocks.halving_era+asc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: average_witness_share_pct {
    group_label: "Block Capacity & SegWit"
    label: "Avg SegWit Witness Share (%)"
    description: "Average share of block byte size attributed to SegWit witness signatures."
    type: average
    sql: ${witness_data_share_pct} ;;
    value_format_name: percent_1
    drill_fields: []
    link: {
      label: "Witness Share Evolution"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_blocks.timestamp_month,btc_blocks.average_witness_share_pct&sorts=btc_blocks.timestamp_month+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Witness Share by Halving Era"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=btc_blocks.halving_era,btc_blocks.average_witness_share_pct&sorts=btc_blocks.halving_era+asc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: blocks_count {
    group_label: "Block Activity"
    label: "Blocks Mined"
    description: "Total count of Bitcoin blocks mined."
    type: count
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Daily Blocks Mined Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_blocks.timestamp_date,btc_blocks.blocks_count&sorts=btc_blocks.timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Blocks by Halving Era"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=btc_blocks.halving_era,btc_blocks.blocks_count&sorts=btc_blocks.halving_era+asc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "View Recent Blocks Detail"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=btc_blocks.number,btc_blocks.timestamp_time,btc_blocks.transaction_count,btc_blocks.block_size_mb,btc_blocks.block_utilization_pct&sorts=btc_blocks.number+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: full_blocks_count {
    group_label: "Block Capacity & SegWit"
    label: "Near-Full Blocks Count"
    description: "Count of blocks utilizing at least 95% of the 4M weight-unit ceiling."
    type: count
    filters: [is_full_block: "Yes"]
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Near-Full Blocks Over Time"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_blocks.timestamp_date,btc_blocks.full_blocks_count&sorts=btc_blocks.timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: full_blocks_rate {
    group_label: "Block Capacity & SegWit"
    label: "Block Congestion Rate (% Full)"
    description: "Percentage of mined blocks that reached >=95% of maximum block weight."
    type: number
    sql: SAFE_DIVIDE(${full_blocks_count}, ${blocks_count}) ;;
    value_format_name: percent_1
    drill_fields: []
    link: {
      label: "Congestion Rate Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_blocks.timestamp_date,btc_blocks.full_blocks_rate&sorts=btc_blocks.timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: total_block_transactions_amount {
    group_label: "Block Activity"
    label: "Total Block Transactions"
    description: "Sum of all confirmed transactions across the selected Bitcoin blocks."
    type: sum
    sql: ${transaction_count} ;;
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "Daily Confirmed Transactions Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_blocks.timestamp_date,btc_blocks.total_block_transactions_amount&sorts=btc_blocks.timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Transactions by Halving Era"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=btc_blocks.halving_era,btc_blocks.total_block_transactions_amount&sorts=btc_blocks.halving_era+asc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  # PoP Scorecard Measures
  measure: pop_blocks_count_selected {
    view_label: "_PoP"
    label: "Blocks Mined (Selected Period)"
    description: "Total Bitcoin blocks mined during the selected PoP period."
    type: count
    filters: [pop_period_group: "Selected Period"]
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Daily Blocks Mined Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_blocks.timestamp_date,btc_blocks.blocks_count&sorts=btc_blocks.timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_blocks_count_previous {
    view_label: "_PoP"
    hidden: yes
    label: "Blocks Mined (Previous Period)"
    type: count
    filters: [pop_period_group: "Previous Period"]
    value_format_name: decimal_0
  }

  measure: pop_blocks_count_change {
    view_label: "_PoP"
    label: "Blocks Mined PoP % Change"
    description: "Percentage change in blocks mined compared to the previous period."
    type: number
    sql: SAFE_DIVIDE(${pop_blocks_count_selected} - ${pop_blocks_count_previous}, ${pop_blocks_count_previous}) ;;
    value_format_name: percent_1
  }

  measure: pop_avg_tx_per_block_selected {
    view_label: "_PoP"
    label: "Avg Tx / Block (Selected Period)"
    description: "Average confirmed transactions per block during the selected PoP period."
    type: average
    filters: [pop_period_group: "Selected Period"]
    sql: ${transaction_count} ;;
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Tx/Block Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_blocks.timestamp_date,btc_blocks.average_transactions_per_block&sorts=btc_blocks.timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_avg_tx_per_block_previous {
    view_label: "_PoP"
    hidden: yes
    label: "Avg Tx / Block (Previous Period)"
    type: average
    filters: [pop_period_group: "Previous Period"]
    sql: ${transaction_count} ;;
    value_format_name: decimal_0
  }

  measure: pop_avg_tx_per_block_change {
    view_label: "_PoP"
    label: "Avg Tx / Block PoP % Change"
    description: "Percentage change in average transactions per block vs. previous period."
    type: number
    sql: SAFE_DIVIDE(${pop_avg_tx_per_block_selected} - ${pop_avg_tx_per_block_previous}, ${pop_avg_tx_per_block_previous}) ;;
    value_format_name: percent_1
  }

  measure: pop_avg_utilization_selected {
    view_label: "_PoP"
    label: "Avg Block Utilization % (Selected Period)"
    description: "Average block weight utilization % during the selected PoP period."
    type: average
    filters: [pop_period_group: "Selected Period"]
    sql: ${block_utilization_pct} ;;
    value_format_name: percent_1
    drill_fields: []
    link: {
      label: "Block Utilization Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_blocks.timestamp_date,btc_blocks.average_block_utilization_pct&sorts=btc_blocks.timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_avg_utilization_previous {
    view_label: "_PoP"
    hidden: yes
    label: "Avg Block Utilization % (Previous Period)"
    type: average
    filters: [pop_period_group: "Previous Period"]
    sql: ${block_utilization_pct} ;;
    value_format_name: percent_1
  }

  measure: pop_avg_utilization_change {
    view_label: "_PoP"
    label: "Avg Block Utilization PoP % Change"
    description: "Percentage change in average block utilization vs. previous period."
    type: number
    sql: SAFE_DIVIDE(${pop_avg_utilization_selected} - ${pop_avg_utilization_previous}, ${pop_avg_utilization_previous}) ;;
    value_format_name: percent_1
  }

  measure: pop_avg_witness_share_selected {
    view_label: "_PoP"
    label: "Avg Witness Share % (Selected Period)"
    description: "Average SegWit witness byte share during the selected PoP period."
    type: average
    filters: [pop_period_group: "Selected Period"]
    sql: ${witness_data_share_pct} ;;
    value_format_name: percent_1
    drill_fields: []
    link: {
      label: "Witness Share Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_blocks.timestamp_date,btc_blocks.average_witness_share_pct&sorts=btc_blocks.timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_avg_witness_share_previous {
    view_label: "_PoP"
    hidden: yes
    label: "Avg Witness Share % (Previous Period)"
    type: average
    filters: [pop_period_group: "Previous Period"]
    sql: ${witness_data_share_pct} ;;
    value_format_name: percent_1
  }

  measure: pop_avg_witness_share_change {
    view_label: "_PoP"
    label: "Avg Witness Share PoP % Change"
    description: "Percentage change in SegWit witness data share vs. previous period."
    type: number
    sql: SAFE_DIVIDE(${pop_avg_witness_share_selected} - ${pop_avg_witness_share_previous}, ${pop_avg_witness_share_previous}) ;;
    value_format_name: percent_1
  }

  # ============================================================================
  # 4. FILTERS & PARAMETERS
  # ============================================================================

  filter: pop_date_filter {
    view_label: "_PoP"
    label: "Comparison Date Filter"
    description: "Select the current date range to compare against the previous period."
    type: date
    default_value: "30 days"
  }

  parameter: pop_compare_to {
    view_label: "_PoP"
    label: "Compare To"
    description: "Select the offset interval for the previous period comparison."
    type: string
    allowed_value: { value: "Previous Period" }
    allowed_value: { value: "Week" }
    allowed_value: { value: "Month" }
    allowed_value: { value: "Quarter" }
    allowed_value: { value: "Year" }
    default_value: "Previous Period"
  }

  # ============================================================================
  # 5. SETS
  # ============================================================================

  set: block_detail {
    fields: [
      number,
      timestamp_time,
      transaction_count,
      block_size_mb,
      block_utilization_pct,
      witness_data_share_pct,
      halving_era
    ]
  }
}
