"""FastAPI + ADK Web UI entrypoint for local execution and Cloud Run deployment."""

from __future__ import annotations

import os
import sys
from pathlib import Path

from dotenv import load_dotenv
from google.adk.cli.fast_api import get_fast_api_app

load_dotenv()

AGENTS_DIR = str(Path(__file__).resolve().parent)
if AGENTS_DIR not in sys.path:
  sys.path.insert(0, AGENTS_DIR)

app = get_fast_api_app(
    agents_dir=AGENTS_DIR,
    web=True,
    allow_origins=["*"],
)

if __name__ == "__main__":
  import uvicorn

  uvicorn.run(
      app,
      host="0.0.0.0",
      port=int(os.environ.get("PORT", "8080")),
  )
