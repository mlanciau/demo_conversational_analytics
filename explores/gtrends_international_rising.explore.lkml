include: "/views/refined/gtrends_international_top_rising_terms_rfn.view.lkml"

explore: gtrends_international_rising {
  from: gtrends_international_top_rising_terms
  view_name: gtrends_international_top_rising_terms
  label: "Google Trends - International Rising Terms"
  description: "Explore fastest-rising global Google Search terms by country and region, automatically scoped to the latest daily refresh partition unless filtered."
  persist_with: gtrends_daily_datagroup

  sql_always_where:
    {% if gtrends_international_top_rising_terms.refresh_date._is_filtered %}
      1 = 1
    {% else %}
      ${gtrends_international_top_rising_terms.refresh_raw} = (
        SELECT MAX(refresh_date)
        FROM `@{GOOGLE_TRENDS_DATASET}.international_top_rising_terms`
        WHERE refresh_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 14 DAY)
      )
    {% endif %} ;;
}
