include: "/views/raw/gtrends_top_terms.view.lkml"

view: +gtrends_top_terms {
  # ============================================================================
  # 1. DIMENSIONS
  # ============================================================================

  dimension: dma_id {
    group_label: "US Geography"
    label: "DMA ID"
    description: "Nielsen Designated Market Area numeric identifier."
    value_format_name: decimal_0
  }

  dimension: dma_name {
    group_label: "US Geography"
    label: "US Metro Area (DMA)"
    description: "US Designated Market Area where Google Search top terms were recorded."
  }

  dimension: is_crypto_or_finance_term {
    group_label: "Topic Classification"
    label: "Is Crypto / Finance Term"
    description: "True when the search query relates to Bitcoin, crypto, stocks, or major financial assets."
    type: yesno
    sql: REGEXP_CONTAINS(LOWER(${term}), r'\b(bitcoin|btc|crypto|ethereum|solana|dogecoin|stock|gold|market|nasdaq|sp500|s&p|fed|inflation)\b') ;;
  }

  dimension: rank {
    group_label: "Search Terms"
    label: "Search Rank (1-25)"
    description: "Weekly popularity rank (1 = top search term in the DMA)."
    value_format_name: decimal_0
  }

  dimension: score {
    group_label: "Search Metrics (Raw)"
    label: "Search Interest Score"
    description: "Normalized Google Trends search score (0-100)."
    value_format_name: decimal_0
  }

  dimension: term {
    group_label: "Search Terms"
    label: "Search Term"
    description: "Top Google search query in the US DMA."
  }

  # ============================================================================
  # 2. MEASURES
  # ============================================================================

  measure: average_search_score {
    label: "Avg Search Score"
    description: "Average Google Trends score across selected US DMAs and terms."
    type: average
    sql: ${score} ;;
    value_format_name: decimal_1
    drill_fields: []
    link: {
      label: "Top Terms by Search Score"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=gtrends_top_terms.term,gtrends_top_terms.average_search_score&sorts=gtrends_top_terms.average_search_score+desc&limit=15&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: distinct_dmas_count {
    label: "Distinct US DMAs"
    description: "Count of unique US Designated Market Areas."
    type: count_distinct
    sql: ${dma_id} ;;
    value_format_name: decimal_0
  }

  measure: distinct_terms_count {
    label: "Distinct Top Terms"
    description: "Count of unique search terms."
    type: count_distinct
    sql: ${term} ;;
    value_format_name: decimal_0
  }

  measure: entries_count {
    label: "Trend Entries Count"
    description: "Total count of DMA-week-term observations."
    type: count
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "Top Terms Detail Grid"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=gtrends_top_terms.term,gtrends_top_terms.distinct_dmas_count,gtrends_top_terms.average_search_score&sorts=gtrends_top_terms.distinct_dmas_count+desc&limit=25&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }
}
