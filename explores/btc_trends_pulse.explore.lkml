include: "/views/refined/btc_weekly_network_summary_rfn.view.lkml"
include: "/views/refined/gtrends_btc_weekly_signals_rfn.view.lkml"

explore: btc_trends_pulse {
  from: btc_weekly_network_summary
  view_name: btc_weekly_network_summary
  label: "Bitcoin On-Chain × Google Trends Pulse"
  description: "Cross-dataset weekly intelligence joining Bitcoin on-chain network throughput and block congestion (crypto_bitcoin) with global Google Trends Bitcoin search momentum (google_trends)."
  persist_with: gtrends_daily_datagroup

  join: gtrends_btc_weekly_signals {
    view_label: "Google Trends Bitcoin Signals"
    type: left_outer
    relationship: one_to_many
    sql_on: ${btc_weekly_network_summary.week_raw} = ${gtrends_btc_weekly_signals.week_raw} ;;
  }
}
