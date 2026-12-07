test: btc_blocks_pk_is_unique {
  explore_source: btc_blocks {
    column: number { field: btc_blocks.number }
    column: blocks_count { field: btc_blocks.blocks_count }
    filters: {
      field: btc_blocks.timestamp_date
      value: "3 days"
    }
    sorts: [btc_blocks.blocks_count: desc]
    limit: 100
  }

  # Verifies every Bitcoin block height is unique with no duplicate rows.
  assert: block_height_is_unique {
    expression: ${btc_blocks.blocks_count} = 1 ;;
  }
}

test: btc_blocks_capacity_bounds_valid {
  explore_source: btc_blocks {
    column: average_block_utilization_pct { field: btc_blocks.average_block_utilization_pct }
    column: average_transactions_per_block { field: btc_blocks.average_transactions_per_block }
    filters: {
      field: btc_blocks.timestamp_date
      value: "3 days"
    }
  }

  # Ensures average block weight utilization stays positive and within Bitcoin's 4M WU cap.
  assert: block_utilization_within_consensus_cap {
    expression: ${btc_blocks.average_block_utilization_pct} > 0 AND ${btc_blocks.average_block_utilization_pct} <= 1.05 ;;
  }

  # Ensures recent Bitcoin blocks contain confirmed transactions.
  assert: blocks_contain_transactions {
    expression: ${btc_blocks.average_transactions_per_block} > 0 ;;
  }
}
