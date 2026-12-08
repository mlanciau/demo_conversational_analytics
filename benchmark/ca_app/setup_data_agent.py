#!/usr/bin/env python3
"""Create or update a persistent Google Cloud Conversational Analytics DataAgent.

Uses google-cloud-geminidataanalytics (v1) to provision a reusable DataAgent
backed by the 5 LookML Explores, 4-part YAML instructions, and 5 verified
LookerGoldenQuery seeds.

Usage:
  export GCP_PROJECT_ID=mlanciau-looker-project
  python3 benchmark/ca_app/setup_data_agent.py --agent-id btc-trends-looker-agent
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from dotenv import load_dotenv
from google.api_core import client_options
from google.api_core import exceptions as gcp_exceptions
from google.cloud import geminidataanalytics as gda
from google.protobuf import field_mask_pb2

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ca_client import (  # noqa: E402
    CAConfig,
    DEFAULT_AGENT_PAYLOAD_PATH,
    DEFAULT_INSTRUCTIONS_PATH,
    build_api_endpoint,
    build_looker_context,
)


def upsert_data_agent(agent_id: str, config: CAConfig) -> gda.DataAgent:
  if not config.gcp_project_id:
    raise SystemExit("GCP_PROJECT_ID must be set (via .env or environment).")

  spec = json.loads(DEFAULT_AGENT_PAYLOAD_PATH.read_text(encoding="utf-8"))
  context = build_looker_context(
      config,
      payload_path=DEFAULT_AGENT_PAYLOAD_PATH,
      instructions_path=DEFAULT_INSTRUCTIONS_PATH,
  )

  opts = client_options.ClientOptions(
      api_endpoint=build_api_endpoint(config.gcp_location)
  )
  client = gda.DataAgentServiceClient(client_options=opts)

  agent_name = f"{config.parent}/dataAgents/{agent_id}"
  agent = gda.DataAgent(
      name=agent_name,
      display_name=spec["name"],
      description=spec["description"],
      data_analytics_agent=gda.DataAnalyticsAgent(
          staging_context=context,
          published_context=context,
      ),
  )

  try:
    client.get_data_agent(name=agent_name)
    exists = True
  except gcp_exceptions.NotFound:
    exists = False

  if exists:
    mask = field_mask_pb2.FieldMask(
        paths=[
            "display_name",
            "description",
            "data_analytics_agent.staging_context",
            "data_analytics_agent.published_context",
        ]
    )
    req = gda.UpdateDataAgentRequest(data_agent=agent, update_mask=mask)
    if hasattr(client, "update_data_agent_sync"):
      updated = client.update_data_agent_sync(request=req)
    else:
      updated = client.update_data_agent(request=req).result()
    print(f"Updated DataAgent: {updated.name}")
    return updated

  req = gda.CreateDataAgentRequest(
      parent=config.parent,
      data_agent_id=agent_id,
      data_agent=agent,
  )
  if hasattr(client, "create_data_agent_sync"):
    created = client.create_data_agent_sync(request=req)
  else:
    created = client.create_data_agent(request=req).result()
  print(f"Created DataAgent: {created.name}")
  return created


def main() -> None:
  load_dotenv()
  parser = argparse.ArgumentParser(description=__doc__)
  parser.add_argument(
      "--agent-id",
      default="btc-trends-looker-agent",
      help="DataAgent resource ID (<= 63 chars, lowercase letters/digits/hyphens).",
  )
  parser.add_argument(
      "--enable-python",
      action="store_true",
      help="Enable Python Code Interpreter inside the DataAgent context.",
  )
  args = parser.parse_args()

  config = CAConfig.from_env()
  if args.enable_python:
    config.enable_python_analysis = True
  upsert_data_agent(args.agent_id, config)


if __name__ == "__main__":
  main()
