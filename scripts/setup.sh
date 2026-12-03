#!/usr/bin/env bash
# One-command reproducible org for reviewers: creates a scratch org, deploys, loads sample data.
set -euo pipefail
ALIAS="${1:-agentforce-service-copilot}"
sf org create scratch -f config/project-scratch-def.json -a "$ALIAS" -d -y 7
sf project deploy start -o "$ALIAS"
# sf data import tree -p data/sample-plan.json -o "$ALIAS"
sf org open -o "$ALIAS"
