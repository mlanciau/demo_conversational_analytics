test: gtrends_us_rising_latest_partition_loads {
  explore_source: gtrends_us_rising {
    column: distinct_dmas_count { field: gtrends_top_rising_terms.distinct_dmas_count }
    column: max_percent_gain { field: gtrends_top_rising_terms.max_percent_gain }
    filters: {
      field: gtrends_top_rising_terms.week_date
      value: "4 weeks"
    }
  }

  # Verifies latest US rising Google Trends partition returns valid DMA coverage and breakout gains.
  assert: us_rising_terms_present {
    expression: ${gtrends_top_rising_terms.distinct_dmas_count} > 0 AND ${gtrends_top_rising_terms.max_percent_gain} > 0 ;;
  }
}
