include: "/views/raw/gtrends_btc_weekly_signals.view.lkml"

view: +gtrends_btc_weekly_signals {
  # ============================================================================
  # 1. KEYS & DIMENSIONS
  # ============================================================================

  dimension: country_code {
    group_label: "Geography"
    label: "Country ISO Code"
    description: "Two-letter ISO 3166-1 country code from Google Trends."
  }

  dimension: country_name {
    group_label: "Geography"
    label: "Country"
    description: "Country where Bitcoin/BTC appeared in Google Trends top or rising search terms."
    map_layer_name: countries
  }

  dimension: normalized_search_intent {
    group_label: "Search Terms"
    label: "Search Intent Category"
    description: "Groups multilingual Bitcoin search queries into Price/FX Check, Market Volatility/News, Broader Crypto, or General Bitcoin Interest."
    type: string
    sql:
      CASE
        WHEN REGEXP_CONTAINS(LOWER(${term}), r'(crash|drop|news|nieuws)') THEN 'Market Volatility & News'
        WHEN REGEXP_CONTAINS(LOWER(${term}), r'(price|usd|usdt|giá|kurs|kurz|koers|valore|precio|cours|harga|to )') THEN 'Price & FX Conversion'
        WHEN REGEXP_CONTAINS(LOWER(${term}), r'crypto') THEN 'Broader Crypto'
        ELSE 'General Bitcoin Interest'
      END ;;
  }

  dimension: percent_gain {
    group_label: "Search Metrics (Raw)"
    label: "Rising % Gain"
    description: "Percentage search volume growth reported by Google Trends for rising terms."
    value_format: "+#,##0\"%\""
  }

  dimension: pop_period_group {
    view_label: "_PoP Trends"
    label: "Trends Comparison Period"
    description: "Categorizes Google Trends weekly observations into Selected Period, Previous Period, or Not in time period."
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

  dimension: rank {
    group_label: "Search Terms"
    label: "Search Rank (1-25)"
    description: "Google Trends rank (1 = highest) among top 25 or rising 25 terms in that country."
    value_format_name: decimal_0
  }

  dimension: region_code {
    group_label: "Geography"
    label: "Region Code"
    description: "Sub-national region ISO code."
  }

  dimension: region_name {
    group_label: "Geography"
    label: "Region / State"
    description: "Sub-national region or state where search interest was measured."
  }

  dimension: score {
    group_label: "Search Metrics (Raw)"
    label: "Search Interest Score (0-100)"
    description: "Google Trends normalized search interest score (0 to 100, where 100 is peak popularity)."
    value_format_name: decimal_0
  }

  dimension: source_type {
    group_label: "Search Terms"
    label: "Trends Feed"
    description: "Indicates whether the signal comes from International Top Terms or International Top Rising Terms."
  }

  dimension: term {
    group_label: "Search Terms"
    label: "Search Term"
    description: "Exact Bitcoin or crypto search query trending in Google Search."
  }

  # Hidden PoP Helper Dimensions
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
  # 2. MEASURES
  # ============================================================================

  measure: average_percent_gain {
    group_label: "Search Momentum"
    label: "Avg Rising % Gain"
    description: "Average percentage gain across rising Bitcoin search terms."
    type: average
    sql: ${percent_gain} ;;
    value_format: "+#,##0\"%\""
    drill_fields: []
    link: {
      label: "Rising % Gain by Country"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=gtrends_btc_weekly_signals.country_name,gtrends_btc_weekly_signals.average_percent_gain&sorts=gtrends_btc_weekly_signals.average_percent_gain+desc&limit=15&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Rising Terms Detail Table"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=gtrends_btc_weekly_signals.country_name,gtrends_btc_weekly_signals.term,gtrends_btc_weekly_signals.average_percent_gain,gtrends_btc_weekly_signals.average_search_interest_score&sorts=gtrends_btc_weekly_signals.average_percent_gain+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: average_search_interest_score {
    group_label: "Search Momentum"
    label: "Avg Bitcoin Search Score (0-100)"
    description: "Average Google Trends normalized search interest score (0-100) for Bitcoin queries."
    type: average
    sql: ${score} ;;
    value_format_name: decimal_1
    drill_fields: []
    link: {
      label: "Weekly Search Score Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=gtrends_btc_weekly_signals.week_date,gtrends_btc_weekly_signals.average_search_interest_score&sorts=gtrends_btc_weekly_signals.week_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Search Score by Country"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=gtrends_btc_weekly_signals.country_name,gtrends_btc_weekly_signals.average_search_interest_score&sorts=gtrends_btc_weekly_signals.average_search_interest_score+desc&limit=15&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
    link: {
      label: "Regional Search Score Breakdown"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=gtrends_btc_weekly_signals.country_name,gtrends_btc_weekly_signals.region_name,gtrends_btc_weekly_signals.term,gtrends_btc_weekly_signals.average_search_interest_score&sorts=gtrends_btc_weekly_signals.average_search_interest_score+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: best_search_rank {
    group_label: "Search Momentum"
    label: "Best Search Rank"
    description: "Highest (lowest numerical) rank achieved by a Bitcoin term in Google Trends."
    type: min
    sql: ${rank} ;;
    value_format: "\"#\"#,##0"
  }

  measure: distinct_terms_count {
    group_label: "Coverage & Reach"
    label: "Distinct Bitcoin Search Terms"
    description: "Number of unique Bitcoin search phrases trending globally."
    type: count_distinct
    sql: ${term} ;;
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Search Terms Table"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=gtrends_btc_weekly_signals.term,gtrends_btc_weekly_signals.source_type,gtrends_btc_weekly_signals.trending_countries_count,gtrends_btc_weekly_signals.average_search_interest_score&sorts=gtrends_btc_weekly_signals.average_search_interest_score+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: max_percent_gain {
    group_label: "Search Momentum"
    label: "Peak Rising % Gain"
    description: "Highest search breakout percentage gain observed across rising Bitcoin queries."
    type: max
    sql: ${percent_gain} ;;
    value_format: "+#,##0\"%\""
    drill_fields: []
    link: {
      label: "Breakout Countries by % Gain"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=gtrends_btc_weekly_signals.country_name,gtrends_btc_weekly_signals.max_percent_gain&sorts=gtrends_btc_weekly_signals.max_percent_gain+desc&limit=15&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: max_search_interest_score {
    group_label: "Search Momentum"
    label: "Peak Search Score"
    description: "Maximum weekly Google Trends score observed (up to 100)."
    type: max
    sql: ${score} ;;
    value_format_name: decimal_0
  }

  measure: signal_observations_count {
    group_label: "Coverage & Reach"
    label: "Regional Trend Observations"
    description: "Count of week-region-term Google Trends records matching Bitcoin."
    type: count
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "Observations by Country"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=gtrends_btc_weekly_signals.country_name,gtrends_btc_weekly_signals.signal_observations_count&sorts=gtrends_btc_weekly_signals.signal_observations_count+desc&limit=15&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: trending_countries_count {
    group_label: "Coverage & Reach"
    label: "Trending Countries"
    description: "Distinct number of countries where Bitcoin appears in Google Trends top or rising lists."
    type: count_distinct
    sql: ${country_name} ;;
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Countries Ranking"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=gtrends_btc_weekly_signals.country_name,gtrends_btc_weekly_signals.average_search_interest_score&sorts=gtrends_btc_weekly_signals.average_search_interest_score+desc&limit=20&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: trending_regions_count {
    group_label: "Coverage & Reach"
    label: "Trending Regions / States"
    description: "Distinct sub-national regions/states with active Bitcoin Google Trends scores."
    type: count_distinct
    sql: ${region_code} ;;
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Top Regions by Search Score"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=gtrends_btc_weekly_signals.country_name,gtrends_btc_weekly_signals.region_name,gtrends_btc_weekly_signals.average_search_interest_score,gtrends_btc_weekly_signals.max_percent_gain&sorts=gtrends_btc_weekly_signals.average_search_interest_score+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  # PoP Scorecard Measures
  measure: pop_avg_search_score_selected {
    view_label: "_PoP Trends"
    label: "Global BTC Search Score (Selected Period)"
    description: "Average Google Trends Bitcoin search interest score during the selected PoP window."
    type: average
    filters: [pop_period_group: "Selected Period"]
    sql: ${score} ;;
    value_format_name: decimal_1
    drill_fields: []
    link: {
      label: "Weekly Search Score Trend"
      url: "@{VIZ_LINE_CHART}{{ link }}&fields=gtrends_btc_weekly_signals.week_date,gtrends_btc_weekly_signals.average_search_interest_score&sorts=gtrends_btc_weekly_signals.week_date+asc&limit=500&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_avg_search_score_previous {
    view_label: "_PoP Trends"
    hidden: yes
    type: average
    filters: [pop_period_group: "Previous Period"]
    sql: ${score} ;;
  }

  measure: pop_avg_search_score_change {
    view_label: "_PoP Trends"
    label: "Global BTC Search Score PoP % Change"
    description: "Period-over-period % change in global Bitcoin Google Trends search score."
    type: number
    sql: SAFE_DIVIDE(${pop_avg_search_score_selected} - ${pop_avg_search_score_previous}, ${pop_avg_search_score_previous}) ;;
    value_format_name: percent_1
  }

  measure: pop_high_interest_regions_selected {
    view_label: "_PoP Trends"
    label: "High-Interest Region-Weeks (Score >=50)"
    description: "Count of region-week observations where Bitcoin search score reached 50 or higher in the selected period."
    type: count
    filters: [pop_period_group: "Selected Period", score: ">=50"]
    value_format: "[>=1000000]#,##0.00,,\"M\";[>=1000]#,##0.0,\"K\";#,##0"
    drill_fields: []
    link: {
      label: "High-Interest Regions by Country"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=gtrends_btc_weekly_signals.country_name,gtrends_btc_weekly_signals.signal_observations_count&sorts=gtrends_btc_weekly_signals.signal_observations_count+desc&limit=15&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_high_interest_regions_previous {
    view_label: "_PoP Trends"
    hidden: yes
    type: count
    filters: [pop_period_group: "Previous Period", score: ">=50"]
  }

  measure: pop_high_interest_regions_change {
    view_label: "_PoP Trends"
    label: "High-Interest Region-Weeks PoP % Change"
    description: "Period-over-period % change in high-interest (score >=50) Bitcoin search region-weeks."
    type: number
    sql: SAFE_DIVIDE(${pop_high_interest_regions_selected} - ${pop_high_interest_regions_previous}, ${pop_high_interest_regions_previous}) ;;
    value_format_name: percent_1
  }

  measure: pop_peak_score_regions_selected {
    view_label: "_PoP Trends"
    label: "Peak Surge Region-Weeks (Score >=75)"
    description: "Count of region-week observations where Bitcoin search interest surged to 75+ during the selected period."
    type: count
    filters: [pop_period_group: "Selected Period", score: ">=75"]
    value_format_name: decimal_0
    drill_fields: []
    link: {
      label: "Surge Regions Detail"
      url: "@{VIZ_GRID_TABLE}{{ link }}&fields=gtrends_btc_weekly_signals.country_name,gtrends_btc_weekly_signals.region_name,gtrends_btc_weekly_signals.term,gtrends_btc_weekly_signals.average_search_interest_score&sorts=gtrends_btc_weekly_signals.average_search_interest_score+desc&limit=50&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_peak_score_regions_previous {
    view_label: "_PoP Trends"
    hidden: yes
    type: count
    filters: [pop_period_group: "Previous Period", score: ">=75"]
  }

  measure: pop_peak_score_regions_change {
    view_label: "_PoP Trends"
    label: "Peak Surge Region-Weeks PoP % Change"
    description: "Period-over-period % change in peak-surge (score >=75) Bitcoin search region-weeks."
    type: number
    sql: SAFE_DIVIDE(${pop_peak_score_regions_selected} - ${pop_peak_score_regions_previous}, ${pop_peak_score_regions_previous}) ;;
    value_format_name: percent_1
  }

  measure: pop_rising_score_selected {
    view_label: "_PoP Trends"
    label: "Rising Terms Avg Score (Selected Period)"
    description: "Average Google Trends score specifically for rising Bitcoin breakout terms during the selected period."
    type: average
    filters: [pop_period_group: "Selected Period", source_type: "Rising Term"]
    sql: ${score} ;;
    value_format_name: decimal_1
    drill_fields: []
    link: {
      label: "Rising Terms by Country"
      url: "@{VIZ_COLUMN_CHART}{{ link }}&fields=gtrends_btc_weekly_signals.country_name,gtrends_btc_weekly_signals.average_search_interest_score&sorts=gtrends_btc_weekly_signals.average_search_interest_score+desc&limit=15&vis_config={{ vis_config | encode_uri }}&toggle=dat,pik,vis"
    }
  }

  measure: pop_rising_score_previous {
    view_label: "_PoP Trends"
    hidden: yes
    type: average
    filters: [pop_period_group: "Previous Period", source_type: "Rising Term"]
    sql: ${score} ;;
  }

  measure: pop_rising_score_change {
    view_label: "_PoP Trends"
    label: "Rising Terms Avg Score PoP % Change"
    description: "Period-over-period % change in rising Bitcoin breakout term search scores."
    type: number
    sql: SAFE_DIVIDE(${pop_rising_score_selected} - ${pop_rising_score_previous}, ${pop_rising_score_previous}) ;;
    value_format_name: percent_1
  }

  # ============================================================================
  # 3. FILTERS & PARAMETERS
  # ============================================================================

  filter: pop_date_filter {
    view_label: "_PoP Trends"
    label: "Trends Comparison Date Filter"
    description: "Select the weekly range to compare Bitcoin search momentum against the previous period."
    type: date
    default_value: "12 weeks"
  }

  parameter: pop_compare_to {
    view_label: "_PoP Trends"
    label: "Trends Compare To"
    description: "Offset interval for previous period comparison."
    type: string
    allowed_value: { value: "Previous Period" }
    allowed_value: { value: "Quarter" }
    allowed_value: { value: "Year" }
    default_value: "Previous Period"
  }

  # ============================================================================
  # 4. SETS
  # ============================================================================

  set: signal_detail {
    fields: [
      week_date,
      source_type,
      country_name,
      region_name,
      term,
      rank,
      score,
      percent_gain
    ]
  }
}
