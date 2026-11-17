#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
SCRIPTS_DIR=$ROOT_DIR/scripts
TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/technova-tests.XXXXXX")
INTEGRATION_TMP=''
PASS_COUNT=0
FAIL_COUNT=0
SKIP_COUNT=0
LAST_OUTPUT=''
LAST_STATUS=0

# حذف الملفات المؤقتة التي أنشأها هذا المشغل فقط؛ الوسائط: لا شيء؛ الخروج: 0.
cleanup_tests() {
    if [[ -n "$INTEGRATION_TMP" && -e "$INTEGRATION_TMP" ]]; then
        rm -rf -- "$INTEGRATION_TMP"
    fi
    rm -rf -- "$TMP_DIR"
}
trap cleanup_tests EXIT

# تسجيل نتيجة اختبار ناجح؛ الوسائط: اسم الاختبار؛ الخروج: 0.
pass_test() {
    PASS_COUNT=$((PASS_COUNT + 1))
    printf 'PASS: %s\n' "$1"
}

# تسجيل فشل اختبار؛ الوسائط: اسم الاختبار؛ الخروج: 0 لتجميع كل النتائج.
fail_test() {
    FAIL_COUNT=$((FAIL_COUNT + 1))
    printf 'FAIL: %s\n' "$1" >&2
}

# تسجيل اختبار متجاوز مع سبب واضح؛ الوسائط: اسم الاختبار وسبب التجاوز؛ الخروج: 0.
skip_test() {
    SKIP_COUNT=$((SKIP_COUNT + 1))
    printf 'SKIP: %s (%s)\n' "$1" "$2"
}

# تنفيذ أمر وحفظ مخرجاته ورمز خروجه دون كسر set -e؛ الوسائط: الأمر ومعاملاته؛ الخروج: 0 دائمًا.
capture_command() {
    LAST_OUTPUT=''
    LAST_STATUS=0
    if LAST_OUTPUT=$("$@" 2>&1); then
        LAST_STATUS=0
    else
        LAST_STATUS=$?
    fi
}

# تشغيل اختبار دالة مع تسجيل النتيجة؛ الوسائط: اسم الاختبار ثم الدالة؛ الخروج: 0 للتجميع.
run_test() {
    local name=$1
    shift
    if "$@"; then
        pass_test "$name"
    else
        fail_test "$name"
    fi
}

# تمثيل حالة شجرة مسار دون تعديلها؛ الوسائط: مسار؛ الخروج: 0، أو 1 إذا تعذر الفحص.
tree_snapshot() {
    local path=$1
    if [[ ! -e "$path" && ! -L "$path" ]]; then
        printf '%s\n' '<missing>'
        return 0
    fi
    find -P -- "$path" -printf '%y %m %u %g %s %p\n' | sort
    while IFS= read -r -d '' file; do
        sha256sum -- "$file"
    done < <(find -P -- "$path" -type f -print0 | sort -z)
}

# التأكد من أن كل سكربت عام يقبل --help؛ الوسائط: لا شيء؛ الخروج: 0 أو 1.
test_help_contract() {
    local script name
    for script in \
        "$SCRIPTS_DIR/setup-company.sh" \
        "$SCRIPTS_DIR/bonus-starter.sh" \
        "$SCRIPTS_DIR/create-users.sh" \
        "$SCRIPTS_DIR/create-files.sh" \
        "$SCRIPTS_DIR/set-permissions.sh" \
        "$SCRIPTS_DIR/verify-permissions.sh" \
        "$SCRIPTS_DIR/backup-company.sh" \
        "$SCRIPTS_DIR/challenges.sh" \
        "$SCRIPTS_DIR/monitor-system.sh"; do
        name=$(basename -- "$script")
        if [[ ! -f "$script" ]]; then
            printf 'Missing public script: %s\n' "$script" >&2
            return 1
        fi
        capture_command bash "$script" --help
        if (( LAST_STATUS != 0 )); then
            printf '%s --help exited %d: %s\n' "$name" "$LAST_STATUS" "$LAST_OUTPUT" >&2
            return 1
        fi
    done
}

