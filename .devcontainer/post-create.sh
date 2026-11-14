#!/usr/bin/env bash
set -Eeuo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"
mkdir -p lab/company lab/backups evidence/screenshots

printf '\nTechNova Linux Lab: workspace ready.\n'
printf 'No employee accounts, groups, or department permissions were created.\n'
printf 'Start here: README.md and docs/PROJECT_GUIDE_AR.md\n'
printf 'Environment check: bash scripts/check-env.sh\n'
printf 'Record a practice session: bash scripts/record-session.sh practice\n'
printf 'Open Explorer and a terminal; maximize the terminal panel if needed.\n\n'

bash scripts/check-env.sh
