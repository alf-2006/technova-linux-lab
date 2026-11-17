#!/usr/bin/env bash
set -Eeuo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
missing=0
printf '=== TechNova lab environment ===\n'
if [[ -r /etc/os-release ]]; then
    # shellcheck disable=SC1091
    source /etc/os-release
    printf 'OS: %s\n' "${PRETTY_NAME:-unknown}"
    if [[ "${ID:-}" != ubuntu ]]; then
        printf 'WARNING: the assignment requires Ubuntu; this OS is different.\n'
    fi
fi
printf 'User: %s\n' "$(id -un)"
printf 'Workspace: %s\n' "$REPO_ROOT"
printf 'Kernel shared with container host: %s\n\n' "$(uname -r)"

required=(bash sudo git useradd usermod userdel groupadd groupmod groupdel passwd
          chmod chown chgrp id getent find grep tar gzip cp mv rm stat namei
          ps top htop free df du who w tree nano getfacl setfacl script shellcheck
          runuser flock mktemp sha256sum cmp awk sort readlink)
for tool in "${required[@]}"; do
    if command -v "$tool" >/dev/null 2>&1; then
        printf '[OK] %s\n' "$tool"
    else
        printf '[MISSING] %s\n' "$tool"
        missing=1
    fi
done

if sudo -n true 2>/dev/null; then
    printf '\n[OK] non-interactive sudo is available.\n'
else
    printf '\n[MISSING] passwordless sudo is expected for the vscode lab admin.\n'
    missing=1
fi
printf '\nLab accounts are practice identities, not GitHub/Codespaces logins.\n'
printf 'who/w may show no sessions in a container; that alone is not an error.\n'
printf 'Files in /workspaces persist across rebuilds; OS accounts must be recreated.\n'
exit "$missing"
