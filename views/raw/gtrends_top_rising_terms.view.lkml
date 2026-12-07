view: gtrends_top_rising_terms {
  sql_table_name: `@{GOOGLE_TRENDS_DATASET}.top_rising_terms` ;;

  dimension: top_rising_term_pk {
    primary_key: yes
    hidden: yes
    type: string
    sql: CONCAT(CAST(${TABLE}.refresh_date AS STRING), '|', CAST(${TABLE}.week AS STRING), '|', CAST(${TABLE}.dma_id AS STRING), '|', CAST(${TABLE}.rank AS STRING), '|', IFNULL(${TABLE}.term, '')) ;;
  }

  dimension: dma_id {
    type: number
    sql: ${TABLE}.dma_id ;;
  }

  dimension: dma_name {
    type: string
    sql: ${TABLE}.dma_name ;;
  }

  dimension: percent_gain {
    type: number
    sql: ${TABLE}.percent_gain ;;
  }

  dimension: rank {
    type: number
    sql: ${TABLE}.rank ;;
  }

  dimension_group: refresh {
    type: time
    timeframes: [raw, date, week, month]
    convert_tz: no
    datatype: date
    sql: ${TABLE}.refresh_date ;;
  }

  dimension: score {
    type: number
    sql: ${TABLE}.score ;;
  }

  dimension: term {
    type: string
    sql: ${TABLE}.term ;;
  }

  dimension_group: week {
    type: time
    timeframes: [raw, date, week, month, quarter, year]
    convert_tz: no
    datatype: date
    sql: ${TABLE}.week ;;
  }
}
