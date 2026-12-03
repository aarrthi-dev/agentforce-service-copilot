#!/usr/bin/env bash
# One command to a working demo org: scratch org + deploy + permissions + sample data.
# Prerequisite: a Dev Hub (free Developer Edition with Dev Hub enabled) set as default: sf org login web -d
set -euo pipefail
ALIAS="${1:-copilot}"
sf org create scratch -f config/project-scratch-def.json -a "$ALIAS" -d -y 7 -w 10
sf project deploy start -o "$ALIAS" -w 20
sf org assign permset -n Service_Copilot_User -o "$ALIAS"
sf data import tree -p data/sample-plan.json -o "$ALIAS"
cat <<'MSG'

Almost done - add your Anthropic API key (it is stored only in the org, never in this repo):
  Setup > Named Credentials > External Credentials > Anthropic > Principals > Default
  > Authentication Parameters > Add: Name = ApiKey, Value = <your key>
Then add the "Service Copilot" component to the Case record page in Lightning App Builder.
MSG
sf org open -o "$ALIAS" -p /lightning/o/Case/list
