view: btc_transactions__outputs {
  dimension: output_pk {
    primary_key: yes
    hidden: yes
    type: string
    sql: CONCAT(${btc_transactions.transaction_pk}, '|out|', CAST(${TABLE}.index AS STRING)) ;;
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

  dimension: type {
    type: string
    sql: ${TABLE}.type ;;
  }

  dimension: value {
    type: number
    sql: ${TABLE}.value ;;
  }
}

view: btc_transactions__outputs__addresses {
  dimension: output_address_pk {
    primary_key: yes
    hidden: yes
    type: string
    sql: CONCAT(${btc_transactions__outputs.output_pk}, '|', IFNULL(${TABLE}, '')) ;;
  }

  dimension: address {
    type: string
    sql: ${TABLE} ;;
  }
}
