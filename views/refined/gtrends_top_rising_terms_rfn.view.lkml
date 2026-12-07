include: "/views/raw/gtrends_top_rising_terms.view.lkml"

view: +gtrends_top_rising_terms {
  # ============================================================================
  # 1. DIMENSIONS
  # ============================================================================

  dimension: dma_id {
    group_label: "US Geography"
    label: "DMA ID"
    value_format_name: decimal_0
  }

  dimension: dma_name {
    group_label: "US Geography"
    label: "US Metro Area (DMA)"
    description: "US Designated Market Area where rising Google searches were recorded."
  }

  dimension: is_crypto_or_finance_term {
    group_label: "Topic Classification"
    label: "Is Crypto / Finance Term"
    description: "True when the rising query relates to Bitcoin, crypto, or financial markets."
    type: yesno
    sql: REGEXP_CONTAINS(LOWER(${term}), r'\b(bitcoin|btc|crypto|ethereum|solana|dogecoin|stock|gold|market|nasdaq|fed|inflation)\b') ;;
  }

  dimension: percent_gain {
    group_label: "Search Metrics (Raw)"
    label: "Rising % Gain"
    description: "Search volume growth percentage for this rising term."
    value_format: "+#,##0\"%\""
  }

  dimension: rank {
    group_label: "Search Terms"
    label: "Rising Rank (1-25)"
    value_format_name: decimal_0
  }

  dimension: score {
    group_label: "Search Metrics (Raw)"
    label: "Search Interest Score"
    value_format_name: decimal_0
  }

  dimension: term {
    group_label: "Search Terms"
    label: "Rising Search Term"
    description: "Fastest-rising Google search query in the US DMA."
  }

  # ============================================================================
  # 2. MEASURES
  # ============================================================================

  measure: average_percent_gain {
    label: "Avg Rising % Gain"
    description: "Average percentage breakout gain across selected US rising terms."
    type: average
    sql: ${percent_gain} ;;
    value_format: "+#,##0\"%\""
    drill_fields: []
    link: {
      label: "Top Rising Terms by % Gain"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=gtrends_top_rising_terms.term,gtrends_top_rising_terms.average_percent_gain&sorts=gtrends_top_rising_terms.average_percent_gain+desc&limit=15&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: average_search_score {
    label: "Avg Search Score"
    description: "Average Google Trends score (0-100) for US rising terms."
    type: average
    sql: ${score} ;;
    value_format_name: decimal_1
  }

  measure: distinct_dmas_count {
    label: "Trending US DMAs"
    description: "Count of distinct US DMAs where the rising term appeared."
    type: count_distinct
    sql: ${dma_id} ;;
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Top US Rising Terms by DMA Reach"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=gtrends_top_rising_terms.term,gtrends_top_rising_terms.distinct_dmas_count,gtrends_top_rising_terms.max_percent_gain,gtrends_top_rising_terms.average_search_score&sorts=gtrends_top_rising_terms.distinct_dmas_count+desc&limit=25&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: max_percent_gain {
    label: "Max Rising % Gain"
    description: "Peak breakout growth percentage among selected US rising terms."
    type: max
    sql: ${percent_gain} ;;
    value_format: "+#,##0\"%\""
  }

  measure: entries_count {
    label: "Rising Observations"
    description: "Total count of DMA-week rising term entries."
    type: count
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
  }
}
