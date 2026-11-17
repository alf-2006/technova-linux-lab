#!/usr/bin/env bash
# غلاف توافق تاريخي: كل الخيارات تنفذها واجهة setup-company الرسمية.
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
TARGET="${SCRIPT_DIR}/setup-company.sh"
[[ -f "$TARGET" && ! -L "$TARGET" ]] || {
    printf '[ERROR] setup-company.sh is missing or is a symbolic link\n' >&2
    exit 1
}

exec bash -- "$TARGET" "$@"
