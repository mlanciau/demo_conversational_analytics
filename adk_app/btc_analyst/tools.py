"""Deterministic Python FunctionTools for ADK App v3 (strictly LookML-governed).

None of these tools query BigQuery directly. They only:
1. Run deterministic math/statistics on already-fetched Looker query series.
2. Inspect documented LookML semantic-layer boundaries & generate LAMS-compliant
   LookML promotion blueprints when users hit Tier-4 unplanned questions.

Note: ADK FunctionTool rules require explicit type hints and NO default values
on parameters.
"""

from __future__ import annotations

import math
from typing import Any


SEMANTIC_LAYER_CATALOG: dict[str, Any] = {
    "model": "demo_conversational_analytics_model",
    "governed_explores": {
        "btc_trends_pulse": {
            "grain": "Sunday-anchored weekly network summary x country/term Google Trends",
            "source_tables": [
                "crypto_bitcoin.blocks (aggregated weekly)",
                "google_trends.international_top_terms + international_top_rising_terms",
            ],
            "key_metrics": [
                "transactions_total",
                "blocks_mined_total",
                "avg_block_utilization_pct",
                "average_search_interest_score",
                "trending_countries_count",
                "max_percent_gain",
            ],
            "known_gaps": [
                "Does NOT include weekly Bitcoin miner fees (BTC or sat/vB) — fee columns live in crypto_bitcoin.transactions (btc_transactions Explore).",
                "Does NOT expose built-in Pearson CORR() or LAG() statistical window measures.",
            ],
        },
        "btc_transactions": {
            "grain": "Individual Bitcoin transaction + optional BigQuery UNNEST (inputs, outputs, addresses)",
            "source_tables": ["crypto_bitcoin.transactions"],
            "key_metrics": [
                "transactions_count",
                "total_output_btc_amount",
                "total_fees_btc_amount",
                "weighted_avg_fee_rate_sat_vb",
                "segwit_adoption_rate",
                "outputs_count",
                "total_output_utxo_btc_amount",
            ],
            "known_gaps": [
                "No BTC/USD or fiat exchange-rate table is joined into the model (BTC and satoshis only).",
                "Inputs and outputs are separate repeated arrays; joining both simultaneously to compute per-address net accumulation (outputs minus inputs) would cause Cartesian UNNEST fanout and is NOT modeled.",
            ],
        },
        "btc_blocks": {
            "grain": "Individual Bitcoin block (2009-01-03 through latest BigQuery refresh)",
            "source_tables": ["crypto_bitcoin.blocks"],
            "key_metrics": [
                "blocks_count",
                "average_transactions_per_block",
                "average_witness_share_pct",
                "average_block_utilization_pct",
            ],
            "known_gaps": ["Block headers do not contain transaction-level fees or USD prices."],
        },
        "gtrends_international_rising": {
            "grain": "Country x region x rising term x week (latest daily refresh)",
            "key_metrics": ["max_percent_gain", "average_percent_gain", "entries_count"],
        },
        "gtrends_us_rising": {
            "grain": "US Nielsen DMA x rising term x week (latest daily refresh)",
            "key_metrics": ["max_percent_gain", "distinct_dmas_count", "entries_count"],
        },
    },
    "global_hard_boundaries": [
        "No BTC/USD or fiat currency price feed exists anywhere in the LookML model.",
        "Raw ad-hoc BigQuery SQL execution is intentionally disabled to preserve Looker semantic-layer governance.",
    ],
}


def _pearson(xs: list[float], ys: list[float]) -> float | None:
  n = len(xs)
  if n < 3 or n != len(ys):
    return None
  mean_x = sum(xs) / n
  mean_y = sum(ys) / n
  num = sum((x - mean_x) * (y - mean_y) for x, y in zip(xs, ys))
  den_x = math.sqrt(sum((x - mean_x) ** 2 for x in xs))
  den_y = math.sqrt(sum((y - mean_y) ** 2 for y in ys))
  if den_x == 0 or den_y == 0:
    return None
  return num / (den_x * den_y)


