view: btc_weekly_network_summary {
  derived_table: {
    sql:
      SELECT
        DATE_TRUNC(DATE(timestamp), WEEK(SUNDAY)) AS week_date,
        COUNT(*) AS blocks_mined,
        SUM(transaction_count) AS total_transactions,
        SUM(size) AS total_block_size_bytes,
        SUM(stripped_size) AS total_stripped_size_bytes,
        SUM(weight) AS total_block_weight,
        MIN(number) AS min_block_number,
        MAX(number) AS max_block_number
      FROM `@{BITCOIN_DATASET}.blocks`
      WHERE timestamp_month >= DATE_TRUNC(DATE_SUB(CURRENT_DATE(), INTERVAL 6 YEAR), MONTH)
      GROUP BY 1
    ;;
  }

  dimension: week_pk {
    primary_key: yes
    hidden: yes
    type: string
    sql: CAST(${TABLE}.week_date AS STRING) ;;
  }

  dimension: blocks_mined {
    type: number
    sql: ${TABLE}.blocks_mined ;;
  }

  dimension: max_block_number {
    type: number
    sql: ${TABLE}.max_block_number ;;
  }

  dimension: min_block_number {
    type: number
    sql: ${TABLE}.min_block_number ;;
  }

  dimension: total_block_size_bytes {
    type: number
    sql: ${TABLE}.total_block_size_bytes ;;
  }

  dimension: total_block_weight {
    type: number
    sql: ${TABLE}.total_block_weight ;;
  }

  dimension: total_stripped_size_bytes {
    type: number
    sql: ${TABLE}.total_stripped_size_bytes ;;
  }

  dimension: total_transactions {
    type: number
    sql: ${TABLE}.total_transactions ;;
  }

  dimension_group: week {
    type: time
    timeframes: [raw, date, week, month, quarter, year]
    convert_tz: no
    datatype: date
    sql: ${TABLE}.week_date ;;
  }
}
