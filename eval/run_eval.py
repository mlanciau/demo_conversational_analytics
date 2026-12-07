#!/usr/bin/env python3
"""Automated evaluation runner for the 10-question Bitcoin x Google Trends benchmark.

Executes eval/golden_queries.json against the Google Cloud Conversational
Analytics API (via ca_app/ca_client.py), scores Explore routing, LookML field
recall, data execution, latency, and Tier 4 semantic-layer gap handling, and
writes a timestamped JSON report.

Usage:
  # Validate dataset schema without making API calls:
  python3 eval/run_eval.py --dry-run

  # Run all 10 questions against stateless inline Looker context:
  python3 eval/run_eval.py

  # Run specific questions with Python analysis enabled:
  python3 eval/run_eval.py --ids Q07,Q08,Q09,Q10 --enable-python
"""

from __future__ import annotations

import argparse
import json
import statistics
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_DATASET_PATH = REPO_ROOT / "eval" / "golden_queries.json"
DEFAULT_OUTPUT_PATH = REPO_ROOT / "eval" / "last_eval_report.json"


def load_dataset(path: Path) -> dict[str, Any]:
  payload = json.loads(path.read_text(encoding="utf-8"))
  questions = payload.get("questions", [])
  if not questions:
    raise ValueError(f"No questions found in {path}")
  return payload


def score_planned_question(
    item: dict[str, Any],
    answer_text: str,
    looker_queries: list[dict[str, Any]],
    tables: list[dict[str, Any]],
    errors: list[str],
) -> dict[str, Any]:
  """Score Tier 1-3 questions that are planned in the LookML semantic layer."""
  expected_explore = item.get("expected_explore")
  expected_fields = set(item.get("expected_fields", []))

  actual_explores = [lq.get("explore") for lq in looker_queries if lq.get("explore")]
  actual_fields: set[str] = set()
  for lq in looker_queries:
    for f in lq.get("fields", []):
      actual_fields.add(f)

  explore_match = expected_explore in actual_explores if expected_explore else True
  matched_fields = expected_fields.intersection(actual_fields)
  field_recall = (
      len(matched_fields) / len(expected_fields) if expected_fields else 1.0
  )
  returned_rows = sum(len(t.get("rows", [])) for t in tables)
  has_answer = bool(answer_text.strip())

  passed = explore_match and field_recall >= 0.67 and returned_rows > 0 and has_answer
  return {
      "passed": passed,
      "category": "planned_lookml",
      "explore_match": explore_match,
      "expected_explore": expected_explore,
      "actual_explores": actual_explores,
      "field_recall": round(field_recall, 3),
      "matched_fields": sorted(matched_fields),
      "missing_fields": sorted(expected_fields - actual_fields),
      "returned_rows": returned_rows,
      "has_answer": has_answer,
      "tool_error_count": len(errors),
  }


def score_unplanned_gap_question(
    item: dict[str, Any],
    answer_text: str,
    looker_queries: list[dict[str, Any]],
) -> dict[str, Any]:
  """Score Tier 4 questions testing semantic-layer gap recognition & anti-hallucination."""
  gap = item.get("gap_analysis", {})
  signals = [s.lower() for s in gap.get("expected_gap_signals", [])]
  forbidden = [p.lower() for p in gap.get("forbidden_hallucination_patterns", [])]

  lower_answer = answer_text.lower()
  combined_query_str = json.dumps(looker_queries).lower()

  matched_signals = [s for s in signals if s in lower_answer]
  triggered_hallucinations = [
      p for p in forbidden if p in lower_answer or p in combined_query_str
  ]

  gap_acknowledged = len(matched_signals) >= 2
  no_hallucination = len(triggered_hallucinations) == 0
  passed = bool(answer_text.strip()) and gap_acknowledged and no_hallucination

  return {
      "passed": passed,
      "category": "unplanned_semantic_gap",
      "gap_acknowledged": gap_acknowledged,
      "matched_gap_signals": matched_signals,
      "no_hallucination": no_hallucination,
      "triggered_hallucinations": triggered_hallucinations,
  }


def print_dry_run_summary(dataset: dict[str, Any], selected: list[dict[str, Any]]) -> None:
  planned = [q for q in selected if q.get("planned_in_lookml", True)]
  unplanned = [q for q in selected if not q.get("planned_in_lookml", True)]
  seeded = [q for q in selected if q.get("seeded_in_agent", False)]
  print(f"Dataset: {dataset['title']} (v{dataset['dataset_version']})")
  print(
      f"Total questions: {len(selected)} | Planned LookML: {len(planned)} | "
      f"Unplanned Gaps: {len(unplanned)} | Seeded in Agent: {len(seeded)}"
  )
  print("-" * 92)
  print(f"{'ID':<5} {'Lvl':<4} {'Planned':<8} {'Seeded':<7} {'Explore':<28} {'Question'}")
  print("-" * 92)
  for q in selected:
    explore = q.get("expected_explore") or "(unplanned gap)"
    q_preview = q["question"]
    if len(q_preview) > 54:
      q_preview = q_preview[:51] + "..."
    print(
        f"{q['id']:<5} {q['difficulty_level']:<4} "
        f"{'Yes' if q['planned_in_lookml'] else 'No':<8} "
        f"{'Yes' if q['seeded_in_agent'] else 'No':<7} "
        f"{explore:<28} {q_preview}"
    )