def compute_pearson_and_lag_correlation(
    periods: list[str],
    series_a_values: list[float],
    series_b_values: list[float],
    series_a_name: str,
    series_b_name: str,
) -> dict[str, Any]:
  """Computes Pearson correlation, 1-period lagged correlation, and largest z-score divergence on two aligned Looker series.

  Args:
    periods: Ordered list of period labels (e.g. Sunday week dates ascending).
    series_a_values: Numeric values for the first governed Looker metric.
    series_b_values: Numeric values for the second governed Looker metric.
    series_a_name: Human-readable label for series A.
    series_b_name: Human-readable label for series B.

  Returns:
    Dictionary containing pearson_r, lag_1_pearson_r (series A leading series B
    by 1 period), sample_size, and the period with the largest standardized
    divergence.
  """
  if not (len(periods) == len(series_a_values) == len(series_b_values)):
    return {
        "status": "error",
        "message": "periods, series_a_values, and series_b_values must have equal length.",
    }
  if len(periods) < 4:
    return {
        "status": "error",
        "message": "At least 4 aligned periods are required for contemporaneous and lag-1 correlation.",
    }

  a_vals = [float(v) for v in series_a_values]
  b_vals = [float(v) for v in series_b_values]
  r_same = _pearson(a_vals, b_vals)
  r_lag1 = _pearson(a_vals[:-1], b_vals[1:])

  mean_a = sum(a_vals) / len(a_vals)
  mean_b = sum(b_vals) / len(b_vals)
  std_a = math.sqrt(sum((x - mean_a) ** 2 for x in a_vals) / len(a_vals)) or 1.0
  std_b = math.sqrt(sum((y - mean_b) ** 2 for y in b_vals) / len(b_vals)) or 1.0

  divergences: list[dict[str, Any]] = []
  for p, a, b in zip(periods, a_vals, b_vals):
    za = (a - mean_a) / std_a
    zb = (b - mean_b) / std_b
    divergences.append(
        {
            "period": p,
            series_a_name: a,
            series_b_name: b,
            "z_score_diff": round(abs(za - zb), 3),
        }
    )
  top_div = max(divergences, key=lambda item: item["z_score_diff"])

  return {
      "status": "success",
      "sample_size": len(periods),
      "series_a": series_a_name,
      "series_b": series_b_name,
      "pearson_r": round(r_same, 4) if r_same is not None else None,
      "lag_1_pearson_r": round(r_lag1, 4) if r_lag1 is not None else None,
      "largest_divergence": top_div,
  }


def inspect_semantic_layer_boundaries(topic: str) -> dict[str, Any]:
  """Returns the authoritative LookML Explore catalog, supported metrics, and documented semantic-layer gaps.

  Args:
    topic: Brief description of the user's analytical question or requested metric.

  Returns:
    Dictionary describing all 5 governed LookML Explores, known gaps, and hard
    data boundaries.
  """
  return {
      "status": "success",
      "topic": topic,
      "catalog": SEMANTIC_LAYER_CATALOG,
  }


