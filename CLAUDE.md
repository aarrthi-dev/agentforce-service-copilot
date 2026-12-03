# Project: agentforce-service-copilot

@memory/MEMORY.md

## Goal
A Claude-powered copilot on the Salesforce Case page that summarizes cases, drafts replies, and proposes
next actions an agent must confirm - showing the Agentforce pattern (grounding, trust layer, actions, audit)
built from first principles in Apex + LWC.

## Architecture
See `docs/plan.md` (build plan) and README "Architecture". Key classes: `CopilotController` (facade),
`CaseCopilotService` (grounding, tools, validation), `AnthropicClient` (Messages API over Named Credential),
`PiiMasker` (trust layer), `CopilotAuditLogger` (Copilot_Interaction__c).

## Project-specific rules
- All model calls go through `LlmClient`; tests use `FakeLlmClient` (service) or `AnthropicMock` (HTTP).
- Errors are returned in `CopilotResult`, not thrown, so audit rows are not rolled back.
- Any new action must be added to `actionTools()`, `validate()` AND its own branch in `executeAction()` (unknown actions throw), and must execute in USER_MODE.
- Mask PII on full field values before truncating (`scrub()`), never after.
- Never put the API key, org IDs, or auth URLs in the repo; CI greps for `sk-ant-`.

## Commands
`npm run test:unit` · `npm run prettier:verify` · `scripts/setup.sh [alias]`
