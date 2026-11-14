#!/usr/bin/env bash
# Learning scaffold only: this is NOT a completed bonus submission.
set -Eeuo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
COMPANY_ROOT="$REPO_ROOT/lab/company"
BACKUP_ROOT="$REPO_ROOT/lab/backups"

main() {
    printf 'TODO: implement the TechNova bonus script after manual practice.\n'
    printf 'Company directory: %s\n' "$COMPANY_ROOT"
    printf 'Backup directory: %s\n' "$BACKUP_ROOT"
    # TODO: check Ubuntu and sudo privileges; use sudo for individual admin commands.
    # TODO: create tn_* department groups if they do not exist.
    # TODO: create tn_* employees with deterministic UID/GID values or record mappings.
    # TODO: create department directories and demo files without overwriting work.
    # TODO: set ownership and least-privilege permissions (never chmod 777).
    # TODO: verify allowed and denied access using employee identities, not root.
    # TODO: make a timestamped compressed backup and verify it can be listed/restored.
    # TODO: make repeated execution safe; explain every command in your report.
    printf 'No project accounts, permissions, or backups have been created.\n'
    return 2
}

main "$@"