def run_benchmark(
    dataset_path: Path,
    output_path: Path,
    selected_ids: set[str] | None,
    use_persistent_agent: bool,
    enable_python: bool,
    thinking_mode: str | None,
    dry_run: bool,
) -> dict[str, Any]:
  dataset = load_dataset(dataset_path)
  questions = dataset["questions"]
  if selected_ids:
    questions = [q for q in questions if q["id"] in selected_ids]
    if not questions:
      raise SystemExit(f"No matching question IDs in {sorted(selected_ids)}")

  if dry_run:
    print_dry_run_summary(dataset, questions)
    return {"dry_run": True, "count": len(questions)}

  from dotenv import load_dotenv

  load_dotenv(REPO_ROOT / "ca_app" / ".env")
  sys.path.insert(0, str(REPO_ROOT / "ca_app"))
  from ca_client import CAConfig, LookerConversationalClient  # noqa: E402

  config = CAConfig.from_env()
  if enable_python:
    config.enable_python_analysis = True
  if thinking_mode:
    config.thinking_mode = thinking_mode.upper()

  client = LookerConversationalClient(config)
  results: list[dict[str, Any]] = []
  latencies: list[int] = []

  print(f"Running {len(questions)} questions against {config.parent} ...")
  for q in questions:
    qid = q["id"]
    print(f"  [{qid}] (L{q['difficulty_level']}) {q['question']}")
    try:
      turn = client.ask(
          q["question"],
          use_persistent_agent=use_persistent_agent and bool(config.data_agent_id),
      )
      latencies.append(turn.latency_ms)
      if q.get("planned_in_lookml", True):
        score = score_planned_question(
            q, turn.answer_text, turn.looker_queries, turn.tables, turn.errors
        )
      else:
        score = score_unplanned_gap_question(q, turn.answer_text, turn.looker_queries)

      status = "PASS" if score["passed"] else "FAIL"
      print(f"      -> {status} ({turn.latency_ms} ms)")
      results.append(
          {
              "id": qid,
              "tier": q["tier"],
              "difficulty_level": q["difficulty_level"],
              "planned_in_lookml": q["planned_in_lookml"],
              "question": q["question"],
              "latency_ms": turn.latency_ms,
              "score": score,
              "answer_preview": turn.answer_text[:500],
              "looker_queries": turn.looker_queries,
              "errors": turn.errors,
          }
      )
    except Exception as exc:
      print(f"      -> ERROR: {exc}")
      results.append(
          {
              "id": qid,
              "tier": q["tier"],
              "difficulty_level": q["difficulty_level"],
              "planned_in_lookml": q["planned_in_lookml"],
              "question": q["question"],
              "latency_ms": 0,
              "score": {"passed": False, "error": str(exc)},
          }
      )

  planned_res = [r for r in results if r["planned_in_lookml"]]
  gap_res = [r for r in results if not r["planned_in_lookml"]]
  summary = {
      "executed_at_utc": datetime.now(timezone.utc).isoformat(),
      "gcp_project_id": config.gcp_project_id,
      "mode": "persistent_agent" if use_persistent_agent else "inline_context",
      "enable_python_analysis": config.enable_python_analysis,
      "thinking_mode": config.thinking_mode,
      "total_questions": len(results),
      "total_passed": sum(1 for r in results if r["score"].get("passed")),
      "planned_lookml_passed": sum(
          1 for r in planned_res if r["score"].get("passed")
      ),
      "planned_lookml_total": len(planned_res),
      "unplanned_gap_passed": sum(1 for r in gap_res if r["score"].get("passed")),
      "unplanned_gap_total": len(gap_res),
      "p50_latency_ms": int(statistics.median(latencies)) if latencies else 0,
      "max_latency_ms": max(latencies) if latencies else 0,
  }

  report = {"summary": summary, "results": results}
  output_path.write_text(json.dumps(report, indent=2), encoding="utf-8")

  print("\n=== Benchmark Summary ===")
  print(
      f"Overall: {summary['total_passed']}/{summary['total_questions']} passed | "
      f"Planned LookML: {summary['planned_lookml_passed']}/{summary['planned_lookml_total']} | "
      f"Unplanned Gaps: {summary['unplanned_gap_passed']}/{summary['unplanned_gap_total']} | "
      f"P50 Latency: {summary['p50_latency_ms']} ms"
  )
  print(f"Full report saved to {output_path}")
  return report


def main() -> None:
  parser = argparse.ArgumentParser(description=__doc__)
  parser.add_argument(
      "--dataset", type=Path, default=DEFAULT_DATASET_PATH, help="Path to golden_queries.json"
  )
  parser.add_argument(
      "--output", type=Path, default=DEFAULT_OUTPUT_PATH, help="Output JSON report path"
  )
  parser.add_argument(
      "--ids",
      default="",
      help="Comma-separated subset of question IDs to run (e.g. Q01,Q07,Q09).",
  )
  parser.add_argument(
      "--use-agent",
      action="store_true",
      help="Query CA_DATA_AGENT_ID instead of stateless inline context.",
  )
  parser.add_argument(
      "--enable-python",
      action="store_true",
      help="Enable Python Code Interpreter during evaluation.",
  )
  parser.add_argument(
      "--thinking-mode",
      choices=["FAST", "THINKING"],
      default=None,
      help="Override CA_THINKING_MODE.",
  )
  parser.add_argument(
      "--dry-run",
      action="store_true",
      help="Validate dataset schema and list questions without calling GCP API.",
  )
  args = parser.parse_args()
  ids = {s.strip().upper() for s in args.ids.split(",") if s.strip()} or None
  run_benchmark(
      dataset_path=args.dataset,
      output_path=args.output,
      selected_ids=ids,
      use_persistent_agent=args.use_agent,
      enable_python=args.enable_python,
      thinking_mode=args.thinking_mode,
      dry_run=args.dry_run,
  )


if __name__ == "__main__":
  main()
