view: gtrends_btc_weekly_signals {
  derived_table: {
    sql:
      WITH top_btc AS (
        SELECT
          'Top Term' AS source_type,
          refresh_date,
          week,
          country_code,
          country_name,
          region_code,
          region_name,
          term,
          rank,
          score,
          CAST(NULL AS INT64) AS percent_gain
        FROM `@{GOOGLE_TRENDS_DATASET}.international_top_terms`
        WHERE refresh_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY)
          AND REGEXP_CONTAINS(LOWER(term), r'\b(bitcoin|btc|crypto)\b')
        QUALIFY ROW_NUMBER() OVER (
          PARTITION BY week, country_code, region_code, term
          ORDER BY refresh_date DESC, rank ASC
        ) = 1
      ),
      rising_btc AS (
        SELECT
          'Rising Term' AS source_type,
          refresh_date,
          week,
          country_code,
          country_name,
          region_code,
          region_name,
          term,
          rank,
          score,
          percent_gain
        FROM `@{GOOGLE_TRENDS_DATASET}.international_top_rising_terms`
        WHERE refresh_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY)
          AND REGEXP_CONTAINS(LOWER(term), r'\b(bitcoin|btc|crypto)\b')
        QUALIFY ROW_NUMBER() OVER (
          PARTITION BY week, country_code, region_code, term
          ORDER BY refresh_date DESC, percent_gain DESC, rank ASC
        ) = 1
      )
      SELECT * FROM top_btc
      UNION ALL
      SELECT * FROM rising_btc
    ;;
  }

  dimension: signal_pk {
    primary_key: yes
    hidden: yes
    type: string
    sql: CONCAT(${TABLE}.source_type, '|', CAST(${TABLE}.week AS STRING), '|', IFNULL(${TABLE}.country_code, ''), '|', IFNULL(${TABLE}.region_code, ''), '|', IFNULL(${TABLE}.term, '')) ;;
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
    timeframes: [raw, date]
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

  dimension: source_type {
    type: string
    sql: ${TABLE}.source_type ;;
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
