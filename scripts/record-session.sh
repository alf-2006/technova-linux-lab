#!/usr/bin/env bash
set -Eeuo pipefail

if [[ "${TECHNOVA_RECORDING:-0}" == 1 ]]; then
    printf 'A recording is already active. Type exit to finish it first.\n' >&2
    exit 1
fi
label="${1:-practice}"
if [[ $# -gt 1 || ! "$label" =~ ^[a-zA-Z0-9_-]+$ ]]; then
    printf 'Usage: bash scripts/record-session.sh [label: letters, numbers, _ or -]\n' >&2
    exit 2
fi
if [[ ! -t 0 || ! -t 1 ]]; then
    printf 'Run this script from an interactive terminal.\n' >&2
    exit 2
fi
command -v script >/dev/null 2>&1 || {
    printf 'Install util-linux to obtain the script command.\n' >&2
    exit 1
}
REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"
umask 077
mkdir -p evidence
logfile="$(mktemp "$REPO_ROOT/evidence/$(date +%Y%m%d-%H%M%S)-${label}-XXXXXX.log")"
printf 'Recording terminal output to: %s\n' "$logfile"
printf 'Use demo data only; do not print secrets/tokens. Type exit when finished.\n'
export TECHNOVA_RECORDING=1
script --quiet --return --flush --log-out "$logfile" --command 'bash -i'
printf '\nSaved: %s\n' "$logfile"
