#!/usr/bin/env python3
"""Provision the Bitcoin x Google Trends Business Glossary in Knowledge Catalog (Dataplex).

Creates (or updates) a Dataplex Universal Catalog Glossary and its governed
GlossaryTerms in Google Cloud so `kc_client.py` can dynamically hydrate
`geminidataanalytics.GlossaryTerm` definitions directly from Knowledge Catalog.

Usage:
  # Preview glossary & terms without making GCP API calls:
  python3 benchmark/kc_ca_app/setup_knowledge_catalog.py --dry-run

  # Create / sync glossary & terms in GCP project mlanciau-looker-project:
  GCP_PROJECT_ID=mlanciau-looker-project python3 benchmark/kc_ca_app/setup_knowledge_catalog.py
"""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
from typing import Any

import yaml

HERE = Path(__file__).resolve().parent
DEFAULT_GLOSSARY_YAML = HERE / "knowledge_catalog_glossary.yaml"


def load_glossary_spec(path: Path = DEFAULT_GLOSSARY_YAML) -> dict[str, Any]:
  return yaml.safe_load(path.read_text(encoding="utf-8")) or {}


def sync_glossary(
    project_id: str,
    location: str,
    spec: dict[str, Any],
    dry_run: bool = False,
) -> dict[str, Any]:
  glossary_cfg = spec.get("glossary", {})
  glossary_id = glossary_cfg.get("id", "btc-trends-looker-glossary")
  terms = spec.get("terms", [])
  parent = f"projects/{project_id}/locations/{location}"
  glossary_name = f"{parent}/glossaries/{glossary_id}"

  summary = {
      "project_id": project_id,
      "location": location,
      "glossary_name": glossary_name,
      "display_name": glossary_cfg.get("display_name", glossary_id),
      "terms_count": len(terms),
      "term_ids": [t["id"] for t in terms],
      "dry_run": dry_run,
  }
  if dry_run:
    print(json.dumps(summary, indent=2))
    return summary

  from google.api_core import exceptions as gcp_exceptions
  from google.cloud import dataplex_v1
  from google.protobuf import field_mask_pb2

  client = dataplex_v1.BusinessGlossaryServiceClient(transport="rest")

  # 1. Create or reuse top-level Glossary
  try:
    client.get_glossary(name=glossary_name)
    print(f"Glossary already exists: {glossary_name}")
  except gcp_exceptions.NotFound:
    print(f"Creating Knowledge Catalog Glossary: {glossary_name} ...")
    op = client.create_glossary(
        parent=parent,
        glossary_id=glossary_id,
        glossary=dataplex_v1.Glossary(
            display_name=glossary_cfg.get("display_name", glossary_id),
            description=glossary_cfg.get("description", ""),
            labels={"domain": "bitcoin-google-trends", "semantic-layer": "looker"},
        ),
    )
    op.result(timeout=120)
    print(f"Created Glossary: {glossary_name}")

  # 2. Fetch existing terms once, then upsert each GlossaryTerm
  existing_names = {
      t.name for t in client.list_glossary_terms(parent=glossary_name)
  }
  created, updated = 0, 0
  for item in terms:
    term_id = item["id"]
    term_name = f"{glossary_name}/terms/{term_id}"
    label_map = {
        f"tag_{i}": str(lbl).lower().replace(" ", "_")
        for i, lbl in enumerate(item.get("labels", []))
    }
    term_pb = dataplex_v1.GlossaryTerm(
        name=term_name,
        parent=glossary_name,
        display_name=item["display_name"],
        description=item["description"],
        labels=label_map,
    )
    if term_name in existing_names:
      client.update_glossary_term(
          term=term_pb,
          update_mask=field_mask_pb2.FieldMask(
              paths=["display_name", "description", "labels"]
          ),
      )
      updated += 1
    else:
      client.create_glossary_term(
          parent=glossary_name,
          term_id=term_id,
          term=term_pb,
      )
      created += 1

  summary["created_terms"] = created
  summary["updated_terms"] = updated
  print(json.dumps(summary, indent=2))
  return summary


def main() -> None:
  parser = argparse.ArgumentParser(description=__doc__)
  parser.add_argument(
      "--project",
      default=os.environ.get("GCP_PROJECT_ID", os.environ.get("GOOGLE_CLOUD_PROJECT", "")),
      help="GCP project ID (defaults to GCP_PROJECT_ID).",
  )
  parser.add_argument(
      "--location",
      default=os.environ.get("KC_GLOSSARY_LOCATION", "global"),
      help="Knowledge Catalog glossary location (default: global).",
  )
  parser.add_argument(
      "--spec",
      type=Path,
      default=DEFAULT_GLOSSARY_YAML,
      help="Path to knowledge_catalog_glossary.yaml.",
  )
  parser.add_argument(
      "--dry-run",
      action="store_true",
      help="Validate glossary spec and print plan without calling Dataplex API.",
  )
  args = parser.parse_args()

  if not args.dry_run and not args.project:
    raise SystemExit("Set --project or GCP_PROJECT_ID to provision Knowledge Catalog.")

  spec = load_glossary_spec(args.spec)
  sync_glossary(
      project_id=args.project or "<PROJECT_ID>",
      location=args.location,
      spec=spec,
      dry_run=args.dry_run,
  )


if __name__ == "__main__":
  main()
