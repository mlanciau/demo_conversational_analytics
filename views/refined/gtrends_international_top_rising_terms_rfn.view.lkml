include: "/views/raw/gtrends_international_top_rising_terms.view.lkml"

view: +gtrends_international_top_rising_terms {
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
    description: "Country where this rising Google Search term was recorded."
    map_layer_name: countries
  }

  dimension: is_bitcoin_term {
    group_label: "Topic Classification"
    label: "Is Bitcoin / Crypto Term"
    description: "True when the international rising term matches Bitcoin, BTC, or Crypto."
    type: yesno
    sql: REGEXP_CONTAINS(LOWER(${term}), r'\b(bitcoin|btc|crypto)\b') ;;
  }

  dimension: percent_gain {
    group_label: "Search Metrics (Raw)"
    label: "Rising % Gain"
    value_format: "+#,##0\"%\""
  }

  dimension: rank {
    group_label: "Search Terms"
    label: "Rising Rank (1-25)"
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
    label: "Rising Search Term"
  }

  # ============================================================================
  # 2. MEASURES
  # ============================================================================

  measure: average_percent_gain {
    label: "Avg Rising % Gain"
    description: "Average percentage gain for rising international terms."
    type: average
    sql: ${percent_gain} ;;
    value_format: "+#,##0\"%\""
    drill_fields: []
    link: {
      label: "Rising % Gain by Country"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=gtrends_international_top_rising_terms.country_name,gtrends_international_top_rising_terms.average_percent_gain&sorts=gtrends_international_top_rising_terms.average_percent_gain+desc&limit=15&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: average_search_score {
    label: "Avg Search Score"
    description: "Average Google Trends score (0-100) across rising international terms."
    type: average
    sql: ${score} ;;
    value_format_name: decimal_1
  }

  measure: distinct_countries_count {
    label: "Distinct Countries"
    description: "Count of distinct countries with rising search observations."
    type: count_distinct
    sql: ${country_name} ;;
    value_format_name: decimal_0
  }

  measure: max_percent_gain {
    label: "Peak Rising % Gain"
    description: "Maximum search growth percentage observed."
    type: max
    sql: ${percent_gain} ;;
    value_format: "+#,##0\"%\""
  }

  measure: entries_count {
    label: "Rising Entries Count"
    description: "Total count of international rising term entries."
    type: count
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
  }
}
