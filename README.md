# Agentforce360 Org Implementation

This repository implements your requested Salesforce -> iframe -> AI pipeline orchestration pattern and provides deploy/test automation for org alias `agentforce360`.

## What This Repo Implements

- Apex orchestrator class: `Agentforce360Orchestrator`
- Apex REST bridge: `Agentforce360IframeApi`
- Salesforce LWC UI: `agentforce360Console`
- Iframe bridge page: `iframe-bridge/index.html`
- Python middleware API: `python-service/app/main.py`
- Prompt processing pipeline:
  - Request validation
  - Iframe issuer/org host verification
  - Prompt classification
  - Guardrail-based prompt wrapping
  - External pipeline API call (or local fallback for initial tests)
- Apex unit tests in `Agentforce360OrchestratorTest`
- Scripts for org deployment and org test execution
- Detailed developer documentation and manual intervention runbook

## End-to-End Flow (Mapped to Your Prompt)

1. Salesforce UI sends `promptText`, `userId`, `sessionId`, `orgHost`, `iframeOrigin` to Apex.
2. `processPrompt()` validates required input and issuer matching.
3. `classifyPrompt()` identifies query type (pharma/compliance/general).
4. `buildPromptTemplate()` enforces response format and guardrails.
5. `callPipelineApi()` sends payload to your AI pipeline API endpoint.
6. Markdown response is returned to UI/iframe for render.

## URL and Secret Replacement Points

Replace these before production:

- `pipelineEndpoint`: currently passed by request payload; set to your real API URL.
- API auth for pipeline endpoint: configure Named Credential + External Credential (recommended) and update callout to use `callout:YourNamedCredential`.
- `orgHost`/`iframeOrigin` validation rules: move static check into environment-based allowlist (Custom Metadata).

## Methods and Responsibility

- `processPrompt()`: main orchestrator, error handling, full request lifecycle.
- `validateRequest()`: mandatory field checks.
- `validateIframeIssuer()`: host/origin security check.
- `classifyPrompt()`: prompt category routing.
- `buildPromptTemplate()`: template and guardrail composition.
- `callPipelineApi()`: outbound callout and markdown extraction.

## Deploy to Org `agentforce360`

```powershell
.\scripts\deploy-agentforce360.ps1
```

## Run Apex Tests in Org `agentforce360`

```powershell
.\scripts\test-agentforce360.ps1
```

## Manual Interventions

See `docs/MANUAL_INTERVENTIONS.md` for exact manual setup steps in Salesforce and iframe integration.

## Developer Document

Detailed end-to-end implementation and replacement points:

- `docs/AIASSISTANT_DEVELOPER_DOCUMENT.md`
