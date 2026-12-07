project_name: "demo_conversational_analytics"

# ==============================================================================
# CONNECTION & DATASET CONSTANTS
# ==============================================================================

constant: CONNECTION_NAME {
  value: "default_bigquery_connection"
  export: override_optional
}

constant: BITCOIN_DATASET {
  value: "bigquery-public-data.crypto_bitcoin"
  export: override_optional
}

constant: GOOGLE_TRENDS_DATASET {
  value: "bigquery-public-data.google_trends"
  export: override_optional
}

# ==============================================================================
# ADVANCED VISUAL DRILLING CONSTANTS
# ==============================================================================

constant: VIZ_LINE_CHART {
  value: "{% assign vis_config = '{
    \"type\": \"looker_line\",
    \"x_axis_gridlines\": false,
    \"y_axis_gridlines\": true,
    \"show_view_names\": false,
    \"show_y_axis_labels\": true,
    \"show_y_axis_ticks\": true,
    \"show_x_axis_label\": true,
    \"show_x_axis_ticks\": true,
    \"legend_position\": \"center\",
    \"interpolation\": \"monotone\",
    \"point_style\": \"none\"
  }' %}"
}

constant: VIZ_COLUMN_CHART {
  value: "{% assign vis_config = '{
    \"type\": \"looker_column\",
    \"x_axis_gridlines\": false,
    \"y_axis_gridlines\": true,
    \"show_view_names\": false,
    \"show_y_axis_labels\": true,
    \"show_y_axis_ticks\": true,
    \"show_x_axis_label\": true,
    \"show_x_axis_ticks\": true,
    \"stacking\": \"\",
    \"show_value_labels\": true
  }' %}"
}

constant: VIZ_DONUT_CHART {
  value: "{% assign vis_config = '{
    \"type\": \"looker_pie\",
    \"value_labels\": \"legend\",
    \"label_type\": \"labPer\",
    \"inner_radius\": 55,
    \"show_value_labels\": true
  }' %}"
}

constant: VIZ_STACKED_AREA {
  value: "{% assign vis_config = '{
    \"type\": \"looker_area\",
    \"stacking\": \"normal\",
    \"x_axis_gridlines\": false,
    \"y_axis_gridlines\": true,
    \"show_view_names\": false,
    \"legend_position\": \"center\",
    \"interpolation\": \"monotone\"
  }' %}"
}

constant: VIZ_GRID_TABLE {
  value: "{% assign vis_config = '{
    \"type\": \"looker_grid\",
    \"show_view_names\": false,
    \"show_row_numbers\": true,
    \"size_to_fit\": true,
    \"table_theme\": \"white\",
    \"truncate_text\": true
  }' %}"
}
