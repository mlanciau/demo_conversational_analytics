test: btc_trends_pulse_week_pk_is_unique {
  explore_source: btc_trends_pulse {
    column: week_date { field: btc_weekly_network_summary.week_date }
    column: weeks_count { field: btc_weekly_network_summary.weeks_count }
    column: average_search_interest_score { field: gtrends_btc_weekly_signals.average_search_interest_score }
    filters: {
      field: btc_weekly_network_summary.week_date
      value: "12 weeks"
    }
    sorts: [btc_weekly_network_summary.weeks_count: desc]
    limit: 50
  }

  # Verifies symmetric aggregation prevents fanout when joining 1:many weekly Google Trends signals to weekly Bitcoin blocks.
  assert: symmetric_aggregation_prevents_week_fanout {
    expression: ${btc_weekly_network_summary.weeks_count} = 1 ;;
  }
}

test: btc_trends_pulse_cross_dataset_coverage {
  explore_source: btc_trends_pulse {
    column: transactions_total { field: btc_weekly_network_summary.transactions_total }
    column: average_search_interest_score { field: gtrends_btc_weekly_signals.average_search_interest_score }
    column: trending_countries_count { field: gtrends_btc_weekly_signals.trending_countries_count }
    filters: {
      field: btc_weekly_network_summary.week_date
      value: "12 weeks"
    }
  }

  # Verifies both crypto_bitcoin and google_trends join cleanly over the last 12 weeks with >=5 active countries.
  assert: both_public_datasets_return_data {
    expression: ${btc_weekly_network_summary.transactions_total} > 0 AND ${gtrends_btc_weekly_signals.average_search_interest_score} > 0 AND ${gtrends_btc_weekly_signals.trending_countries_count} >= 5 ;;
  }
}