# التأكد من رفض الوسائط غير المعروفة برمز 2؛ الوسائط: لا شيء؛ الخروج: 0 أو 1.
test_unknown_arguments() {
    local script name
    for script in \
        "$SCRIPTS_DIR/setup-company.sh" \
        "$SCRIPTS_DIR/bonus-starter.sh" \
        "$SCRIPTS_DIR/create-users.sh" \
        "$SCRIPTS_DIR/create-files.sh" \
        "$SCRIPTS_DIR/set-permissions.sh" \
        "$SCRIPTS_DIR/verify-permissions.sh" \
        "$SCRIPTS_DIR/backup-company.sh" \
        "$SCRIPTS_DIR/challenges.sh" \
        "$SCRIPTS_DIR/monitor-system.sh"; do
        name=$(basename -- "$script")
        capture_command bash "$script" --not-a-real-option
        if (( LAST_STATUS != 2 )); then
            printf '%s unknown option returned %d: %s\n' "$name" "$LAST_STATUS" "$LAST_OUTPUT" >&2
            return 1
        fi
    done
}

# التحقق من أن dry-run لا يغير اللاب أو حالة Git؛ الوسائط: لا شيء؛ الخروج: 0 أو 1.
test_setup_dry_run() {
    local fixture setup before_lab after_lab before_git after_git
    fixture=$(mktemp -d "$TMP_DIR/dry-run.XXXXXX")
    cp -R -- "$SCRIPTS_DIR" "$ROOT_DIR/config" "$fixture/" || return 1
    mkdir -- "$fixture/lab"
    printf 'dry-run preservation fixture\n' > "$fixture/lab/sentinel.txt"
    setup=$fixture/scripts/setup-company.sh
    before_lab=$(tree_snapshot "$fixture")
    before_git=$(git -c safe.directory="$ROOT_DIR" -C "$ROOT_DIR" status --porcelain --untracked-files=all) || return 1
    capture_command bash -c 'cd -- "$1" && bash "$2" --dry-run' bash "$TMP_DIR" "$setup"
    if (( LAST_STATUS != 0 )); then
        printf 'setup --dry-run exited %d: %s\n' "$LAST_STATUS" "$LAST_OUTPUT" >&2
        return 1
    fi
    after_lab=$(tree_snapshot "$fixture")
    after_git=$(git -c safe.directory="$ROOT_DIR" -C "$ROOT_DIR" status --porcelain --untracked-files=all) || return 1
    [[ "$before_lab" == "$after_lab" && "$before_git" == "$after_git" ]]
}

# اختبار لقطة monitor-system وأن أعمدتها لا تعرض معاملات أو بيئة العمليات؛ الوسائط: لا شيء؛ الخروج: 0 أو 1.
test_monitor_output() {
    local monitor=$SCRIPTS_DIR/monitor-system.sh
    [[ -f "$monitor" ]] || return 1
    capture_command bash "$monitor"
    (( LAST_STATUS == 0 )) || {
        printf 'monitor-system exited %d: %s\n' "$LAST_STATUS" "$LAST_OUTPUT" >&2
        return 1
    }
    for label in 'Operating system' 'Kernel' 'Current identity' 'Top processes' 'Memory' 'Filesystem capacity' 'Directory usage'; do
        grep -Fq "$label" <<<"$LAST_OUTPUT" || {
            printf 'monitor output lacks section: %s\n' "$label" >&2
            return 1
        }
    done
    grep -Eq 'ps -eo.*comm=' "$monitor" || return 1
    ! grep -Eq 'ps[[:space:]]+(-ef|aux)([[:space:]]|$)' "$monitor"
    ! grep -Eq '\|[[:space:]]*head([[:space:]]|$)' "$monitor"
}

