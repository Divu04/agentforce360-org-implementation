from __future__ import annotations

import os
from typing import Any

import httpx
from fastapi import FastAPI, HTTPException
from langsmith import traceable
from pydantic import BaseModel, Field


class AgentRequest(BaseModel):
    prompt: str = Field(..., min_length=1)
    userId: str = Field(..., min_length=1)
    sessionId: str = Field(..., min_length=1)
    classification: str | None = None
    orgHost: str | None = None


class AgentResponse(BaseModel):
    markdown: str
    source: str
    blocked: bool = False
    inputTokens: int = 0
    outputTokens: int = 0
    totalTokens: int = 0
    estimatedCostUsd: float = 0.0


app = FastAPI(title="Agentforce360 Middleware API", version="1.0.0")


def _read_float_env(name: str, default: float) -> float:
    raw = os.getenv(name, "").strip()
    if not raw:
        return default
    try:
        return float(raw)
    except ValueError:
        return default


def _get_pricing() -> tuple[float, float]:
    # Default values are placeholders and must be set per selected model.
    input_cost_per_1m = _read_float_env("MODEL_INPUT_COST_PER_1M_USD", 0.0)
    output_cost_per_1m = _read_float_env("MODEL_OUTPUT_COST_PER_1M_USD", 0.0)
    return input_cost_per_1m, output_cost_per_1m


def _extract_usage(data: dict[str, Any]) -> tuple[int, int, int]:
    usage = data.get("usage", {}) if isinstance(data.get("usage"), dict) else {}
    input_tokens = int(
        usage.get("input_tokens")
        or usage.get("prompt_tokens")
        or usage.get("promptTokenCount")
        or 0
    )
    output_tokens = int(
        usage.get("output_tokens")
        or usage.get("completion_tokens")
        or usage.get("candidatesTokenCount")
        or 0
    )
    total_tokens = int(usage.get("total_tokens") or (input_tokens + output_tokens))
    return input_tokens, output_tokens, total_tokens


def _estimate_cost_usd(input_tokens: int, output_tokens: int) -> float:
    input_cost_per_1m, output_cost_per_1m = _get_pricing()
    input_cost = (input_tokens / 1_000_000) * input_cost_per_1m
    output_cost = (output_tokens / 1_000_000) * output_cost_per_1m
    return round(input_cost + output_cost, 8)


@traceable(name="apply_guardrails", run_type="tool")
def apply_guardrails(prompt: str) -> tuple[bool, str]:
    lowered = prompt.lower()
    blocked_keywords = ["secret", "password", "token", "api key", "credential"]
    if any(keyword in lowered for keyword in blocked_keywords):
        return True, (
            "### Request blocked by guardrails\n\n"
            "The prompt appears to request restricted data."
        )
    return False, prompt


@traceable(name="build_pipeline_payload", run_type="tool")
def build_pipeline_payload(req: AgentRequest, guarded_prompt: str) -> dict[str, Any]:
    return {
        "prompt": guarded_prompt,
        "userId": req.userId,
        "sessionId": req.sessionId,
        "classification": req.classification or "GENERAL_QUERY",
        "orgHost": req.orgHost,
        "responseFormat": "markdown",
    }


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@traceable(name="call_pipeline_executor", run_type="llm")
async def _call_pipeline_executor(
    pipeline_url: str, payload: dict[str, Any], headers: dict[str, str]
) -> dict[str, Any]:
    async with httpx.AsyncClient(timeout=30.0) as client:
        response = await client.post(pipeline_url, json=payload, headers=headers)
        response.raise_for_status()
        return response.json()


@app.post("/api/v1/agent/ask", response_model=AgentResponse)
@traceable(name="agentforce360_ask", run_type="chain")
async def ask_agent(req: AgentRequest) -> AgentResponse:
    blocked, guarded_or_reason = apply_guardrails(req.prompt)
    if blocked:
        return AgentResponse(
            markdown=guarded_or_reason,
            source="guardrail",
            blocked=True,
            inputTokens=0,
            outputTokens=0,
            totalTokens=0,
            estimatedCostUsd=0.0,
        )

    pipeline_url = os.getenv("PIPELINE_EXECUTOR_URL", "").strip()
    if not pipeline_url:
        # Local fallback so Salesforce can be tested without external AI infra.
        return AgentResponse(
            markdown=(
                "### Agent middleware response\n\n"
                f"- User: `{req.userId}`\n"
                f"- Session: `{req.sessionId}`\n"
                f"- Prompt accepted: {guarded_or_reason}"
            ),
            source="local-fallback",
            inputTokens=0,
            outputTokens=0,
            totalTokens=0,
            estimatedCostUsd=0.0,
        )

    payload = build_pipeline_payload(req, guarded_or_reason)
    headers = {"Content-Type": "application/json"}
    token = os.getenv("PIPELINE_BEARER_TOKEN", "").strip()
    if token:
        headers["Authorization"] = f"Bearer {token}"

    try:
        data = await _call_pipeline_executor(pipeline_url, payload, headers)
    except httpx.HTTPError as exc:
        raise HTTPException(status_code=502, detail=f"Pipeline call failed: {exc}") from exc

    markdown = data.get("markdown")
    if not markdown:
        markdown = f"### Pipeline response\n\n```json\n{data}\n```"

    input_tokens, output_tokens, total_tokens = _extract_usage(data)
    estimated_cost_usd = _estimate_cost_usd(input_tokens, output_tokens)

    return AgentResponse(
        markdown=markdown,
        source="pipeline",
        blocked=False,
        inputTokens=input_tokens,
        outputTokens=output_tokens,
        totalTokens=total_tokens,
        estimatedCostUsd=estimated_cost_usd,
    )
