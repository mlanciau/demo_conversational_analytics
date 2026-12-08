"""Programmatic ADK Runner wrapper for App v3 (used by eval/run_eval.py and CLI tests)."""

from __future__ import annotations

import asyncio
import json
import re
import time
import uuid
from dataclasses import dataclass, field
from typing import Any

from google.adk.runners import Runner
from google.adk.sessions import InMemorySessionService
from google.genai import types as genai_types

from btc_analyst.agent import app as adk_app


@dataclass
class ADKTurnResult:
  """Structured output captured from a multi-agent Google ADK run."""

  question: str
  answer_text: str = ""
  agents_involved: list[str] = field(default_factory=list)
  tool_calls: list[dict[str, Any]] = field(default_factory=list)
  looker_queries: list[dict[str, Any]] = field(default_factory=list)
  looker_urls: list[str] = field(default_factory=list)
  tables: list[dict[str, Any]] = field(default_factory=list)
  errors: list[str] = field(default_factory=list)
  latency_ms: int = 0


def _extract_rows_from_tool_response(resp: Any) -> list[dict[str, Any]]:
  if isinstance(resp, list) and all(isinstance(r, dict) for r in resp):
    return resp
  text = ""
  if isinstance(resp, dict):
    if isinstance(resp.get("result"), str):
      text = resp["result"]
    elif isinstance(resp.get("content"), list):
      text = "\n".join(
          str(c.get("text", "")) for c in resp["content"] if isinstance(c, dict)
      )
    else:
      text = json.dumps(resp)
  elif isinstance(resp, str):
    text = resp
  else:
    text = str(resp)

  stripped = text.strip()
  if not stripped:
    return []
  try:
    parsed = json.loads(stripped)
    if isinstance(parsed, list) and all(isinstance(r, dict) for r in parsed):
      return parsed
    if isinstance(parsed, dict) and any("." in k for k in parsed.keys()):
      return [parsed]
  except json.JSONDecodeError:
    pass

  rows: list[dict[str, Any]] = []
  for line in stripped.splitlines():
    line = line.strip()
    if not line.startswith("{"):
      continue
    try:
      obj = json.loads(line)
      if isinstance(obj, dict):
        rows.append(obj)
    except json.JSONDecodeError:
      continue
  return rows


class ADKLookerClient:
  """Runs single-turn or multi-turn queries through the `btc_analyst` ADK App."""

  def __init__(self) -> None:
    self._session_service = InMemorySessionService()
    self._runner = Runner(
        app=adk_app,
        session_service=self._session_service,
    )

  async def ask_async(
      self,
      question: str,
      user_id: str = "eval_user",
      session_id: str | None = None,
  ) -> ADKTurnResult:
    sid = session_id or f"sess-{uuid.uuid4().hex[:8]}"
    existing = await self._session_service.get_session(
        app_name=adk_app.name, user_id=user_id, session_id=sid
    )
    if existing is None:
      await self._session_service.create_session(
          app_name=adk_app.name, user_id=user_id, session_id=sid
      )

    result = ADKTurnResult(question=question)
    start = time.perf_counter()

    msg = genai_types.Content(
        role="user", parts=[genai_types.Part.from_text(text=question)]
    )
    async for event in self._runner.run_async(
        user_id=user_id, session_id=sid, new_message=msg
    ):
      author = getattr(event, "author", None)
      if author and author != "user" and author not in result.agents_involved:
        result.agents_involved.append(author)

      content = getattr(event, "content", None)
      parts = getattr(content, "parts", None) or []
      for part in parts:
        fc = getattr(part, "function_call", None)
        if fc:
          call_args = dict(getattr(fc, "args", None) or {})
          result.tool_calls.append(
              {"agent": author, "tool": fc.name, "args": call_args}
          )
          if fc.name == "query":
            result.looker_queries.append(call_args)

        fr = getattr(part, "function_response", None)
        if fr:
          resp_payload = getattr(fr, "response", None)
          if fr.name == "query":
            rows = _extract_rows_from_tool_response(resp_payload)
            if rows:
              result.tables.append(
                  {"name": f"adk_query_{len(result.tables) + 1}", "rows": rows}
              )
          elif fr.name == "query_url":
            urls = re.findall(
                r"https?://[^\s\"'<>]+/x/[A-Za-z0-9_-]+", str(resp_payload)
            )
            for u in urls:
              if u not in result.looker_urls:
                result.looker_urls.append(u)

        text = getattr(part, "text", None)
        if text and event.is_final_response():
          result.answer_text = (
              (result.answer_text + "\n\n" + text).strip()
              if result.answer_text
              else text.strip()
          )

    result.latency_ms = int((time.perf_counter() - start) * 1000)
    return result

  def ask(self, question: str, session_id: str | None = None) -> ADKTurnResult:
    return asyncio.run(self.ask_async(question, session_id=session_id))