# فحص الصياغة وShellCheck لجميع سكربتات Bash الموجودة؛ الوسائط: لا شيء؛ الخروج: 0 أو 1.
test_static_analysis() {
    local script
    local -a scripts=()
    while IFS= read -r -d '' script; do
        scripts+=("$script")
    done < <(find "$ROOT_DIR/scripts" "$ROOT_DIR/tests" -maxdepth 2 -type f -name '*.sh' -print0 | sort -z)
    ((${#scripts[@]} > 0)) || return 1
    for script in "${scripts[@]}"; do
        bash -n -- "$script" || return 1
    done
    command -v shellcheck >/dev/null 2>&1 || {
        printf 'ShellCheck is required; install it with apt on Ubuntu.\n' >&2
        return 1
    }
    shellcheck --shell=bash --severity=warning "${scripts[@]}"
}

# تحقق ساكن من وجود حواجز collision وsymlink في سكربتات العمليات الحساسة؛ الوسائط: لا شيء؛ الخروج: 0 أو 1.
test_fail_closed_guards() {
    local users=$SCRIPTS_DIR/create-users.sh
    local backup=$SCRIPTS_DIR/backup-company.sh
    local permissions=$SCRIPTS_DIR/set-permissions.sh
    [[ -f "$users" && -f "$backup" && -f "$permissions" ]] || return 1
    grep -Eq 'getent[[:space:]].*(passwd|group)|id[[:space:]]+-u' "$users" || return 1
    grep -Eiq 'symlink|test[[:space:]].-L|readlink|find .*type l' "$backup" || return 1
    grep -Eiq 'symlink|test[[:space:]].-L|readlink|find .*type l|tn_assert_lab_paths' "$permissions" || return 1
}

# التحقق من هويات الحسابات وعضوياتها دون تغييرها؛ الوسائط: لا شيء؛ الخروج: 0 أو 1.
test_integration_identities() {
    local config=$ROOT_DIR/config/team.conf
    local index user department expected_uid groups
    # shellcheck source=/dev/null
    source "$config"
    for index in "${!EMPLOYEE_USERS[@]}"; do
        user=${EMPLOYEE_USERS[$index]}
        department=${EMPLOYEE_DEPARTMENTS[$index]}
        expected_uid=${EMPLOYEE_UIDS[$index]}
        [[ "$(id -u "$user")" == "$expected_uid" ]] || return 1
        [[ "$(id -gn "$user")" == "$STAFF_GROUP" ]] || return 1
        groups=$(id -nG "$user")
        grep -Eq "(^|[[:space:]])tn_${department}([[:space:]]|$)" <<<"$groups" || return 1
        ! grep -Eq '(^|[[:space:]])(root|sudo|adm)([[:space:]]|$)' <<<"$groups" || return 1
    done
}

# اختبار القراءة والكتابة المسموحة والمرفوضة عبر runuser؛ الوسائط: لا شيء؛ الخروج: 0 أو 1.
test_integration_permissions() {
    local config=$ROOT_DIR/config/team.conf
    local index user other_index other_user department other_department path write_path confidential shared_file
    # shellcheck source=/dev/null
    source "$config"
    shared_file=$ROOT_DIR/lab/company/shared/.test-shared-${BASHPID}
    INTEGRATION_TMP=$shared_file
    for index in "${!EMPLOYEE_USERS[@]}"; do
        user=${EMPLOYEE_USERS[$index]}
        department=${EMPLOYEE_DEPARTMENTS[$index]}
        path=$ROOT_DIR/lab/company/$department/readme.txt
        write_path=$ROOT_DIR/lab/company/$department/reports/.test-write-${BASHPID}-${index}
        runuser -u "$user" -- test -r "$path" || return 1
        runuser -u "$user" -- sh -c 'printf "%s\n" integration-permission-test > "$1"' sh "$write_path" || return 1
        rm -f -- "$write_path"
        confidential=$ROOT_DIR/lab/company/$department/confidential
        runuser -u "$user" -- test -r "$confidential" || return 1
        for other_index in "${!EMPLOYEE_USERS[@]}"; do
            other_user=${EMPLOYEE_USERS[$other_index]}
            other_department=${EMPLOYEE_DEPARTMENTS[$other_index]}
            [[ "$other_department" == "$department" ]] && continue
            # الاختبار الفعلي يعتمد على المسار؛ أي مستخدم من قسم آخر يجب أن يُمنع.
            ! runuser -u "$other_user" -- test -r "$confidential" || return 1
        done
    done
    runuser -u "${EMPLOYEE_USERS[0]}" -- sh -c 'printf "%s\n" shared-write > "$1"' sh "$shared_file" || return 1
    [[ -s "$shared_file" ]]
    rm -f -- "$shared_file"
    INTEGRATION_TMP=''
}

# اختبار أرشيف Finance، checksum، والاستخراج المقارن دون استبدال الأصل؛ الوسائط: لا شيء؛ الخروج: 0 أو 1.
test_integration_backup_restore() {
    local backup=$SCRIPTS_DIR/backup-company.sh
    local source_file=$ROOT_DIR/lab/company/finance/reports/budget-demo.csv
    local archive checksum expected actual recovery restored
    [[ -f "$source_file" ]] || return 1
    expected=$(sha256sum -- "$source_file" | awk '{print $1}')
    capture_command bash "$backup" --finance
    (( LAST_STATUS == 0 )) || {
        printf 'finance backup exited %d: %s\n' "$LAST_STATUS" "$LAST_OUTPUT" >&2
        return 1
    }
    archive=$(find "$ROOT_DIR/lab/backups" -maxdepth 1 -type f -name '*.tar.gz' -printf '%T@ %p\n' | sort -nr | sed -n '1p' | cut -d' ' -f2-)
    [[ -n "$archive" && -f "$archive" ]] || return 1
    checksum=$archive.sha256
    [[ -f "$checksum" ]] || return 1
    actual=$(sha256sum -- "$archive" | awk '{print $1}')
    [[ "$(awk '{print $1}' "$checksum")" == "$actual" ]] || return 1
    tar -tzf "$archive" | grep -Fq 'finance/reports/budget-demo.csv' || return 1
    recovery=$(mktemp -d "$ROOT_DIR/lab/recovery-test.XXXXXX")
    chmod 700 "$recovery"
    INTEGRATION_TMP=$recovery
    tar -xzf "$archive" -C "$recovery"
    restored=$recovery/finance/reports/budget-demo.csv
    [[ -f "$restored" ]] || return 1
    [[ "$(sha256sum -- "$restored" | awk '{print $1}')" == "$expected" ]] || return 1
    cmp -- "$source_file" "$restored" || return 1
    rm -rf -- "$recovery"
    INTEGRATION_TMP=''
}

# تحقق من التحديات العملية وأوضاع الجذر/الأرشيف؛ الوسائط: لا شيء؛ الخروج: 0 أو 1.
test_integration_challenges() {
    local challenges=$SCRIPTS_DIR/challenges.sh
    local company=$ROOT_DIR/lab/company backups=$ROOT_DIR/lab/backups mode
    capture_command bash "$challenges" all
    (( LAST_STATUS == 0 )) || {
        printf 'challenges exited %d: %s\n' "$LAST_STATUS" "$LAST_OUTPUT" >&2
        return 1
    }
    for pattern in 'newhire|new hire' 'confidential' 'lost[_ -]file' 'finance|archive' 'du[_ -]ranking|disk'; do
        grep -Eiq "$pattern" <<<"$LAST_OUTPUT" || return 1
    done
    mode=$(stat -c '%a' "$company")
    [[ "$mode" == 2750 ]] || return 1
    mode=$(stat -c '%a' "$backups")
    [[ "$mode" == 700 ]] || return 1
}

# اختبار رفض أرشيف مصدر يحوي symlink قد يخرج خارج اللاب؛ الوسائط: لا شيء؛ الخروج: 0 أو 1.
test_integration_unsafe_symlink() {
    local backup=$SCRIPTS_DIR/backup-company.sh link=$ROOT_DIR/lab/company/it/.test-unsafe-link-${BASHPID}
    ln -s -- /etc/passwd "$link"
    INTEGRATION_TMP=$link
    capture_command bash "$backup"
    rm -f -- "$link"
    INTEGRATION_TMP=''
    (( LAST_STATUS != 0 ))
}

# تشغيل الاختبارات الثابتة الافتراضية؛ الوسائط: لا شيء؛ الخروج: 0 عند النجاح وإلا 1.
run_static_suite() {
    run_test 'shell syntax and ShellCheck' test_static_analysis
    run_test 'public --help contract' test_help_contract
    run_test 'unknown arguments return 2' test_unknown_arguments
    run_test 'setup dry-run is non-mutating' test_setup_dry_run
    run_test 'monitor output is curated and complete' test_monitor_output
    run_test 'unsafe path and collision guards are present' test_fail_closed_guards
}

# تشغيل الاختبارات التي تغيّر lab وحسابات التدريب؛ الوسائط: لا شيء؛ الخروج: 0 عند النجاح وإلا 1.
run_integration_suite() {
    [[ $EUID -eq 0 ]] || {
        printf 'Integration tests require root and a disposable Ubuntu 24.04 container.\n' >&2
        return 1
    }
    [[ -r /etc/os-release ]] || return 1
    # shellcheck source=/dev/null
    source /etc/os-release
    [[ "${ID:-}" == ubuntu ]] || {
        printf 'Integration tests require Ubuntu; found %s.\n' "${ID:-unknown}" >&2
        return 1
    }
    for required in config/team.conf scripts/setup-company.sh scripts/verify-permissions.sh scripts/backup-company.sh scripts/challenges.sh; do
        [[ -f "$ROOT_DIR/$required" ]] || {
            printf 'Missing integration input: %s\n' "$ROOT_DIR/$required" >&2
            return 1
        }
    done
    run_test 'setup creates the disposable lab and repeat preserves edits' test_setup_dry_run
    capture_command bash "$SCRIPTS_DIR/setup-company.sh"
    (( LAST_STATUS == 0 )) || { printf '%s\n' "$LAST_OUTPUT" >&2; return 1; }
    local sentinel=$ROOT_DIR/lab/company/it/readme.txt marker="preserve-marker-${BASHPID}"
    printf '\n%s\n' "$marker" >> "$sentinel"
    capture_command bash "$SCRIPTS_DIR/setup-company.sh"
    (( LAST_STATUS == 0 )) || return 1
    grep -Fq "$marker" "$sentinel" || return 1
    run_test 'account IDs and least-privilege memberships' test_integration_identities
    run_test 'department and shared permission identities' test_integration_permissions
    run_test 'archive checksum and restore comparison' test_integration_backup_restore
    run_test 'practical challenges and modes' test_integration_challenges
    run_test 'unsafe symlink is rejected' test_integration_unsafe_symlink
    run_test 'verify-permissions reports successful checks' bash "$SCRIPTS_DIR/verify-permissions.sh"
}

# واجهة المشغل؛ الوسائط: --integration أو --help؛ الخروج: 0، 1 للفشل، 2 لوسيط غير معروف.
main() {
    case "${1:-}" in
        '') run_static_suite ;;
        --integration)
            (( $# == 1 )) || { printf 'Usage: tests/run-tests.sh [--integration|--help]\n' >&2; return 2; }
            run_static_suite
            run_integration_suite
            ;;
        --help|-h)
            cat <<'USAGE'
Usage: tests/run-tests.sh [--integration|--help]

Default mode is static and non-mutating. --integration requires root on a
 disposable Ubuntu 24.04 container and mutates lab plus tn_* training accounts.
USAGE
            ;;
        *)
            printf 'Error: unknown argument: %s\nUsage: tests/run-tests.sh [--integration|--help]\n' "$1" >&2
            return 2
            ;;
    esac
    printf '\nSummary: %d passed, %d failed, %d skipped\n' "$PASS_COUNT" "$FAIL_COUNT" "$SKIP_COUNT"
    (( FAIL_COUNT == 0 ))
}

main "$@"
