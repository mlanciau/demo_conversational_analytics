include: "/views/raw/btc_transactions_inputs.view.lkml"

view: +btc_transactions__inputs {
  # ============================================================================
  # 1. KEYS & DIMENSIONS
  # ============================================================================

  dimension: script_category {
    label: "Input Script Category"
    description: "Human-readable Bitcoin script standard for this spent input (Taproot, SegWit v0, P2SH, Legacy)."
    type: string
    sql:
      CASE
        WHEN ${type} = 'witness_v1_taproot' THEN 'Taproot (P2TR / SegWit v1)'
        WHEN ${type} = 'witness_v0_keyhash' THEN 'Native SegWit (P2WPKH)'
        WHEN ${type} = 'witness_v0_scripthash' THEN 'SegWit Script (P2WSH)'
        WHEN ${type} = 'scripthash' THEN 'Script Hash (P2SH)'
        WHEN ${type} = 'pubkeyhash' THEN 'Legacy (P2PKH)'
        WHEN ${type} IS NULL THEN 'Coinbase / Unknown'
        ELSE CONCAT('Other (', ${type}, ')')
      END ;;
  }

  dimension: type {
    label: "Raw Input Script Type"
    description: "Raw BigQuery script classification for this transaction input."
  }

  dimension: value_btc {
    label: "Input UTXO Value (BTC)"
    description: "Value of this individual input UTXO converted to BTC."
    type: number
    sql: ${value} / 100000000.0 ;;
    value_format: "#,##0.0000 \"BTC\""
  }

  # ============================================================================
  # 2. MEASURES
  # ============================================================================

  measure: average_input_btc {
    label: "Avg Input UTXO Value (BTC)"
    description: "Average BTC value per spent UTXO input."
    type: average
    sql: ${value_btc} ;;
    value_format: "#,##0.0000 \"BTC\""
    drill_fields: []
    link: {
      label: "Avg Input Value by Script Category"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=btc_transactions__inputs.script_category,btc_transactions__inputs.average_input_btc&sorts=btc_transactions__inputs.average_input_btc+desc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: inputs_count {
    label: "UTXO Inputs Count"
    description: "Total count of individual unnested transaction inputs."
    type: count
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "Inputs by Script Category"
      url: "@{VIZ_DONUT_CHART}{{ link }}&fields=btc_transactions__inputs.script_category,btc_transactions__inputs.inputs_count&sorts=btc_transactions__inputs.inputs_count+desc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: total_input_btc_amount {
    label: "Total Input UTXO Volume (BTC)"
    description: "Total BTC spent across unnested transaction inputs."
    type: sum
    sql: ${value_btc} ;;
    value_format: "[>=1000000]#,##0.00,,\"M BTC\";[>=1000]#,##0.0,\"K BTC\";#,##0.00 \"BTC\""
    drill_fields: []
    link: {
      label: "Input Volume by Script Category"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=btc_transactions__inputs.script_category,btc_transactions__inputs.total_input_btc_amount&sorts=btc_transactions__inputs.total_input_btc_amount+desc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }
}

view: +btc_transactions__inputs__addresses {
  dimension: address {
    label: "Sender Address"
    description: "Bitcoin address associated with the spent UTXO input."
    link: {
      label: "Inspect Address on Mempool.space"
      url: "https://mempool.space/address/{{ value }}"
      icon_url: "https://mempool.space/favicon.ico"
    }
  }

  measure: distinct_sender_addresses_count {
    label: "Unique Sender Addresses"
    description: "Distinct count of active Bitcoin sender addresses from unnested input arrays."
    type: count_distinct
    sql: ${address} ;;
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "Daily Active Sender Addresses"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions__inputs__addresses.distinct_sender_addresses_count&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }
}
