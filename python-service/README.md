# Agentforce360 Python Middleware

## Run Locally

```bash
python -m venv .venv
. .venv/Scripts/activate
pip install -r requirements.txt
uvicorn app.main:app --reload --port 8000
```

## API Contract

- `POST /api/v1/agent/ask`
  - Request:
    - `prompt`
    - `userId`
    - `sessionId`
    - `classification` (optional)
    - `orgHost` (optional)
  - Response:
    - `markdown`
    - `source`
    - `blocked`
    - `inputTokens`
    - `outputTokens`
    - `totalTokens`
    - `estimatedCostUsd`

## Endpoint to wire in Salesforce

Set this value in `agentforce360Console.js`:

- `PIPELINE_ENDPOINT = https://<python-host>/api/v1/agent/ask`

## LangSmith Tracing and Cost

Set these environment variables in `.env` (or your secret manager):

- `LANGSMITH_TRACING=true`
- `LANGSMITH_API_KEY=<your-langsmith-key>`
- `LANGSMITH_PROJECT=agentforce360`
- `MODEL_INPUT_COST_PER_1M_USD=<model pricing>`
- `MODEL_OUTPUT_COST_PER_1M_USD=<model pricing>`

Notes:
- Traces include request chain spans (`agentforce360_ask`, guardrail step, payload step, pipeline step).
- Cost is estimated from `usage` returned by your pipeline executor.
