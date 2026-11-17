#!/usr/bin/env bash
# منسق bonus: ينفذ مراحل الوكلاء بالترتيب ولا يمرر مسارات يحددها المستخدم.
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=scripts/lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

tn_init

usage() {
    cat <<'USAGE'
Usage: scripts/setup-company.sh [--dry-run|--help]

ينفذ بالترتيب: create-users, create-files, set-permissions,
verify-permissions, backup-company. --dry-run يطبع الخطة فقط بلا root
وبلا تغيير في النظام أو ملفات اللاب.
USAGE
}

DRY_RUN=0
case "${1:-}" in
    '') ;;
    --dry-run) DRY_RUN=1 ;;
    --help) [[ "${1}" == --help ]] && { usage; exit 0; } ;;
    *) tn_usage_error "unsupported argument: ${1}" ;;
esac
[[ $# -le 1 ]] || tn_usage_error 'only one option is supported'

scripts=(
    create-users.sh
    create-files.sh
    set-permissions.sh
    verify-permissions.sh
    backup-company.sh
)

if (( DRY_RUN )); then
    printf 'TechNova setup dry-run (no state changes)\n'
    printf 'Repository: %s\n' "$REPO_ROOT"
    printf 'Plan:\n'
    for script in "${scripts[@]}"; do
        printf '  - bash %s\n' "${SCRIPT_DIR}/${script}"
    done
    exit 0
fi

# لا نبدأ إعداداً حقيقياً على نظام غير Ubuntu.
if [[ ! -r /etc/os-release ]]; then
    tn_die 'cannot verify operating system: /etc/os-release is unavailable'
fi
# shellcheck disable=SC1091
source /etc/os-release
[[ "${ID:-}" == ubuntu ]] || tn_die "unsupported operating system: ${ID:-unknown}"
tn_require_root

# قفل خارج المستودع يمنع تشغيل منسقين متوازيين دون إنشاء حالة داخل lab قبل create-users.
lock_key="$(printf '%s' "$REPO_ROOT" | cksum | awk '{print $1}')"
lock_dir=/run/technova-lab
[[ ! -L "$lock_dir" ]] || tn_die 'unsafe setup lock directory'
if [[ -e "$lock_dir" ]]; then
    [[ -d "$lock_dir" && "$(stat -c '%u:%g:%a' "$lock_dir")" == 0:0:700 ]] || tn_die 'unsafe setup lock directory metadata'
else
    install -d -o root -g root -m 700 -- "$lock_dir"
fi
lock_file="${lock_dir}/setup-${lock_key}.lock"
[[ ! -L "$lock_file" ]] || tn_die 'unsafe setup lock file'
umask 077
exec 9>"$lock_file"
flock -n 9 || tn_die 'another setup-company run is already active'

# افحص كل المراحل قبل أول تغيير حتى لا يترك نقص ملف لاحق إعداداً جزئياً.
for script in "${scripts[@]}"; do
    path="${SCRIPT_DIR}/${script}"
    [[ -f "$path" && ! -L "$path" ]] || tn_die "required stage is missing or unsafe: ${path}"
done
for script in "${scripts[@]}"; do
    path="${SCRIPT_DIR}/${script}"
    tn_log "running ${script}"
    bash -- "$path"
done

tn_log 'company setup completed'
