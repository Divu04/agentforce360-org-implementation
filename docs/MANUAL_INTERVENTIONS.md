# Manual Interventions - Agentforce360

This document lists all items that require manual setup or environment-specific values.

## 1) Salesforce Org Security Setup

- Create a Connected App or use existing enterprise auth standard.
- Configure CSP Trusted Sites for your iframe origin and pipeline domain.
- Configure Remote Site Settings if not using Named Credentials.
- Preferred: configure External Credential + Named Credential for pipeline API auth.

## 2) Iframe Issuer Matching

- Ensure iframe sends org identity and issuer details to Apex.
- Required runtime values:
  - `orgHost` (example: `mydomain.my.salesforce.com`)
  - `iframeOrigin` (example: `https://mydomain.my.salesforce.com/embedded-app`)
- Replace temporary string containment logic with explicit allowlist from Custom Metadata:
  - `OrgHost__c`
  - `AllowedIframeOrigin__c`
  - `Active__c`

## 3) Replace Placeholder Endpoint/Auth

- Set real pipeline endpoint in UI payload or org config.
- If endpoint requires token/key:
  - Store secret in External Credential/Named Principal.
  - Do not hardcode token in Apex.

## 4) Agent Response Contract

- Expected pipeline response body (JSON):

```json
{
  "markdown": "### Response content in markdown"
}
```

- If your pipeline returns another schema, update parsing in `callPipelineApi()`.

## 5) Guardrail Tuning

- Current guardrail text in `buildPromptTemplate()` is minimal.
- Replace with enterprise policy language:
  - data classification constraints
  - prohibited output categories
  - citation requirements
  - escalation behavior for unsafe requests

## 6) Agentforce Runtime Integration

- Expose `processPrompt()` via your chosen integration path:
  - LWC/Aura controller call
  - Apex REST wrapper if external caller needs direct HTTP access
  - Flow/Invocable adaptation if business users trigger via Flow
- Confirm markdown renderer in iframe/UI allows only safe markdown subset.

## 7) Production Readiness Checklist

- Add retry/backoff and idempotency key for pipeline API call.
- Add observability:
  - transaction ID
  - latency logs
  - failure reason taxonomy
- Add PII masking before callout if required by policy.
- Add data retention/zero-retention controls aligned with trust layer design.
