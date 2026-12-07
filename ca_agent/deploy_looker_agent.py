#!/usr/bin/env python3
"""Atomically deploy the Looker-native Conversational Analytics Standalone Agent.

Registers the 5 verified seed Golden Queries via Looker API 4.0 and creates
the Standalone CA Agent with 4-part root-level YAML instructions, rolling back
any orphaned Golden Queries if agent creation fails.

Required environment variables:
  LOOKER_BASE_URL       e.g. https://a368ab02-44d7-4635-97f8-238a0f549cb9.looker.app
  LOOKER_CLIENT_ID      Looker API3 Client ID (requires save_agents permission)
  LOOKER_CLIENT_SECRET  Looker API3 Client Secret
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

REQUIRED_YAML_KEYS = (
    "role_and_tone:",
    "explore_and_filtering_rules:",
    "semantic_and_execution_rules:",
    "presentation_and_analysis_rules:",
)
MAX_INSTRUCTIONS_CHARS = 4800


def validate_instructions_yaml(instructions: str) -> None:
  """Validate Looker CA 4-part root-level YAML constraints in memory."""
  if len(instructions) > MAX_INSTRUCTIONS_CHARS:
    raise ValueError(
        f"System instructions exceed {MAX_INSTRUCTIONS_CHARS} chars "
        f"({len(instructions)} chars)."
    )
  if "\t" in instructions:
    raise ValueError("System instructions must not contain tab characters.")
  for entity in ("&amp;", "&lt;", "&gt;", "&quot;", "&apos;"):
    if entity in instructions:
      raise ValueError(f"System instructions must not contain XML entity {entity}.")
  lines = instructions.splitlines()
  for key in REQUIRED_YAML_KEYS:
    if not any(line.startswith(key) for line in lines):
      raise ValueError(f"Missing required root-level YAML section: {key}")
  try:
    import yaml  # type: ignore

    parsed = yaml.safe_load(instructions)
    if not isinstance(parsed, dict):
      raise ValueError("System instructions must parse as a YAML mapping.")
  except ImportError:
    pass


class LookerApiClient:
  """Minimal stdlib-only Looker API 4.0 REST client."""

  def __init__(self, base_url: str, client_id: str, client_secret: str) -> None:
    self.base_url = base_url.rstrip("/")
    self._token = self._login(client_id, client_secret)

  def _login(self, client_id: str, client_secret: str) -> str:
    body = urllib.parse.urlencode(
        {"client_id": client_id, "client_secret": client_secret}
    ).encode("utf-8")
    req = urllib.request.Request(
        f"{self.base_url}/api/4.0/login",
        data=body,
        headers={"Content-Type": "application/x-www-form-urlencoded"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
      payload = json.loads(resp.read().decode("utf-8"))
      return payload["access_token"]

  def request(
      self, method: str, path: str, body: dict[str, Any] | None = None
  ) -> Any:
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = urllib.request.Request(
        f"{self.base_url}/api/4.0{path}",
        data=data,
        headers={
            "Authorization": f"token {self._token}",
            "Content-Type": "application/json",
        },
        method=method,
    )
    try:
      with urllib.request.urlopen(req, timeout=60) as resp:
        raw = resp.read().decode("utf-8")
        return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as exc:
      detail = exc.read().decode("utf-8", errors="replace")
      raise RuntimeError(f"Looker API {method} {path} failed ({exc.code}): {detail}") from exc


def deploy(
    payload_path: Path,
    instructions_path: Path,
    dry_run: bool = False,
) -> dict[str, Any]:
  spec = json.loads(payload_path.read_text(encoding="utf-8"))
  instructions = instructions_path.read_text(encoding="utf-8").strip()
  validate_instructions_yaml(instructions)

  if dry_run:
    preview = {
        "name": spec["name"],
        "description": spec["description"],
        "sources": spec["sources"],
        "code_interpreter": spec.get("code_interpreter", False),
        "instructions_chars": len(instructions),
        "seed_golden_queries_count": len(spec.get("seed_golden_queries", [])),
    }
    print(json.dumps(preview, indent=2))
    return preview

  base_url = os.environ.get("LOOKER_BASE_URL") or spec.get("looker_instance_uri", "")
  client_id = os.environ.get("LOOKER_CLIENT_ID", "")
  client_secret = os.environ.get("LOOKER_CLIENT_SECRET", "")
  if not (base_url and client_id and client_secret):
    raise SystemExit(
        "Missing Looker credentials. Set LOOKER_BASE_URL, LOOKER_CLIENT_ID, "
        "and LOOKER_CLIENT_SECRET."
    )

  client = LookerApiClient(base_url, client_id, client_secret)
  created_gq_ids: list[int] = []

  try:
    for gq in spec.get("seed_golden_queries", []):
      res = client.request(
          "POST",
          "/golden_queries",
          {"questions": gq["questions"], "answer": gq["answer"]},
      )
      created_gq_ids.append(int(res["id"]))

    agent_body = {
        "name": spec["name"],
        "description": spec["description"],
        "sources": spec["sources"],
        "context": {"instructions": instructions},
        "code_interpreter": bool(spec.get("code_interpreter", False)),
        "golden_query_ids": created_gq_ids,
    }
    agent = client.request("POST", "/agents", agent_body)
    print(
        f"Created Looker CA Agent '{agent.get('name')}' "
        f"(id={agent.get('id')}, golden_queries={len(created_gq_ids)})"
    )
    print(f"Open in Looker: {base_url.rstrip('/')}/conversations")
    return agent
  except Exception:
    for gq_id in created_gq_ids:
      try:
        client.request("DELETE", f"/golden_queries/{gq_id}")
      except Exception as cleanup_exc:  # pragma: no cover
        print(
            f"Warning: failed to roll back golden query {gq_id}: {cleanup_exc}",
            file=sys.stderr,
        )
    raise


def main() -> None:
  here = Path(__file__).resolve().parent
  parser = argparse.ArgumentParser(description=__doc__)
  parser.add_argument(
      "--payload",
      type=Path,
      default=here / "looker_agent_payload.json",
      help="Path to looker_agent_payload.json",
  )
  parser.add_argument(
      "--instructions",
      type=Path,
      default=here / "system_instructions.yaml",
      help="Path to system_instructions.yaml",
  )
  parser.add_argument(
      "--dry-run",
      action="store_true",
      help="Validate YAML and print summary without calling Looker API.",
  )
  args = parser.parse_args()
  deploy(args.payload, args.instructions, dry_run=args.dry_run)


if __name__ == "__main__":
  main()
