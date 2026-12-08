#!/usr/bin/env python3
"""Unified 4-way evaluation runner for the 10-question Bitcoin x Google Trends benchmark.

Executes benchmark/eval/golden_queries.json across one or more Conversational Analytics
architectures grounded strictly on Looker's LookML semantic layer:
  - ca_api  (App v1): Managed Google Cloud Conversational Analytics API (geminidataanalytics)
  - mcp     (App v2): Direct Gemini + Official Looker MCP Toolbox (--prebuilt=looker)
  - adk     (App v3): Multi-Agent Google ADK + Looker MCP Toolbox + Gap Advisor
  - kc_ca   (App v4): Managed CA API + Knowledge Catalog (Dataplex) + Looker

Usage:
  # Validate dataset schema & preview 4-way matrix (0 API calls):
  python3 benchmark/eval/run_eval.py --backends ca_api,mcp,adk,kc_ca --dry-run

  # Run App v4 (CA + Knowledge Catalog + Looker) only:
  python3 benchmark/eval/run_eval.py --backends kc_ca

  # Run full 4-way side-by-side comparison on all 10 questions:
  python3 benchmark/eval/run_eval.py --backends ca_api,mcp,adk,kc_ca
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
VALID_BACKENDS = ("ca_api", "mcp", "adk", "kc_ca")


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
    for f in lq.get("fields", []) or []:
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


def print_dry_run_summary(
    dataset: dict[str, Any],
    selected: list[dict[str, Any]],
    backends: list[str],
) -> None:
  planned = [q for q in selected if q.get("planned_in_lookml", True)]
  unplanned = [q for q in selected if not q.get("planned_in_lookml", True)]
  seeded = [q for q in selected if q.get("seeded_in_agent", False)]
  print(f"Dataset: {dataset['title']} (v{dataset['dataset_version']})")
  print(f"Target Backends: {', '.join(backends)}")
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


def _create_backend_adapter(
    backend: str,
    use_persistent_agent: bool,
    enable_python: bool,
    thinking_mode: str | None,
):
  from dotenv import load_dotenv

  if backend == "ca_api":
    load_dotenv(REPO_ROOT / "ca_app" / ".env", override=False)
    sys.path.insert(0, str(REPO_ROOT / "ca_app"))
    from ca_client import CAConfig, LookerConversationalClient  # noqa: E402

    cfg = CAConfig.from_env()
    if enable_python:
      cfg.enable_python_analysis = True
    if thinking_mode:
      cfg.thinking_mode = thinking_mode.upper()
    client = LookerConversationalClient(cfg)

    def _ask(question: str) -> dict[str, Any]:
      turn = client.ask(
          question,
          use_persistent_agent=use_persistent_agent and bool(cfg.data_agent_id),
      )
      return {
          "answer_text": turn.answer_text,
          "looker_queries": turn.looker_queries,
          "tables": turn.tables,
          "errors": turn.errors,
          "latency_ms": turn.latency_ms,
          "meta": {"mode": "persistent_agent" if use_persistent_agent else "inline"},
      }

    return _ask

  if backend == "mcp":
    load_dotenv(REPO_ROOT / "mcp_app" / ".env", override=False)
    sys.path.insert(0, str(REPO_ROOT / "mcp_app"))
    from mcp_client import LookerMCPChatClient, MCPAppConfig  # noqa: E402

    cfg = MCPAppConfig.from_env()
    client = LookerMCPChatClient(cfg)

    def _ask(question: str) -> dict[str, Any]:
      turn = client.ask(question)
      return {
          "answer_text": turn.answer_text,
          "looker_queries": turn.looker_queries,
          "tables": turn.tables,
          "errors": turn.errors,
          "latency_ms": turn.latency_ms,
          "meta": {
              "tool_calls_count": len(turn.tool_calls),
              "looker_urls": turn.looker_urls,
          },
      }

    return _ask

  if backend == "adk":
    load_dotenv(REPO_ROOT / "adk_app" / ".env", override=False)
    sys.path.insert(0, str(REPO_ROOT / "adk_app"))
    from adk_client import ADKLookerClient  # noqa: E402

    client = ADKLookerClient()

    def _ask(question: str) -> dict[str, Any]:
      turn = client.ask(question)
      return {
          "answer_text": turn.answer_text,
          "looker_queries": turn.looker_queries,
          "tables": turn.tables,
          "errors": turn.errors,
          "latency_ms": turn.latency_ms,
          "meta": {
              "agents_involved": turn.agents_involved,
              "tool_calls_count": len(turn.tool_calls),
              "looker_urls": turn.looker_urls,
          },
      }

    return _ask

  if backend == "kc_ca":
    load_dotenv(REPO_ROOT / "kc_ca_app" / ".env", override=False)
    sys.path.insert(0, str(REPO_ROOT / "kc_ca_app"))
    from kc_client import KCCAConfig, KnowledgeCatalogLookerCAClient  # noqa: E402

    cfg = KCCAConfig.from_env()
    if enable_python:
      cfg.ca.enable_python_analysis = True
    if thinking_mode:
      cfg.ca.thinking_mode = thinking_mode.upper()
    client = KnowledgeCatalogLookerCAClient(cfg)

    def _ask(question: str) -> dict[str, Any]:
      turn = client.ask(question)
      return {
          "answer_text": turn.answer_text,
          "looker_queries": turn.looker_queries,
          "tables": turn.tables,
          "errors": turn.errors,
          "latency_ms": turn.latency_ms,
          "meta": {
              "kc_source": turn.kc_bundle.kc_source,
              "kc_latency_ms": turn.kc_latency_ms,
              "ca_latency_ms": turn.ca_latency_ms,
              "kc_entries_count": len(turn.kc_bundle.matched_entries),
              "kc_glossary_terms_count": len(turn.kc_bundle.glossary_terms),
              "kc_context_chars": len(turn.kc_bundle.lookup_context_yaml),
              "kc_warnings": turn.kc_bundle.warnings,
          },
      }

    return _ask

  raise ValueError(f"Unsupported backend '{backend}'. Choose from {VALID_BACKENDS}.")


def run_single_backend(
    backend: str,
    questions: list[dict[str, Any]],
    use_persistent_agent: bool,
    enable_python: bool,
    thinking_mode: str | None,
) -> dict[str, Any]:
  ask_fn = _create_backend_adapter(
      backend, use_persistent_agent, enable_python, thinking_mode
  )
  results: list[dict[str, Any]] = []
  latencies: list[int] = []

  print(f"\n=== Running backend: {backend} ({len(questions)} questions) ===")
  for q in questions:
    qid = q["id"]
    print(f"  [{backend}:{qid}] (L{q['difficulty_level']}) {q['question']}")
    try:
      out = ask_fn(q["question"])
      latencies.append(out["latency_ms"])
      if q.get("planned_in_lookml", True):
        score = score_planned_question(
            q, out["answer_text"], out["looker_queries"], out["tables"], out["errors"]
        )
      else:
        score = score_unplanned_gap_question(
            q, out["answer_text"], out["looker_queries"]
        )
      status = "PASS" if score["passed"] else "FAIL"
      print(f"      -> {status} ({out['latency_ms']} ms)")
      results.append(
          {
              "id": qid,
              "tier": q["tier"],
              "difficulty_level": q["difficulty_level"],
              "planned_in_lookml": q["planned_in_lookml"],
              "question": q["question"],
              "latency_ms": out["latency_ms"],
              "score": score,
              "answer_preview": out["answer_text"][:500],
              "looker_queries": out["looker_queries"],
              "errors": out["errors"],
              "meta": out.get("meta", {}),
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
      "backend": backend,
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
  return {"summary": summary, "results": results}


def print_comparison_table(backend_reports: dict[str, dict[str, Any]]) -> None:
  print("\n=== Side-by-Side Architecture Scorecard ===")
  print(
      f"{'Backend':<10} {'Overall':<12} {'Tier 1-3 (LookML)':<19} "
      f"{'Tier 4 (Gaps)':<15} {'P50 Latency'}"
  )
  print("-" * 72)
  for name, rep in backend_reports.items():
    s = rep["summary"]
    overall = f"{s['total_passed']}/{s['total_questions']}"
    planned = f"{s['planned_lookml_passed']}/{s['planned_lookml_total']}"
    gaps = f"{s['unplanned_gap_passed']}/{s['unplanned_gap_total']}"
    print(f"{name:<10} {overall:<12} {planned:<19} {gaps:<15} {s['p50_latency_ms']} ms")


def run_benchmark(
    dataset_path: Path,
    output_path: Path,
    backends: list[str],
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
    print_dry_run_summary(dataset, questions, backends)
    return {"dry_run": True, "backends": backends, "count": len(questions)}

  backend_reports: dict[str, dict[str, Any]] = {}
  for backend in backends:
    backend_reports[backend] = run_single_backend(
        backend=backend,
        questions=questions,
        use_persistent_agent=use_persistent_agent,
        enable_python=enable_python,
        thinking_mode=thinking_mode,
    )

  print_comparison_table(backend_reports)

  report = {
      "executed_at_utc": datetime.now(timezone.utc).isoformat(),
      "dataset_version": dataset["dataset_version"],
      "backends": backends,
      "reports": backend_reports,
  }
  output_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
  print(f"\nFull report saved to {output_path}")
  return report


def main() -> None:
  parser = argparse.ArgumentParser(description=__doc__)
  parser.add_argument(
      "--dataset",
      type=Path,
      default=DEFAULT_DATASET_PATH,
      help="Path to golden_queries.json",
  )
  parser.add_argument(
      "--output",
      type=Path,
      default=DEFAULT_OUTPUT_PATH,
      help="Output JSON report path",
  )
  parser.add_argument(
      "--backends",
      default="ca_api",
      help="Comma-separated backends to evaluate: ca_api, mcp, adk, kc_ca (default: ca_api).",
  )
  parser.add_argument(
      "--ids",
      default="",
      help="Comma-separated subset of question IDs to run (e.g. Q01,Q07,Q09).",
  )
  parser.add_argument(
      "--use-agent",
      action="store_true",
      help="For ca_api: query CA_DATA_AGENT_ID instead of stateless inline context.",
  )
  parser.add_argument(
      "--enable-python",
      action="store_true",
      help="For ca_api: enable Python Code Interpreter during evaluation.",
  )
  parser.add_argument(
      "--thinking-mode",
      choices=["FAST", "THINKING"],
      default=None,
      help="For ca_api: override CA_THINKING_MODE.",
  )
  parser.add_argument(
      "--dry-run",
      action="store_true",
      help="Validate dataset schema and list questions without calling APIs.",
  )
  args = parser.parse_args()
  backends = [b.strip().lower() for b in args.backends.split(",") if b.strip()]
  invalid = [b for b in backends if b not in VALID_BACKENDS]
  if invalid:
    raise SystemExit(f"Invalid backend(s): {invalid}. Valid options: {VALID_BACKENDS}")
  ids = {s.strip().upper() for s in args.ids.split(",") if s.strip()} or None
  run_benchmark(
      dataset_path=args.dataset,
      output_path=args.output,
      backends=backends,
      selected_ids=ids,
      use_persistent_agent=args.use_agent,
      enable_python=args.enable_python,
      thinking_mode=args.thinking_mode,
      dry_run=args.dry_run,
  )


if __name__ == "__main__":
  main()
