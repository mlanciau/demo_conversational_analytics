include: "/views/raw/btc_transactions_outputs.view.lkml"

view: +btc_transactions__outputs {
  # ============================================================================
  # 1. KEYS & DIMENSIONS
  # ============================================================================

  dimension: script_category {
    label: "Output Script Category"
    description: "Human-readable Bitcoin output script standard (Taproot, Native SegWit, P2WSH, P2SH, Legacy, OP_RETURN)."
    type: string
    sql:
      CASE
        WHEN ${type} = 'witness_v1_taproot' THEN 'Taproot (P2TR / SegWit v1)'
        WHEN ${type} = 'witness_v0_keyhash' THEN 'Native SegWit (P2WPKH)'
        WHEN ${type} = 'witness_v0_scripthash' THEN 'SegWit Script (P2WSH)'
        WHEN ${type} = 'scripthash' THEN 'Script Hash (P2SH)'
        WHEN ${type} = 'pubkeyhash' THEN 'Legacy (P2PKH)'
        WHEN ${type} = 'nulldata' THEN 'OP_RETURN (Data / Runes)'
        WHEN ${type} IS NULL THEN 'Unknown'
        ELSE CONCAT('Other (', ${type}, ')')
      END ;;
  }

  dimension: type {
    label: "Raw Output Script Type"
    description: "Raw BigQuery script classification for this transaction output."
  }

  dimension: value_btc {
    label: "Output UTXO Value (BTC)"
    description: "Value of this individual output UTXO converted to BTC."
    type: number
    sql: ${value} / 100000000.0 ;;
    value_format: "#,##0.0000 \"BTC\""
  }

  # ============================================================================
  # 2. MEASURES
  # ============================================================================

  measure: average_output_utxo_btc {
    label: "Avg Output UTXO Value (BTC)"
    description: "Average BTC value per newly created UTXO output."
    type: average
    sql: ${value_btc} ;;
    value_format: "#,##0.0000 \"BTC\""
    drill_fields: []
    link: {
      label: "Avg Output Value by Script Category"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=btc_transactions__outputs.script_category,btc_transactions__outputs.average_output_utxo_btc&sorts=btc_transactions__outputs.average_output_utxo_btc+desc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: outputs_count {
    label: "UTXO Outputs Count"
    description: "Total count of individual unnested transaction outputs."
    type: count
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "Outputs by Script Category"
      url: "@{VIZ_DONUT_CHART}{{ link }}&fields=btc_transactions__outputs.script_category,btc_transactions__outputs.outputs_count&sorts=btc_transactions__outputs.outputs_count+desc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Daily Outputs Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions__outputs.outputs_count&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: total_output_utxo_btc_amount {
    label: "Total Output UTXO Volume (BTC)"
    description: "Total BTC sent across unnested transaction outputs."
    type: sum
    sql: ${value_btc} ;;
    value_format: "[>=1000000]#,##0.00,,\"M BTC\";[>=1000]#,##0.0,\"K BTC\";#,##0.00 \"BTC\""
    drill_fields: []
    link: {
      label: "Output Volume by Script Category"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=btc_transactions__outputs.script_category,btc_transactions__outputs.total_output_utxo_btc_amount&sorts=btc_transactions__outputs.total_output_utxo_btc_amount+desc&limit=10&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }
}

view: +btc_transactions__outputs__addresses {
  dimension: address {
    label: "Recipient Address"
    description: "Bitcoin address receiving this UTXO output."
    link: {
      label: "Inspect Address on Mempool.space"
      url: "https://mempool.space/address/{{ value }}"
      icon_url: "https://mempool.space/favicon.ico"
    }
  }

  measure: distinct_recipient_addresses_count {
    label: "Unique Recipient Addresses"
    description: "Distinct count of Bitcoin recipient addresses from unnested output arrays."
    type: count_distinct
    sql: ${address} ;;
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "Daily Active Recipient Addresses"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=btc_transactions.block_timestamp_date,btc_transactions__outputs__addresses.distinct_recipient_addresses_count&sorts=btc_transactions.block_timestamp_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }
}
