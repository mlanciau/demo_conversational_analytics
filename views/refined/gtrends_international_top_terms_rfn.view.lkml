include: "/views/raw/gtrends_international_top_terms.view.lkml"

view: +gtrends_international_top_terms {
  # ============================================================================
  # 1. DIMENSIONS
  # ============================================================================

  dimension: country_code {
    group_label: "Geography"
    label: "Country ISO Code"
  }

  dimension: country_name {
    group_label: "Geography"
    label: "Country"
    description: "Country where this top Google Search term was recorded."
    map_layer_name: countries
  }

  dimension: is_bitcoin_term {
    group_label: "Topic Classification"
    label: "Is Bitcoin / Crypto Term"
    description: "True when the international search term matches Bitcoin, BTC, or Crypto."
    type: yesno
    sql: REGEXP_CONTAINS(LOWER(${term}), r'\b(bitcoin|btc|crypto)\b') ;;
  }

  dimension: rank {
    group_label: "Search Terms"
    label: "Search Rank (1-25)"
    value_format_name: decimal_0
  }

  dimension: region_name {
    group_label: "Geography"
    label: "Region / State"
  }

  dimension: score {
    group_label: "Search Metrics (Raw)"
    label: "Search Interest Score"
    value_format_name: decimal_0
  }

  dimension: term {
    group_label: "Search Terms"
    label: "Top Search Term"
  }

  # ============================================================================
  # 2. MEASURES
  # ============================================================================

  measure: average_search_score {
    label: "Avg Search Score"
    description: "Average Google Trends score (0-100) across international regions."
    type: average
    sql: ${score} ;;
    value_format_name: decimal_1
    drill_fields: []
    link: {
      label: "Search Score by Country"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=gtrends_international_top_terms.country_name,gtrends_international_top_terms.average_search_score&sorts=gtrends_international_top_terms.average_search_score+desc&limit=15&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: distinct_countries_count {
    label: "Distinct Countries"
    description: "Number of unique countries in the result set."
    type: count_distinct
    sql: ${country_name} ;;
    value_format_name: decimal_0
  }

  measure: entries_count {
    label: "Top Term Entries"
    description: "Total count of international region-week-term entries."
    type: count
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "Top International Terms Table"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=gtrends_international_top_terms.country_name,gtrends_international_top_terms.term,gtrends_international_top_terms.average_search_score&sorts=gtrends_international_top_terms.average_search_score+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }
}
