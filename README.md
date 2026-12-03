# Agentforce Service Copilot

> A Claude-powered assistant on the Salesforce Case page that summarizes cases, drafts replies and proposes next actions that a human must confirm. It's the Agentforce pattern (grounding, trust layer, actions, audit) built from first principles in Apex and LWC.

![CI](https://img.shields.io/badge/CI-GitHub_Actions-blue) ![LWC tests](https://img.shields.io/badge/LWC_tests-6_passing-brightgreen) ![License](https://img.shields.io/badge/license-MIT-lightgrey)

## Demo
<!-- TODO: 60-second GIF: Summarize → Draft reply → Suggest actions → Confirm "Set priority to High" -->
_Demo GIF coming soon. Run `scripts/setup.sh` to try it in your own scratch org._

## What it does
- **Summarize case:** five bullets on the problem, what's been tried, status and open questions. It's grounded in the case fields, the last 10 comments and the last 5 emails.
- **Draft reply:** an empathetic, specific reply email under 180 words, for the agent to review and send.
- **Suggest next actions:** Claude proposes actions through tool calls (change priority, create a follow-up task, escalate). Nothing changes until the agent clicks **Confirm**.

## Why it's interesting
| Concern | How it's handled |
|---|---|
| **Data privacy (trust layer)** | `PiiMasker` replaces emails, phone numbers, card numbers and SSNs with placeholders *before* anything leaves Salesforce. It runs on each full field before truncation, so a cut can't leave part of a number unmasked. The audit log stores a SHA-256 hash of the prompt, never the text itself. |
| **Prompt injection** | Case text is wrapped in `<case>` tags and labelled untrusted in the system prompt. Angle brackets in case text are escaped, so it can't close the fence early, and links in answers aren't clickable. Tool calls are only *proposals*. They're validated against an allow-list, validated again on execution, and run in `USER_MODE`. The seed data includes an injection attempt (Case 4) to demo this. |
| **Human in the loop** | The agent confirms each action. Unknown or malformed tool calls are dropped before the agent sees them. |
| **Security model** | Every SOQL query and DML statement runs `WITH USER_MODE` / `AccessLevel.USER_MODE`, so the copilot can never see or do more than the user can. A read-only-user test proves it. |
| **Secrets** | The API key lives in an External Credential set up in Setup, never in the repo. CI greps the repo for keys. |
| **Auditability** | Every call writes a `Copilot_Interaction__c` row with action, model, input and output tokens, latency, PII redaction count and status. Errors are *returned* rather than thrown, so failed calls still get logged. |
| **Reliability** | Overloaded or 5xx responses get one immediate retry, but only if enough of the 120s callout budget is left. Timeouts and empty answers become clear messages. 401 and 429 errors get clear messages. Server-side refusal fallbacks are on. Case context has fixed size limits, so busy cases stay within governor limits. |
| **Swappable model** | `LlmClient` interface. Model, effort and max tokens are set in `Copilot_Setting__mdt`, so changing them doesn't need a deploy. |

## Architecture
```mermaid
flowchart LR
  subgraph Salesforce
    LWC[caseCopilot LWC<br/>Case record page] -->|"@AuraEnabled"| CTRL[CopilotController]
    CTRL --> SVC[CaseCopilotService<br/>grounding · tools · allow-list]
    SVC -->|USER_MODE SOQL| DATA[(Case · CaseComment · EmailMessage)]
    SVC --> PII[PiiMasker<br/>trust layer]
    SVC --> LLM[AnthropicClient<br/>implements LlmClient]
    SVC --> AUD[CopilotAuditLogger] --> LOG[(Copilot_Interaction__c)]
    SVC -->|confirmed actions, USER_MODE DML| DATA
    CFG[(Copilot_Setting__mdt)] --> LLM
  end
  LLM -->|"callout:Anthropic_API<br/>External Credential x-api-key"| API[Claude Messages API<br/>claude-opus-5-5]
```

## Quickstart
Prerequisites: [Salesforce CLI](https://developer.salesforce.com/tools/salesforcecli), a free [Developer Edition](https://developer.salesforce.com/signup) org with Dev Hub enabled, and an Anthropic API key.

```bash
sf org login web -d -a devhub          # once: authorize your Dev Hub
scripts/setup.sh copilot               # scratch org + deploy + permset + sample data
```
Then add your API key in **Setup → Named Credentials → External Credentials → Anthropic → Principals → Default → Authentication Parameters** (Name `ApiKey`). Finally, drop the **Service Copilot** component onto the Case record page.

Local checks (no org needed):
```bash
npm install
npm run test:unit
npm run prettier:verify
```

## Results
| Metric | Value |
|---|---|
| LWC Jest tests | 6 passing · 95% statements |
| Apex tests | 33 tests written across 4 classes. **Not yet run against an org.** CI runs them once Dev Hub secrets are added. |
| Avg latency / tokens per call | _Logged in `Copilot_Interaction__c`; numbers will be published after the first demo run_ |
| PII patterns masked | email, phone, card, SSN (regex) |

## Known limitations
- PII masking uses regex and is best-effort. Names and free-form addresses are **not** detected.
- Calls are synchronous, so the 120s Apex callout limit applies. If latency becomes an issue, the plan moves to Continuation or Queueable.
- The External/Named Credential metadata was written by hand. If the deploy rejects it, create the credential in Setup and run `sf project retrieve start`.
- Each click is a synchronous callout of several seconds. Salesforce allows only ~10 concurrent long-running requests per org, so a busy team would need the planned move to Apex `Continuation`.
- Callouts are mocked in tests. Before a demo, send one real request (the body `AnthropicClient.buildRequest` builds) to confirm the API version, beta header and effort settings are accepted.
- Reading `EmailMessage` needs Email-to-Case / Enhanced Email in the org. It is on by default in new orgs, but the scratch definition doesn't pin it yet.

## Roadmap
See [`docs/plan.md`](docs/plan.md).
- **Phase 2:** Knowledge-article retrieval with citations (RAG), and an offline eval harness (labelled cases → summary and reply quality scores).
- Optional: a Render-hosted proxy with a Supabase log store, and a demo GIF.

## How this was built
Built with Claude Code, using a crew of specialised agents (tech-lead, apex-developer, lwc-developer and others). See `.claude/agents/`.
