# AI Assistant End-to-End Developer Document

This document explains the implemented flow, what each method does, and every location where environment URLs/secrets must be replaced.

## 1) Architecture

1. User enters prompt in Salesforce UI (`agentforce360Console` LWC).
2. LWC sends payload to iframe bridge (`postMessage`).
3. Iframe bridge calls Salesforce Apex REST API (`/services/apexrest/agentforce360/v1/prompt`).
4. Apex REST delegates to `Agentforce360Orchestrator.processPrompt()`.
5. Orchestrator validates issuer, classifies prompt, wraps guardrails, and calls Python API.
6. Python API applies additional guardrails and either:
   - Calls real pipeline executor, or
   - Returns local fallback markdown.
7. Markdown returns to Apex -> iframe -> LWC for render.

## 2) Component-by-Component

### A) Salesforce UI

- File: `force-app/main/default/lwc/agentforce360Console/agentforce360Console.html`
- File: `force-app/main/default/lwc/agentforce360Console/agentforce360Console.js`
- Role:
  - Captures NLP prompt.
  - Sends `AGENT_REQUEST` to iframe.
  - Receives `AGENT_RESPONSE`.
  - Supports direct Apex fallback for troubleshooting.

Methods in JS:
- `handleSendViaIframe()`: sends the request to iframe.
- `handleDirectApex()`: bypasses iframe and calls Apex directly.
- `handleIframeMessage()`: consumes iframe response and updates UI.

### B) Iframe Middle Layer

- File: `iframe-bridge/index.html`
- Role:
  - Listens for message from Salesforce LWC.
  - Calls Apex REST endpoint using OAuth bearer token.
  - Sends markdown/error back to parent window.

### C) Salesforce REST + Orchestration

- File: `force-app/main/default/classes/Agentforce360IframeApi.cls`
  - `postPrompt()`: accepts REST payload and calls orchestrator.
- File: `force-app/main/default/classes/Agentforce360Orchestrator.cls`
  - `processPrompt()`: top-level orchestration.
  - `validateRequest()`: checks required fields.
  - `validateIframeIssuer()`: checks host/origin trust.
  - `classifyPrompt()`: prompt routing type.
  - `buildPromptTemplate()`: guardrail wrapper text.
  - `callPipelineApi()`: outbound call to Python endpoint.

### D) Python Middleware

- File: `python-service/app/main.py`
- Role:
  - Enforces guardrails.
  - Optionally calls downstream pipeline API.
  - Normalizes response schema (`markdown`).

Methods:
- `apply_guardrails()`: blocks obvious secret/token extraction attempts.
- `build_pipeline_payload()`: builds normalized payload for your executor.
- `ask_agent()`: primary API route.

## 3) All Required Replacements Before Production

### Replace URL placeholders

1. In `agentforce360Console.js`
   - `IFRAME_ORIGIN = https://YOUR-IFRAME-DOMAIN.example.com`
   - `PIPELINE_ENDPOINT = https://YOUR-PYTHON-API.example.com/api/v1/agent/ask`

2. In `iframe-bridge/index.html`
   - `SALESFORCE_REST_URL = https://YOUR-SALESFORCE-DOMAIN.../services/apexrest/agentforce360/v1/prompt`
   - `ALLOWED_PARENT_ORIGIN = https://YOUR-SALESFORCE-DOMAIN.my.salesforce.com`

3. In `python-service/.env.example`
   - `PIPELINE_EXECUTOR_URL`

### Replace secret placeholders

1. `iframe-bridge/index.html`
   - `ACCESS_TOKEN = REPLACE_WITH_OAUTH_ACCESS_TOKEN`
   - In production, do not hardcode token. Fetch short-lived token via secure backend or OAuth flow.

2. `python-service/.env`
   - `PIPELINE_BEARER_TOKEN`
   - Store in secrets manager (not source code).

### Salesforce configuration replacements

- Add CSP Trusted Sites for:
  - iframe domain
  - python API domain
- Use Named Credentials/External Credentials for callouts (recommended).
- Move origin allowlist to Custom Metadata for multi-org dynamic behavior.

## 4) Security and Guardrail Notes

- Current issuer validation is basic string containment and should be replaced with strict allowlist records.
- Current Python guardrails are keyword-based starter checks; extend with enterprise policy engine.
- Keep markdown rendering restricted to safe subset in UI.
- Add request ID, audit logs, and retention controls for compliance.

## 5) Runtime Contracts

### LWC -> iFrame message

```json
{
  "type": "AGENT_REQUEST",
  "promptText": "user prompt",
  "userId": "005...",
  "sessionId": "session id",
  "orgHost": "mydomain.my.salesforce.com",
  "iframeOrigin": "https://iframe-host",
  "pipelineEndpoint": "https://python-host/api/v1/agent/ask"
}
```

### Apex -> Python call body

```json
{
  "prompt": "wrapped prompt with guardrails",
  "userId": "005...",
  "sessionId": "session id"
}
```

### Python response

```json
{
  "markdown": "### formatted markdown response",
  "source": "pipeline",
  "blocked": false
}
```

## 6) Local Test Sequence

1. Start python service:
   - `uvicorn app.main:app --reload --port 8000` (from `python-service`)
2. Update `PIPELINE_ENDPOINT` in LWC to your running Python URL.
3. Deploy Salesforce metadata.
4. Place `agentforce360Console` on an app/home page.
5. Host `iframe-bridge/index.html` on trusted HTTPS domain.
6. Verify:
   - pharma prompt classification path
   - compliance prompt classification path
   - blocked prompt guardrail behavior
