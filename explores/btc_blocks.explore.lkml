include: "/views/refined/btc_blocks_rfn.view.lkml"

explore: btc_blocks {
  label: "Bitcoin Blocks & Network Capacity"
  description: "Full-history Bitcoin block telemetry across all 5 halving eras: block height, transaction density, 4M WU block utilization, and SegWit witness adoption."
  persist_with: btc_onchain_datagroup
}
