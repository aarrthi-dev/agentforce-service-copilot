---
name: model-and-api-choices
description: Why the copilot uses claude-opus-5-5 at low effort with fallbacks, and no temperature
type: project
---
Default model `claude-opus-5-5`, `output_config.effort = low`, `anthropic-version: 2026-10-21`, server-side
refusal fallbacks on (`fallbacks: "default"` + beta `server-side-fallback-2026-07-01`). All configurable in
`Copilot_Setting__mdt.Default`.
**Why:** Opus 5.5 is the current default model; thinking can't be disabled on it, so effort is the speed/cost dial
(low keeps responses well under the 120s Apex callout limit). `temperature` and forced `tool_choice` are rejected
by this model family, so tools use `tool_choice: auto` + `strict: true` and the prompt steers.
**How to apply:** change model/effort in custom metadata, not code; re-run evals (phase 2) before changing defaults.
