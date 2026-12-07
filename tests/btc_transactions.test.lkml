test: btc_transactions_pk_is_unique {
  explore_source: btc_transactions {
    column: transaction_pk { field: btc_transactions.transaction_pk }
    column: transactions_count { field: btc_transactions.transactions_count }
    filters: {
      field: btc_transactions.block_timestamp_date
      value: "yesterday"
    }
    sorts: [btc_transactions.transactions_count: desc]
    limit: 100
  }

  # Verifies composite transaction primary key remains unique even with joins defined.
  assert: transaction_pk_uniqueness_verified {
    expression: ${btc_transactions.transactions_count} = 1 ;;
  }
}

test: btc_transactions_economics_valid {
  explore_source: btc_transactions {
    column: transactions_count { field: btc_transactions.transactions_count }
    column: total_output_btc_amount { field: btc_transactions.total_output_btc_amount }
    column: total_fees_btc_amount { field: btc_transactions.total_fees_btc_amount }
    column: segwit_adoption_rate { field: btc_transactions.segwit_adoption_rate }
    filters: {
      field: btc_transactions.block_timestamp_date
      value: "yesterday"
    }
  }

  # Verifies yesterday's Bitcoin transactions have positive counts, BTC volume, and non-negative fees.
  assert: positive_transaction_volume_and_fees {
    expression: ${btc_transactions.transactions_count} > 0 AND ${btc_transactions.total_output_btc_amount} > 0 AND ${btc_transactions.total_fees_btc_amount} >= 0 ;;
  }

  # Verifies SegWit adoption rate stays cleanly bounded between 0% and 100%.
  assert: segwit_rate_is_valid_ratio {
    expression: ${btc_transactions.segwit_adoption_rate} >= 0 AND ${btc_transactions.segwit_adoption_rate} <= 1 ;;
  }
}
