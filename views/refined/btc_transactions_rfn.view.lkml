include: "/views/raw/btc_transactions.view.lkml"

view: +btc_transactions {
  # ============================================================================
  # 1. KEYS
  # ============================================================================

  dimension: hash {
    group_label: "Transaction Identifiers"
    label: "Transaction Hash"
    description: "Unique SHA-256d hash identifying this Bitcoin transaction."
    link: {
      label: "Inspect Transaction on Mempool.space"
      url: "https://mempool.space/tx/{{ value }}"
      icon_url: "https://mempool.space/favicon.ico"
    }
  }

  dimension: block_number {
    group_label: "Block Identifiers"
    label: "Block Height"
    description: "Height of the block containing this transaction."
    value_format_name: decimal_0
  }

  # ============================================================================
  # 2. DIMENSIONS
  # ============================================================================

  dimension: fee {
    group_label: "Fees & Economics"
    label: "Transaction Fee (Satoshis)"
    description: "Miner fee paid by this transaction in satoshis (1 BTC = 100,000,000 satoshis)."
    value_format: "#,##0 \"sats\""
  }

  dimension: fee_btc {
    group_label: "Fees & Economics"
    label: "Transaction Fee (BTC)"
    description: "Miner fee paid by this transaction expressed in BTC."
    type: number
    sql: ${fee} / 100000000.0 ;;
    value_format: "#,##0.000000 \"BTC\""
  }

  dimension: fee_priority_tier {
    group_label: "Fees & Economics"
    label: "Fee Priority Tier"
    description: "Categorizes transaction urgency based on fee rate in satoshis per virtual byte (sat/vB)."
    type: string
    sql:
      CASE
        WHEN ${is_coinbase} THEN 'Coinbase (Miner Reward)'
        WHEN ${fee_sat_per_vbyte} IS NULL OR ${fee_sat_per_vbyte} < 5 THEN '1. Economy (<5 sat/vB)'
        WHEN ${fee_sat_per_vbyte} < 20 THEN '2. Standard (5-20 sat/vB)'
        WHEN ${fee_sat_per_vbyte} < 50 THEN '3. Priority (20-50 sat/vB)'
        ELSE '4. Urgent (>=50 sat/vB)'
      END ;;
  }

  dimension: fee_sat_per_vbyte {
    group_label: "Fees & Economics"
    label: "Fee Rate (sat/vB)"
    description: "Transaction fee divided by virtual size in vBytes — standard Bitcoin mempool bidding unit."
    type: number
    sql: SAFE_DIVIDE(${fee}, ${virtual_size}) ;;
    value_format: "#,##0.0 \"sat/vB\""
  }

  dimension: input_count {
    group_label: "UTXO Structure"
    label: "Input Count"
    description: "Number of unspent transaction outputs (UTXOs) consumed as inputs."
    value_format_name: decimal_0
  }

  dimension: input_value {
    group_label: "Value & Volume"
    label: "Input Value (Satoshis)"
    description: "Total value of inputs in satoshis."
    value_format: "#,##0 \"sats\""
  }

  dimension: input_value_btc {
    group_label: "Value & Volume"
    label: "Input Value (BTC)"
    description: "Total BTC value consumed by inputs in this transaction."
    type: number
    sql: ${input_value} / 100000000.0 ;;
    value_format: "#,##0.0000 \"BTC\""
  }

  dimension: is_coinbase {
    group_label: "Transaction Classification"
    label: "Is Coinbase Transaction"
    description: "True if this is the first transaction in a block that mints newly mined BTC and collects fees."
  }

  dimension: is_segwit {
    group_label: "SegWit & Size"
    label: "Uses SegWit"
    description: "True when virtual_size is strictly smaller than serialized byte size, indicating SegWit witness discount."
    type: yesno
    sql: ${virtual_size} < ${size} ;;
  }

  dimension: is_whale_transaction {
    group_label: "Transaction Classification"
    label: "Is Whale Transaction (>=100 BTC)"
    description: "True if total output value transferred is at least 100 BTC."
    type: yesno
    sql: ${output_value_btc} >= 100 ;;
  }

  dimension: output_count {
    group_label: "UTXO Structure"
    label: "Output Count"
    description: "Number of new UTXO outputs created by this transaction."
    value_format_name: decimal_0
  }

  dimension: output_value {
    group_label: "Value & Volume"
    label: "Output Value (Satoshis)"
    description: "Total value of outputs in satoshis."
    value_format: "#,##0 \"sats\""
  }

  dimension: output_value_btc {
    group_label: "Value & Volume"
    label: "Output Value (BTC)"
    description: "Total BTC value transferred across outputs in this transaction."
    type: number
    sql: ${output_value} / 100000000.0 ;;
    value_format: "#,##0.0000 \"BTC\""
  }

  dimension: pop_period_group {
    view_label: "_PoP"
    label: "Comparison Period"
    description: "Categorizes transactions into Selected Period, Previous Period, or Not in time period."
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
    group_label: "SegWit & Size"
    label: "Transaction Size (Bytes)"
    description: "Total serialized transaction size in bytes."
    value_format: "#,##0 \"B\""
  }

  dimension: transaction_value_tier {
    group_label: "Transaction Classification"
    label: "Transaction Value Tier"
    description: "Segments Bitcoin transactions by total BTC output value from Dust (<0.001 BTC) to Whale (>=100 BTC)."
    type: string
    sql:
      CASE
        WHEN ${output_value_btc} < 0.001 THEN '1. Dust (<0.001 BTC)'
        WHEN ${output_value_btc} < 0.1 THEN '2. Micro (0.001 - 0.1 BTC)'
        WHEN ${output_value_btc} < 1 THEN '3. Retail (0.1 - 1 BTC)'
        WHEN ${output_value_btc} < 10 THEN '4. High-Value (1 - 10 BTC)'
        WHEN ${output_value_btc} < 100 THEN '5. Institutional (10 - 100 BTC)'
        ELSE '6. Whale (>=100 BTC)'
      END ;;
  }

  dimension: tx_type_label {
    group_label: "Transaction Classification"
    label: "Transaction Type"
    description: "Distinguishes miner coinbase reward transactions from standard peer-to-peer transfers."
    type: string
    sql: CASE WHEN ${is_coinbase} THEN 'Coinbase (Miner Reward)' ELSE 'Standard Transfer' END ;;
  }

  dimension: virtual_size {
    group_label: "SegWit & Size"
    label: "Virtual Size (vBytes)"
    description: "SegWit-weighted virtual size (weight / 4) used for fee rate calculations."
    value_format: "#,##0 \"vB\""
  }

  dimension: witness_discount_pct {
    group_label: "SegWit & Size"
    label: "SegWit Size Savings (%)"
    description: "Percentage reduction from raw byte size to SegWit virtual size."
    type: number
    sql: SAFE_DIVIDE(${size} - ${virtual_size}, ${size}) ;;
    value_format_name: percent_1
  }

  # Hidden PoP Helper Dimensions
  dimension_group: pop_data {
    hidden: yes
    type: time
    datatype: date
    convert_tz: no
    timeframes: [raw, date]
    sql: DATE(${block_timestamp_raw}) ;;
  }

  dimension_group: pop_filter_start {
    hidden: yes
    type: time
    datatype: date
    convert_tz: no
    timeframes: [raw, date]
    sql: COALESCE(CAST({% date_start pop_date_filter %} AS DATE), DATE_SUB(CURRENT_DATE(), INTERVAL 7 DAY)) ;;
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
        {% if pop_compare_to._parameter_value == "'Yesterday'" %} 1 DAY
        {% elsif pop_compare_to._parameter_value == "'Week'" %} 7 DAY
        {% elsif pop_compare_to._parameter_value == "'Month'" %} 1 MONTH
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
        {% if pop_compare_to._parameter_value == "'Yesterday'" %} 1 DAY
        {% elsif pop_compare_to._parameter_value == "'Week'" %} 7 DAY
        {% elsif pop_compare_to._parameter_value == "'Month'" %} 1 MONTH
        {% else %} ${pop_interval_days} DAY
        {% endif %}
      ) ;;
  }

  # ============================================================================
  # 3. MEASURES
  # ============================================================================

  measure: average_fee_satoshis {
    group_label: "Fees & Economics"
    label: "Avg Fee per Tx (sats)"
    description: "Average miner fee per transaction in satoshis."
    type: average
    sql: ${fee} ;;
    value_format: "#,##0 \"sats\""
    drill_fields: []
    link: {
      label: "Daily Avg Fee Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.average_fee_satoshis&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Avg Fee by Value Tier"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=btc_transactions.transaction_value_tier,btc_transactions.average_fee_satoshis&sorts=btc_transactions.transaction_value_tier+asc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: average_inputs_per_tx {
    group_label: "UTXO Structure"
    label: "Avg Inputs per Tx"
    description: "Average number of UTXOs spent per transaction."
    type: average
    sql: ${input_count} ;;
    value_format_name: decimal_2
    drill_fields: []
    link: {
      label: "Avg Inputs Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.average_inputs_per_tx&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: average_output_btc {
    group_label: "Value & Volume"
    label: "Avg Transaction Value (BTC)"
    description: "Average BTC transferred per transaction."
    type: average
    sql: ${output_value_btc} ;;
    value_format: "#,##0.0000 \"BTC\""
    drill_fields: []
    link: {
      label: "Daily Avg Tx Value Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.average_output_btc&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Inspect Largest Transactions"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=btc_transactions.block_timestamp_time,btc_transactions.hash,btc_transactions.output_value_btc,btc_transactions.fee_sat_per_vbyte,btc_transactions.input_count,btc_transactions.output_count&sorts=btc_transactions.output_value_btc+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: average_outputs_per_tx {
    group_label: "UTXO Structure"
    label: "Avg Outputs per Tx"
    description: "Average number of new UTXO outputs created per transaction."
    type: average
    sql: ${output_count} ;;
    value_format_name: decimal_2
    drill_fields: []
    link: {
      label: "Avg Outputs Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.average_outputs_per_tx&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: segwit_adoption_rate {
    group_label: "SegWit & Size"
    label: "SegWit Adoption Rate (%)"
    description: "Percentage of confirmed transactions leveraging SegWit witness discounts."
    type: number
    sql: SAFE_DIVIDE(${segwit_transactions_count}, ${transactions_count}) ;;
    value_format_name: percent_1
    drill_fields: []
    link: {
      label: "Daily SegWit Adoption Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.segwit_adoption_rate&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "SegWit Split by Value Tier"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=btc_transactions.transaction_value_tier,btc_transactions.segwit_adoption_rate&sorts=btc_transactions.transaction_value_tier+asc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: segwit_transactions_count {
    group_label: "SegWit & Size"
    label: "SegWit Transactions"
    description: "Count of transactions utilizing SegWit witness data."
    type: count
    filters: [is_segwit: "Yes"]
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "SegWit Tx Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.segwit_transactions_count&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: total_fees_btc_amount {
    group_label: "Fees & Economics"
    label: "Total Miner Fees (BTC)"
    description: "Total Bitcoin transaction fees paid to miners across selected transactions."
    type: sum
    sql: ${fee_btc} ;;
    value_format: "#,##0.00 \"BTC\""
    drill_fields: []
    link: {
      label: "Daily Miner Fees Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.total_fees_btc_amount&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Fees by Priority Tier"
      url: "@{VIZ_DONUT_CHART}{{ link }}&fields=btc_transactions.fee_priority_tier,btc_transactions.total_fees_btc_amount&sorts=btc_transactions.total_fees_btc_amount+desc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Highest-Fee Transactions"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=btc_transactions.block_timestamp_time,btc_transactions.hash,btc_transactions.fee_btc,btc_transactions.fee_sat_per_vbyte,btc_transactions.output_value_btc&sorts=btc_transactions.fee_btc+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: total_fees_satoshis_amount {
    hidden: yes
    type: sum
    sql: ${fee} ;;
    value_format_name: decimal_0
  }

  measure: total_output_btc_amount {
    group_label: "Value & Volume"
    label: "Total On-Chain Volume (BTC)"
    description: "Total gross BTC transferred across all transaction outputs."
    type: sum
    sql: ${output_value_btc} ;;
    value_format: "[>=1000000]#,##0.00,,\"M BTC\";[>=1000]#,##0.0,\"K BTC\";#,##0.00 \"BTC\""
    drill_fields: []
    link: {
      label: "Daily BTC Volume Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.total_output_btc_amount&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Volume Share by Value Tier"
      url: "@{VIZ_DONUT_CHART}{{ link }}&fields=btc_transactions.transaction_value_tier,btc_transactions.total_output_btc_amount&sorts=btc_transactions.total_output_btc_amount+desc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Inspect Largest Whale Transfers"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=btc_transactions.block_timestamp_time,btc_transactions.hash,btc_transactions.output_value_btc,btc_transactions.fee_btc,btc_transactions.input_count,btc_transactions.output_count&sorts=btc_transactions.output_value_btc+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: total_virtual_size_amount {
    hidden: yes
    type: sum
    sql: ${virtual_size} ;;
    value_format_name: decimal_0
  }

  measure: transactions_count {
    group_label: "Volume & Counts"
    label: "Transactions Count"
    description: "Total number of confirmed Bitcoin transactions."
    type: count
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "Daily Transactions Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.transactions_count&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Breakdown by Value Tier"
      url: "@{VIZ_DONUT_CHART}{{ link }}&fields=btc_transactions.transaction_value_tier,btc_transactions.transactions_count&sorts=btc_transactions.transactions_count+desc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Recent Transactions Detail"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=btc_transactions.block_timestamp_time,btc_transactions.hash,btc_transactions.output_value_btc,btc_transactions.fee_sat_per_vbyte,btc_transactions.transaction_value_tier&sorts=btc_transactions.block_timestamp_time+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: weighted_avg_fee_rate_sat_vb {
    group_label: "Fees & Economics"
    label: "Weighted Avg Fee Rate (sat/vB)"
    description: "Total satoshi fees divided by total virtual bytes — true aggregate network fee pressure."
    type: number
    sql: SAFE_DIVIDE(${total_fees_satoshis_amount}, ${total_virtual_size_amount}) ;;
    value_format: "#,##0.0 \"sat/vB\""
    drill_fields: []
    link: {
      label: "Daily Fee Rate Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.weighted_avg_fee_rate_sat_vb&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Fee Rate by Priority Tier"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=btc_transactions.fee_priority_tier,btc_transactions.weighted_avg_fee_rate_sat_vb&sorts=btc_transactions.fee_priority_tier+asc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: whale_transactions_count {
    group_label: "Volume & Counts"
    label: "Whale Transactions (>=100 BTC)"
    description: "Count of large Bitcoin transactions moving 100 BTC or more."
    type: count
    filters: [is_whale_transaction: "Yes"]
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Daily Whale Activity Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.whale_transactions_count&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "View Whale Transactions Table"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=btc_transactions.block_timestamp_time,btc_transactions.hash,btc_transactions.output_value_btc,btc_transactions.fee_btc,btc_transactions.input_count,btc_transactions.output_count&sorts=btc_transactions.output_value_btc+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  # PoP Scorecard Measures
  measure: pop_transactions_count_selected {
    view_label: "_PoP"
    label: "Transactions (Selected Period)"
    description: "Total confirmed Bitcoin transactions in the selected PoP period."
    type: count
    filters: [pop_period_group: "Selected Period"]
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "Daily Transactions Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.transactions_count&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_transactions_count_previous {
    view_label: "_PoP"
    hidden: yes
    type: count
    filters: [pop_period_group: "Previous Period"]
  }

  measure: pop_transactions_count_change {
    view_label: "_PoP"
    label: "Transactions PoP % Change"
    description: "Percentage change in confirmed Bitcoin transactions vs. previous period."
    type: number
    sql: SAFE_DIVIDE(${pop_transactions_count_selected} - ${pop_transactions_count_previous}, ${pop_transactions_count_previous}) ;;
    value_format_name: percent_1
  }

  measure: pop_total_output_btc_selected {
    view_label: "_PoP"
    label: "On-Chain BTC Volume (Selected Period)"
    description: "Total gross BTC transferred in the selected PoP period."
    type: sum
    filters: [pop_period_group: "Selected Period"]
    sql: ${output_value_btc} ;;
    value_format: "[>=1000000]#,##0.00,,\"M BTC\";[>=1000]#,##0.0,\"K BTC\";#,##0.00 \"BTC\""
    drill_fields: []
    link: {
      label: "Daily BTC Volume Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.total_output_btc_amount&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_total_output_btc_previous {
    view_label: "_PoP"
    hidden: yes
    type: sum
    filters: [pop_period_group: "Previous Period"]
    sql: ${output_value_btc} ;;
  }

  measure: pop_total_output_btc_change {
    view_label: "_PoP"
    label: "On-Chain BTC Volume PoP % Change"
    description: "Percentage change in gross BTC transferred vs. previous period."
    type: number
    sql: SAFE_DIVIDE(${pop_total_output_btc_selected} - ${pop_total_output_btc_previous}, ${pop_total_output_btc_previous}) ;;
    value_format_name: percent_1
  }

  measure: pop_total_fees_btc_selected {
    view_label: "_PoP"
    label: "Miner Fees BTC (Selected Period)"
    description: "Total BTC paid in transaction fees during the selected PoP period."
    type: sum
    filters: [pop_period_group: "Selected Period"]
    sql: ${fee_btc} ;;
    value_format: "#,##0.00 \"BTC\""
    drill_fields: []
    link: {
      label: "Daily Fees Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.total_fees_btc_amount&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_total_fees_btc_previous {
    view_label: "_PoP"
    hidden: yes
    type: sum
    filters: [pop_period_group: "Previous Period"]
    sql: ${fee_btc} ;;
  }

  measure: pop_total_fees_btc_change {
    view_label: "_PoP"
    label: "Miner Fees BTC PoP % Change"
    description: "Percentage change in total BTC transaction fees vs. previous period."
    type: number
    sql: SAFE_DIVIDE(${pop_total_fees_btc_selected} - ${pop_total_fees_btc_previous}, ${pop_total_fees_btc_previous}) ;;
    value_format_name: percent_1
  }

  measure: pop_fees_sats_selected {
    view_label: "_PoP"
    hidden: yes
    type: sum
    filters: [pop_period_group: "Selected Period"]
    sql: ${fee} ;;
  }

  measure: pop_vsize_selected {
    view_label: "_PoP"
    hidden: yes
    type: sum
    filters: [pop_period_group: "Selected Period"]
    sql: ${virtual_size} ;;
  }

  measure: pop_fees_sats_previous {
    view_label: "_PoP"
    hidden: yes
    type: sum
    filters: [pop_period_group: "Previous Period"]
    sql: ${fee} ;;
  }

  measure: pop_vsize_previous {
    view_label: "_PoP"
    hidden: yes
    type: sum
    filters: [pop_period_group: "Previous Period"]
    sql: ${virtual_size} ;;
  }

  measure: pop_weighted_fee_rate_selected {
    view_label: "_PoP"
    label: "Weighted Fee Rate (Selected Period)"
    description: "Aggregate network fee rate in sat/vB during the selected PoP period."
    type: number
    sql: SAFE_DIVIDE(${pop_fees_sats_selected}, ${pop_vsize_selected}) ;;
    value_format: "#,##0.0 \"sat/vB\""
    drill_fields: []
    link: {
      label: "Daily Fee Rate Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.weighted_avg_fee_rate_sat_vb&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_weighted_fee_rate_previous {
    view_label: "_PoP"
    hidden: yes
    type: number
    sql: SAFE_DIVIDE(${pop_fees_sats_previous}, ${pop_vsize_previous}) ;;
  }

  measure: pop_weighted_fee_rate_change {
    view_label: "_PoP"
    label: "Weighted Fee Rate PoP % Change"
    description: "Percentage change in aggregate sat/vB fee rate vs. previous period."
    type: number
    sql: SAFE_DIVIDE(${pop_weighted_fee_rate_selected} - ${pop_weighted_fee_rate_previous}, ${pop_weighted_fee_rate_previous}) ;;
    value_format_name: percent_1
  }

  measure: pop_segwit_tx_selected {
    view_label: "_PoP"
    hidden: yes
    type: count
    filters: [pop_period_group: "Selected Period", is_segwit: "Yes"]
  }

  measure: pop_segwit_tx_previous {
    view_label: "_PoP"
    hidden: yes
    type: count
    filters: [pop_period_group: "Previous Period", is_segwit: "Yes"]
  }

  measure: pop_segwit_adoption_selected {
    view_label: "_PoP"
    label: "SegWit Adoption % (Selected Period)"
    description: "Percentage of SegWit transactions in the selected PoP period."
    type: number
    sql: SAFE_DIVIDE(${pop_segwit_tx_selected}, ${pop_transactions_count_selected}) ;;
    value_format_name: percent_1
    drill_fields: []
    link: {
      label: "Daily SegWit Adoption Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions.segwit_adoption_rate&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_segwit_adoption_previous {
    view_label: "_PoP"
    hidden: yes
    type: number
    sql: SAFE_DIVIDE(${pop_segwit_tx_previous}, ${pop_transactions_count_previous}) ;;
  }

  measure: pop_segwit_adoption_change {
    view_label: "_PoP"
    label: "SegWit Adoption PoP % Change"
    description: "Percentage change in SegWit adoption rate vs. previous period."
    type: number
    sql: SAFE_DIVIDE(${pop_segwit_adoption_selected} - ${pop_segwit_adoption_previous}, ${pop_segwit_adoption_previous}) ;;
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
    default_value: "7 days"
  }

  parameter: pop_compare_to {
    view_label: "_PoP"
    label: "Compare To"
    description: "Select the offset interval for the previous period comparison."
    type: string
    allowed_value: { value: "Previous Period" }
    allowed_value: { value: "Yesterday" }
    allowed_value: { value: "Week" }
    allowed_value: { value: "Month" }
    default_value: "Previous Period"
  }

  # ============================================================================
  # 5. SETS
  # ============================================================================

  set: transaction_detail {
    fields: [
      block_timestamp_time,
      block_number,
      hash,
      tx_type_label,
      transaction_value_tier,
      output_value_btc,
      fee_btc,
      fee_sat_per_vbyte,
      input_count,
      output_count
    ]
  }
}
