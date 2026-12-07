include: "/views/refined/btc_transactions_rfn.view.lkml"
include: "/views/refined/btc_transactions_inputs_rfn.view.lkml"
include: "/views/refined/btc_transactions_outputs_rfn.view.lkml"
include: "/views/refined/btc_blocks_rfn.view.lkml"

explore: btc_transactions {
  label: "Bitcoin Transactions, Fees & UTXO Flows"
  description: "Granular Bitcoin transaction analytics featuring miner fees (BTC & sat/vB), whale tiers, SegWit adoption, and BigQuery UNNEST for nested UTXO inputs, outputs, and addresses."
  persist_with: btc_onchain_datagroup

  sql_always_where:
    {% if btc_transactions.pop_date_filter._is_filtered %}
      ${btc_transactions.block_timestamp_month_raw} >= DATE_TRUNC(DATE_SUB(COALESCE(CAST({% date_start btc_transactions.pop_date_filter %} AS DATE), DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY)), INTERVAL 2 MONTH), MONTH)
      AND ${btc_transactions.block_timestamp_month_raw} <= DATE_TRUNC(COALESCE(CAST({% date_end btc_transactions.pop_date_filter %} AS DATE), CURRENT_DATE()), MONTH)
    {% elsif btc_transactions.block_timestamp_date._is_filtered %}
      ${btc_transactions.block_timestamp_month_raw} >= DATE_TRUNC(COALESCE(CAST({% date_start btc_transactions.block_timestamp_date %} AS DATE), DATE_SUB(CURRENT_DATE(), INTERVAL 2 MONTH)), MONTH)
      AND ${btc_transactions.block_timestamp_month_raw} <= DATE_TRUNC(COALESCE(CAST({% date_end btc_transactions.block_timestamp_date %} AS DATE), CURRENT_DATE()), MONTH)
    {% elsif btc_transactions.block_timestamp_month._is_filtered or btc_transactions.block_timestamp_month_date._is_filtered %}
      1 = 1
    {% else %}
      ${btc_transactions.block_timestamp_month_raw} >= DATE_TRUNC(DATE_SUB(CURRENT_DATE(), INTERVAL 1 MONTH), MONTH)
    {% endif %} ;;

  join: btc_blocks {
    view_label: "Blocks Metadata"
    type: left_outer
    relationship: many_to_one
    sql_on: ${btc_transactions.block_number} = ${btc_blocks.number}
      AND ${btc_transactions.block_timestamp_month_raw} = ${btc_blocks.timestamp_month_raw} ;;
  }

  join: btc_transactions__inputs {
    view_label: "Transaction Inputs (UNNEST)"
    sql: LEFT JOIN UNNEST(${btc_transactions.inputs}) AS btc_transactions__inputs ;;
    relationship: one_to_many
  }

  join: btc_transactions__inputs__addresses {
    view_label: "Transaction Input Addresses (UNNEST)"
    sql: LEFT JOIN UNNEST(${btc_transactions__inputs.addresses}) AS btc_transactions__inputs__addresses ;;
    relationship: one_to_many
  }

  join: btc_transactions__outputs {
    view_label: "Transaction Outputs (UNNEST)"
    sql: LEFT JOIN UNNEST(${btc_transactions.outputs}) AS btc_transactions__outputs ;;
    relationship: one_to_many
  }

  join: btc_transactions__outputs__addresses {
    view_label: "Transaction Output Addresses (UNNEST)"
    sql: LEFT JOIN UNNEST(${btc_transactions__outputs.addresses}) AS btc_transactions__outputs__addresses ;;
    relationship: one_to_many
  }
}
