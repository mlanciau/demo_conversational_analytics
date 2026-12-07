connection: "@{CONNECTION_NAME}"

# ==============================================================================
# CACHING POLICIES (DATAGROUPS)
# ==============================================================================

datagroup: btc_onchain_datagroup {
  sql_trigger: SELECT MAX(number) FROM `@{BITCOIN_DATASET}.blocks` WHERE timestamp_month >= DATE_TRUNC(DATE_SUB(CURRENT_DATE(), INTERVAL 2 MONTH), MONTH) ;;
  max_cache_age: "1 hour"
  label: "Bitcoin On-Chain Freshness"
  description: "Invalidates cache when new Bitcoin blocks are ingested into BigQuery public dataset."
}

datagroup: gtrends_daily_datagroup {
  sql_trigger: SELECT MAX(refresh_date) FROM `@{GOOGLE_TRENDS_DATASET}.top_terms` WHERE refresh_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 14 DAY) ;;
  max_cache_age: "12 hours"
  label: "Google Trends Daily Refresh"
  description: "Invalidates cache when a new daily refresh_date partition arrives in Google Trends."
}

persist_with: btc_onchain_datagroup

# ==============================================================================
# MODULAR INCLUDES (EXPLORES, TESTS, DASHBOARDS)
# ==============================================================================

include: "/explores/*.explore.lkml"
include: "/tests/*.test.lkml"
include: "/dashboards/*.dashboard.lookml"
