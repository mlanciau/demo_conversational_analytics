view: btc_transactions__inputs {
  dimension: input_pk {
    primary_key: yes
    hidden: yes
    type: string
    sql: CONCAT(${btc_transactions.transaction_pk}, '|in|', CAST(${TABLE}.index AS STRING)) ;;
  }

  dimension: addresses {
    hidden: yes
    sql: ${TABLE}.addresses ;;
  }

  dimension: index {
    type: number
    sql: ${TABLE}.index ;;
  }

  dimension: required_signatures {
    type: number
    sql: ${TABLE}.required_signatures ;;
  }

  dimension: script_asm {
    type: string
    sql: ${TABLE}.script_asm ;;
  }

  dimension: script_hex {
    type: string
    sql: ${TABLE}.script_hex ;;
  }

  dimension: sequence {
    type: number
    sql: ${TABLE}.sequence ;;
  }

  dimension: spent_output_index {
    type: number
    sql: ${TABLE}.spent_output_index ;;
  }

  dimension: spent_transaction_hash {
    type: string
    sql: ${TABLE}.spent_transaction_hash ;;
  }

  dimension: type {
    type: string
    sql: ${TABLE}.type ;;
  }

  dimension: value {
    type: number
    sql: ${TABLE}.value ;;
  }
}

view: btc_transactions__inputs__addresses {
  dimension: input_address_pk {
    primary_key: yes
    hidden: yes
    type: string
    sql: CONCAT(${btc_transactions__inputs.input_pk}, '|', IFNULL(${TABLE}, '')) ;;
  }

  dimension: address {
    type: string
    sql: ${TABLE} ;;
  }
}
