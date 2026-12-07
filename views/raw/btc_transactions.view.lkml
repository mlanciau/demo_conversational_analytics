view: btc_transactions {
  sql_table_name: `@{BITCOIN_DATASET}.transactions` ;;

  dimension: transaction_pk {
    primary_key: yes
    hidden: yes
    type: string
    sql: CONCAT(CAST(${TABLE}.block_number AS STRING), '|', ${TABLE}.`hash`) ;;
  }

  dimension: block_hash {
    type: string
    sql: ${TABLE}.block_hash ;;
  }

  dimension: block_number {
    type: number
    sql: ${TABLE}.block_number ;;
  }

  dimension_group: block_timestamp {
    type: time
    timeframes: [raw, time, hour, date, day_of_week, week, month, quarter, year]
    sql: ${TABLE}.block_timestamp ;;
  }

  dimension_group: block_timestamp_month {
    type: time
    timeframes: [raw, date, month, quarter, year]
    convert_tz: no
    datatype: date
    sql: ${TABLE}.block_timestamp_month ;;
  }

  dimension: fee {
    type: number
    sql: ${TABLE}.fee ;;
  }

  dimension: hash {
    type: string
    sql: ${TABLE}.`hash` ;;
  }

  dimension: input_count {
    type: number
    sql: ${TABLE}.input_count ;;
  }

  dimension: input_value {
    type: number
    sql: ${TABLE}.input_value ;;
  }

  dimension: inputs {
    hidden: yes
    sql: ${TABLE}.inputs ;;
  }

  dimension: is_coinbase {
    type: yesno
    sql: ${TABLE}.is_coinbase ;;
  }

  dimension: lock_time {
    type: number
    sql: ${TABLE}.lock_time ;;
  }

  dimension: output_count {
    type: number
    sql: ${TABLE}.output_count ;;
  }

  dimension: output_value {
    type: number
    sql: ${TABLE}.output_value ;;
  }

  dimension: outputs {
    hidden: yes
    sql: ${TABLE}.outputs ;;
  }

  dimension: size {
    type: number
    sql: ${TABLE}.size ;;
  }

  dimension: version {
    type: number
    sql: ${TABLE}.version ;;
  }

  dimension: virtual_size {
    type: number
    sql: ${TABLE}.virtual_size ;;
  }
}
