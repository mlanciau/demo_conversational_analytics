# The name of this view in Looker is "Address Balance"
view: address_balance {
  # The sql_table_name parameter indicates the underlying database table
  # to be used for all fields in this view.
  sql_table_name: `onchain.address_balance` ;;

  # No primary key is defined for this view. In order to join this view in an Explore,
  # define primary_key: yes on a dimension that has no repeated values.

    # Here's what a typical dimension looks like in LookML.
    # A dimension is a groupable field that can be used to filter query results.
    # This dimension will be called "Address" in Explore.

  dimension: address {
    type: string
    sql: ${TABLE}.address ;;
  }

  dimension: balance {
    type: number
    sql: ${TABLE}.balance ;;
  }
  # Dates and timestamps can be represented in Looker using a dimension group of type: time.
  # Looker converts dates and timestamps to the specified timeframes within the dimension group.

  dimension_group: day {
    type: time
    timeframes: [raw, date, week, month, quarter, year]
    convert_tz: no
    datatype: date
    sql: ${TABLE}.day ;;
  }

  dimension: delta {
    type: number
    sql: ${TABLE}.delta ;;
  }

  dimension: n_received {
    type: number
    sql: ${TABLE}.n_received ;;
  }

  dimension: n_sent {
    type: number
    sql: ${TABLE}.n_sent ;;
  }

  dimension: received {
    type: number
    sql: ${TABLE}.received ;;
  }

  dimension: sent {
    type: number
    sql: ${TABLE}.sent ;;
  }
  measure: count {
    type: count
  }
}
