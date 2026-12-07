view: gtrends_international_top_rising_terms {
  sql_table_name: `@{GOOGLE_TRENDS_DATASET}.international_top_rising_terms` ;;

  dimension: intl_top_rising_term_pk {
    primary_key: yes
    hidden: yes
    type: string
    sql: CONCAT(CAST(${TABLE}.refresh_date AS STRING), '|', CAST(${TABLE}.week AS STRING), '|', IFNULL(${TABLE}.country_code, ''), '|', IFNULL(${TABLE}.region_code, ''), '|', CAST(${TABLE}.rank AS STRING), '|', IFNULL(${TABLE}.term, '')) ;;
  }

  dimension: country_code {
    type: string
    sql: ${TABLE}.country_code ;;
  }

  dimension: country_name {
    type: string
    sql: ${TABLE}.country_name ;;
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

  dimension: region_code {
    type: string
    sql: ${TABLE}.region_code ;;
  }

  dimension: region_name {
    type: string
    sql: ${TABLE}.region_name ;;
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