def draft_lookml_promotion_blueprint(gap_category: str) -> dict[str, Any]:
  """Generates a concrete LAMS-compliant LookML promotion blueprint to close an unplanned semantic-layer gap.

  Args:
    gap_category: One of 'weekly_fees_correlation', 'address_net_flow_and_usd',
      or 'general_metric_gap'.

  Returns:
    Dictionary with gap summary, recommended LookML files to add, and a starter
    LookML view/explore snippet.
  """
  key = gap_category.strip().lower()
  if "fee" in key or "corr" in key:
    return {
        "status": "success",
        "gap_category": "weekly_fees_correlation",
        "summary": (
            "Weekly Bitcoin miner fees (BTC) are currently modeled only at "
            "transaction grain in `btc_transactions`, not in weekly `btc_trends_pulse`."
        ),
        "recommended_files": [
            "views/raw/btc_weekly_fee_summary.view.lkml (incremental/persisted PDT)",
            "views/refined/btc_weekly_fee_summary_rfn.view.lkml",
            "explores/btc_trends_pulse.explore.lkml (add 1:1 join on week_date)",
        ],
        "starter_lookml": (
            "view: btc_weekly_fee_summary {\n"
            "  derived_table: {\n"
            "    datagroup_trigger: btc_onchain_datagroup\n"
            "    sql:\n"
            "      SELECT DATE_TRUNC(DATE(block_timestamp), WEEK(SUNDAY)) AS week_date,\n"
            "             SUM(fee) / 1e8 AS total_fees_btc,\n"
            "             SAFE_DIVIDE(SUM(fee), SUM(virtual_size)) AS weighted_fee_sat_vb\n"
            "      FROM `@{BITCOIN_DATASET}.transactions`\n"
            "      WHERE block_timestamp_month >= DATE_TRUNC(DATE_SUB(CURRENT_DATE(), INTERVAL 2 YEAR), MONTH)\n"
            "      GROUP BY 1 ;;\n"
            "  }\n"
            "  dimension: week_pk { primary_key: yes hidden: yes sql: CAST(${TABLE}.week_date AS STRING) ;; }\n"
            "}"
        ),
    }

  if "usd" in key or "address" in key or "net" in key or "price" in key:
    return {
        "status": "success",
        "gap_category": "address_net_flow_and_usd",
        "summary": (
            "Two semantic-layer gaps block this question: (1) no BTC/USD fiat "
            "price feed exists in the LookML model; (2) per-address net accumulation "
            "(received minus spent) requires a dedicated address-grain UNION ALL ledger "
            "view to avoid Cartesian UNNEST fanout across inputs and outputs."
        ),
        "recommended_files": [
            "views/raw/btc_daily_usd_price.view.lkml (external market price feed in BigQuery)",
            "views/raw/btc_address_daily_flows.view.lkml (PDT UNION ALL outputs +value / inputs -value)",
            "explores/btc_address_flows.explore.lkml",
        ],
        "starter_lookml": (
            "view: btc_address_daily_flows {\n"
            "  derived_table: {\n"
            "    datagroup_trigger: btc_onchain_datagroup\n"
            "    sql:\n"
            "      SELECT DATE(block_timestamp) AS flow_date, addr AS address, SUM(o.value)/1e8 AS net_btc\n"
            "      FROM `@{BITCOIN_DATASET}.transactions`, UNNEST(outputs) AS o, UNNEST(o.addresses) AS addr\n"
            "      WHERE block_timestamp_month >= DATE_TRUNC(DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY), MONTH)\n"
            "      GROUP BY 1, 2\n"
            "      UNION ALL\n"
            "      SELECT DATE(block_timestamp) AS flow_date, addr AS address, -SUM(i.value)/1e8 AS net_btc\n"
            "      FROM `@{BITCOIN_DATASET}.transactions`, UNNEST(inputs) AS i, UNNEST(i.addresses) AS addr\n"
            "      WHERE block_timestamp_month >= DATE_TRUNC(DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY), MONTH)\n"
            "      GROUP BY 1, 2 ;;\n"
            "  }\n"
            "}"
        ),
    }

  return {
      "status": "success",
      "gap_category": "general_metric_gap",
      "summary": "Model the missing dimension/measure in views/refined/*_rfn.view.lkml and add a LookML data test under tests/.",
      "recommended_files": [
          "views/refined/<view>_rfn.view.lkml",
          "tests/<explore>.test.lkml",
      ],
      "starter_lookml": "measure: new_governed_metric { type: number sql: SAFE_DIVIDE(..., ...) ;; }",
  }
