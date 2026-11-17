#!/usr/bin/env bash
set -Eeuo pipefail

# عرض تعليمات السكربت؛ الوسائط: لا شيء؛ الخروج: 0، أو 1 عند خطأ الكتابة.
monitor_usage() {
    cat <<'USAGE'
Usage: scripts/monitor-system.sh [--help]

Print a curated, read-only snapshot of this host/container. Login-session output
may be empty in a container. Process output intentionally contains command names
only, not arguments or environment variables.
USAGE
}

# طباعة عنوان قسم؛ الوسائط: نص العنوان؛ الخروج: 0، أو 1 إذا تعذر الإخراج.
monitor_section() {
    printf '\n=== %s ===\n' "$1"
}

# تنفيذ أمر عرض مع رسالة بديلة عند غياب الأداة أو فشلها؛ الوسائط: الأمر ومعاملاته؛ الخروج: 0 دائمًا بعد العرض.
monitor_optional() {
    local label=$1
    shift
    monitor_section "$label"
    if command -v "$1" >/dev/null 2>&1; then
        local status=0
        "$@" 2>&1 || status=$?
        if (( status != 0 )); then
            printf '[unavailable: command exited %d]\n' "$status"
        fi
    else
        printf '[unavailable: %s is not installed]\n' "$1"
    fi
}

# تنفيذ لقطة المراقبة الكاملة؛ الوسائط: لا شيء؛ الخروج: 0، أو 1 عند خطأ إعداد المسار.
monitor_main() {
    local script_dir repo_root du_target
    script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
    repo_root=$(cd -- "$script_dir/.." && pwd)

    monitor_section 'Operating system'
    if [[ -r /etc/os-release ]]; then
        # لا نُحمّل الملف؛ القراءة المباشرة تمنع تفعيل أي محتوى غير موثوق.
        cat -- /etc/os-release
    else
        printf '[unavailable: /etc/os-release is not readable]\n'
    fi

    monitor_section 'Kernel'
    uname -a

    monitor_section 'Current identity'
    id

    monitor_optional 'Logged-in sessions (may be empty in containers)' who
    monitor_optional 'Session summary (may be empty in containers)' w

    monitor_section 'Top processes by CPU (curated columns; command name only)'
    if command -v ps >/dev/null 2>&1; then
        # sed يقرأ كامل الأنبوب، لذلك لا يحدث كسر SIGPIPE مع pipefail.
        ps -eo pid=,ppid=,user=,stat=,%cpu=,%mem=,comm= --sort=-%cpu 2>&1 | sed -n '1,11p'
    else
        printf '[unavailable: ps is not installed]\n'
    fi

    monitor_optional 'Memory' free -h
    monitor_optional 'Filesystem capacity for the repository' df -h -- "$repo_root"

    if [[ -d "$repo_root/lab" && ! -L "$repo_root/lab" ]]; then
        du_target=$repo_root/lab
    else
        du_target=$repo_root
    fi
    monitor_section "Directory usage sorted by size: $du_target"
    if command -v du >/dev/null 2>&1; then
        local du_status=0
        du -h --max-depth=1 -- "$du_target" 2>&1 | sort -h || du_status=$?
        if (( du_status != 0 )); then
            printf '[partial directory usage: protected lab data requires root; exited %d]\n' "$du_status"
        fi
    else
        printf '[unavailable: du is not installed]\n'
    fi

    monitor_section 'Container limitations'
    printf '%s\n' 'who/w can be empty because a container may not populate utmp sessions.'
    printf '%s\n' 'ps reports processes visible in this container, not necessarily the host.'
    printf '%s\n' 'df measures filesystem capacity while du measures selected directory usage.'
}

# تحليل الوسائط وتشغيل الواجهة العامة؛ الوسائط: --help فقط؛ الخروج: 0 للنجاح، 2 للوسيط غير المعروف.
monitor_cli() {
    if (( $# > 1 )); then
        printf 'Error: expected no arguments or --help.\n' >&2
        return 2
    fi
    if (( $# == 1 )); then
        case $1 in
            --help|-h) monitor_usage; return 0 ;;
            *) printf 'Error: unknown argument: %s\n' "$1" >&2; return 2 ;;
        esac
    fi
    monitor_main
}

monitor_cli "$@"
