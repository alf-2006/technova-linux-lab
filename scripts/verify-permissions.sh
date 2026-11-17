#!/usr/bin/env bash
# اختبارات وصول حقيقية بهوية الموظف، لا بقراءة root للملفات.
set -Eeuo pipefail

COMMON_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/lib" && pwd)
# shellcheck source=/home/ubuntu/technova-linux-lab/scripts/lib/common.sh
source "$COMMON_DIR/common.sh"

PASS_COUNT=0
FAIL_COUNT=0
TEMP_FILES=()
declare -A CONFIDENTIAL_FIXTURES=()

usage() {
    # الاستخدام: usage؛ يطبع طريقة التشغيل، ولا يغيّر نظام الملفات.
    # الخروج: 0 عند نجاح الطباعة.
    cat <<'USAGE'
Usage: verify-permissions.sh [--help]

Verify TechNova permissions as the five employee identities with runuser.
Run as root after setup and set-permissions.sh; no argument runs all checks.
USAGE
}

fail_usage() {
    # الاستخدام: fail_usage MESSAGE؛ يطبع خطأ الاستخدام وينهي بالرمز 2.
    # الأخطاء: الخيار غير المعروف أو تركيب --help مع خيار آخر.
    tn_usage_error "$1"
}

reject_symlinks() {
    # الاستخدام: reject_symlinks؛ يرفض الروابط الرمزية قبل إنشاء أي fixture مؤقت.
    # الخروج: 0 بلا روابط؛ ينهي tn_die بالرمز 1 عند وجود رابط أو تعذر الفحص.
    local first_link
    [[ ! -L "$COMPANY_ROOT" ]] || tn_die "رفض: مسار الشركة نفسه رابط رمزي: $COMPANY_ROOT"
    if ! first_link=$(find -P "$COMPANY_ROOT" -type l -print -quit 2>/dev/null); then
        tn_die "تعذر فحص الروابط الرمزية داخل: $COMPANY_ROOT"
    fi
    [[ -z "$first_link" ]] || tn_die "رفض آمن: الرابط الرمزي موجود داخل المسار المُدار: $first_link"
}

cleanup() {
    # الاستخدام: cleanup؛ يستدعى عند الخروج ويحذف فقط الملفات المؤقتة التي أنشأها هذا السكربت.
    # الخروج: لا يغيّر نتيجة الاختبارات ولا يحذف رابطًا رمزيًا.
    local path
    for path in "${TEMP_FILES[@]}"; do
        [[ -n "$path" && -e "$path" && ! -L "$path" ]] && rm -f -- "$path" || true
    done
}

record_pass() {
    # الاستخدام: record_pass LABEL؛ يسجل نجاح assertion واحد ويزيد العداد.
    # الخروج: 0.
    local label=${1:?وصف الاختبار مطلوب}
    PASS_COUNT=$((PASS_COUNT + 1))
    printf 'PASS: %s\n' "$label"
}

record_fail() {
    # الاستخدام: record_fail LABEL [DETAIL]؛ يسجل فشلًا متوقعًا أو نجاحًا غير متوقع.
    # الخروج: 0 للتجميع؛ main يعيد رمزًا غير صفري إذا بقي أي فشل.
    local label=${1:?وصف الاختبار مطلوب}
    local detail=${2-}
    FAIL_COUNT=$((FAIL_COUNT + 1))
    if [[ -n "$detail" ]]; then
        printf 'FAIL: %s (%s)\n' "$label" "$detail"
    else
        printf 'FAIL: %s\n' "$label"
    fi
}

expect_success() {
    # الاستخدام: expect_success LABEL USER COMMAND [ARG...]
    # الخروج: 0 للتجميع؛ يسجل FAIL إذا فشل COMMAND بهوية USER.
    local label=${1:?وصف الاختبار مطلوب} user=${2:?المستخدم مطلوب}
    shift 2
    local output
    if output=$(runuser -u "$user" -- "$@" 2>&1); then
        record_pass "$label"
    else
        record_fail "$label" "unexpected failure: ${output//$'\n'/ }"
    fi
}

expect_failure() {
    # الاستخدام: expect_failure LABEL USER COMMAND [ARG...]
    # الخروج: 0 للتجميع؛ يسجل FAIL إذا نجح COMMAND رغم أن المنع متوقع.
    local label=${1:?وصف الاختبار مطلوب} user=${2:?المستخدم مطلوب}
    shift 2
    local output
    if output=$(runuser -u "$user" -- "$@" 2>&1); then
        record_fail "$label" "unexpected success"
    else
        record_pass "$label"
    fi
}

require_group() {
    # الاستخدام: require_group GROUP؛ يتحقق من وجود مجموعة الاختبار.
    # الخروج: 0 عند وجودها؛ ينهي tn_die بالرمز 1 عند غيابها.
    local group=${1:?اسم المجموعة مطلوب}
    getent group "$group" >/dev/null || tn_die "المجموعة المطلوبة غير موجودة: $group"
}

validate_layout() {
    # الاستخدام: validate_layout؛ يتحقق من مجلدات الأقسام والمجلد المشترك قبل assertions.
    # الخروج: 0 عند اكتمال البنية؛ ينهي tn_die بالرمز 1 عند نقص أو رابط رمزي.
    local department group
    [[ -d "$COMPANY_ROOT/shared" && ! -L "$COMPANY_ROOT/shared" ]] || \
        tn_die "المجلد المشترك غير موجود أو غير آمن: $COMPANY_ROOT/shared"
    [[ -d "$BACKUP_ROOT" && ! -L "$BACKUP_ROOT" ]] || \
        tn_die "مجلد النسخ الاحتياطية غير موجود أو غير آمن: $BACKUP_ROOT"
    for department in "${DEPARTMENTS[@]}"; do
        group="tn_$department"
        require_group "$group"
        [[ -d "$COMPANY_ROOT/$department" && ! -L "$COMPANY_ROOT/$department" ]] || \
            tn_die "مجلد القسم غير موجود أو غير آمن: $COMPANY_ROOT/$department"
        [[ -d "$COMPANY_ROOT/$department/reports" && ! -L "$COMPANY_ROOT/$department/reports" ]] || \
            tn_die "مجلد التقارير غير موجود أو غير آمن: $COMPANY_ROOT/$department/reports"
        [[ -d "$COMPANY_ROOT/$department/confidential" && ! -L "$COMPANY_ROOT/$department/confidential" ]] || \
            tn_die "مجلد confidential غير موجود أو غير آمن: $COMPANY_ROOT/$department/confidential"
    done
}

create_confidential_fixture() {
    # الاستخدام: create_confidential_fixture DEPARTMENT؛ ينشئ ملفًا root-owned مؤقتًا بصلاحية 640.
    # الخروج: 0 ويضيف المسار إلى cleanup؛ ينهي tn_die بالرمز 1 عند فشل الإنشاء.
    local department=${1:?اسم القسم مطلوب}
    local group="tn_$department"
    local directory="$COMPANY_ROOT/$department/confidential"
    local fixture
    fixture=$(mktemp --tmpdir="$directory" ".tn-permissions-${department}.XXXXXX") || \
        tn_die "تعذر إنشاء fixture سري مؤقت: $directory"
    TEMP_FILES+=("$fixture")
    printf 'synthetic confidential verification fixture for %s\n' "$department" >"$fixture"
    chown root -- "$fixture"
    chgrp "$group" -- "$fixture"
    chmod 640 -- "$fixture"
    CONFIDENTIAL_FIXTURES["$department"]="$fixture"
}

create_all_confidential_fixtures() {
    # الاستخدام: create_all_confidential_fixtures؛ ينشئ fixture مؤقتًا لكل قسم لاختبار القراءة والمنع.
    # الخروج: 0 عند نجاح كل الإنشاءات؛ ينهي tn_die بالرمز 1 عند فشل أي منها.
    local department
    for department in "${DEPARTMENTS[@]}"; do
        create_confidential_fixture "$department"
    done
}

check_user_exists() {
    # الاستخدام: check_user_exists USER؛ يتحقق من أن runuser يستطيع حل الحساب المطلوب.
    # الخروج: 0 عند وجود الحساب؛ ينهي tn_die بالرمز 1 عند غيابه.
    local user=${1:?اسم المستخدم مطلوب}
    getent passwd "$user" >/dev/null || tn_die "حساب الموظف غير موجود: $user"
}

check_department_access() {
    # الاستخدام: check_department_access USER DEPARTMENT؛ يختبر read/write/execute للقسم الخاص.
    # الخروج: 0 للتجميع؛ يسجل كل assertion، وتظهر النتيجة النهائية في main.
    local user=${1:?المستخدم مطلوب} department=${2:?القسم مطلوب}
    local dept_root="$COMPANY_ROOT/$department"
    local reports="$dept_root/reports"
    local group="tn_$department"
    local write_path="$reports/.tn-permissions-${user}-${BASHPID}-${RANDOM}"
    local actual_group

    expect_success "$user own department readable" "$user" test -r "$dept_root"
    expect_success "$user own department searchable" "$user" test -x "$dept_root"
    expect_success "$user own reports writable" "$user" test -w "$reports"

    if runuser -u "$user" -- sh -c 'printf "%s\n" "$1" >"$2"' sh "$user write test" "$write_path" >/dev/null 2>&1; then
        record_pass "$user can create a report test file"
        TEMP_FILES+=("$write_path")
        actual_group=$(stat -c '%G' -- "$write_path")
        if [[ "$actual_group" == "$group" ]]; then
            record_pass "$user report file inherits $group via setgid"
        else
            record_fail "$user report file inherits $group via setgid" "actual group: $actual_group"
        fi
    else
        record_fail "$user can create a report test file" "unexpected failure"
    fi
}

check_other_department_denied() {
    # الاستخدام: check_other_department_denied USER DEPARTMENT؛ يثبت منع قراءة أقسام غير مملوكة.
    # الخروج: 0 للتجميع؛ يسجل FAIL عند أي نجاح غير متوقع.
    local user=${1:?المستخدم مطلوب} other=${2:?القسم الآخر مطلوب}
    local target="$COMPANY_ROOT/$other"
    expect_failure "$user denied other department $other" "$user" ls -la "$target"
}

check_confidential_access() {
    # الاستخدام: check_confidential_access USER OWN_DEPARTMENT؛ يختبر القراءة المسموحة والكتابة/الحذف الممنوعين.
    # الخروج: 0 للتجميع؛ يسجل كل نتيجة، بما فيها نجاح غير متوقع لمحاولة التعديل.
    local user=${1:?المستخدم مطلوب} department=${2:?القسم مطلوب}
    local fixture=${CONFIDENTIAL_FIXTURES["$department"]}
    local replacement="$COMPANY_ROOT/$department/confidential/.tn-replacement-${user}-${BASHPID}-${RANDOM}"

    expect_success "$user reads own confidential file" "$user" cat "$fixture"
    expect_failure "$user cannot write own confidential file" "$user" sh -c 'printf blocked >"$1"' sh "$fixture"
    expect_failure "$user cannot delete own confidential file" "$user" rm -f -- "$fixture"
    # هذا المسار يختبر أيضًا أن عدم قابلية الكتابة في confidential يمنع إنشاء بديل.
    expect_failure "$user cannot create replacement in confidential" "$user" sh -c 'printf replacement >"$1"' sh "$replacement"
    expect_failure "$user cannot replace confidential directory through its parent" "$user" test -w "$COMPANY_ROOT/$department"
}

check_other_confidential_denied() {
    # الاستخدام: check_other_confidential_denied USER DEPARTMENT؛ يختبر منع قراءة السرية خارج القسم.
    # الخروج: 0 للتجميع؛ يسجل FAIL عند نجاح القراءة غير المصرح بها.
    local user=${1:?المستخدم مطلوب} other=${2:?القسم الآخر مطلوب}
    local fixture=${CONFIDENTIAL_FIXTURES["$other"]}
    expect_failure "$user denied confidential file in $other" "$user" cat "$fixture"
}

check_shared_access() {
    # الاستخدام: check_shared_access USER؛ يختبر إنشاء/قراءة ملف مشترك والتحقق من group inheritance.
    # الخروج: 0 للتجميع؛ يسجل FAIL إذا تعذر الإنشاء أو لم تكن المجموعة tn_staff.
    local user=${1:?المستخدم مطلوب}
    local shared_path="$COMPANY_ROOT/shared/.tn-permissions-${user}-${BASHPID}-${RANDOM}"
    local actual_group

    if runuser -u "$user" -- sh -c 'printf "%s\n" "$1" >"$2"' sh "$user shared write test" "$shared_path" >/dev/null 2>&1; then
        record_pass "$user can create a shared test file"
        TEMP_FILES+=("$shared_path")
        expect_success "$user can read the shared test file" "$user" cat "$shared_path"
        actual_group=$(stat -c '%G' -- "$shared_path")
        if [[ "$actual_group" == "$STAFF_GROUP" ]]; then
            record_pass "$user shared file inherits $STAFF_GROUP via setgid"
        else
            record_fail "$user shared file inherits $STAFF_GROUP via setgid" "actual group: $actual_group"
        fi
    else
        record_fail "$user can create a shared test file" "unexpected failure"
    fi
}

check_private_backup_denied() {
    # الاستخدام: check_private_backup_denied USER؛ يثبت أن الموظف لا يستطيع استعراض مجلد/أرشيف النسخ الخاص.
    # الخروج: 0 للتجميع؛ يسجل FAIL إذا نجح ls بهوية الموظف.
    local user=${1:?المستخدم مطلوب}
    expect_failure "$user denied private backup listing" "$user" ls -la "$BACKUP_ROOT"
}

check_cross_department_confidential() {
    # الاستخدام: check_cross_department_confidential USER OWN_DEPARTMENT؛ يفحص أسرار الأقسام الثلاثة الأخرى.
    # الخروج: 0 للتجميع؛ يسجل نتيجة لكل قسم آخر.
    local user=${1:?المستخدم مطلوب} own=${2:?القسم الحالي مطلوب} other
    for other in "${DEPARTMENTS[@]}"; do
        [[ "$other" == "$own" ]] || check_other_confidential_denied "$user" "$other"
    done
}

main() {
    # الاستخدام: main [--help]؛ بلا خيارات يشغّل مصفوفة الاختبارات الكاملة.
    # الخروج: 0 إذا نجحت كل assertions، و1 إذا كان FAIL_COUNT أكبر من صفر، و2 لخيار غير معروف.
    case "${1-}" in
        --help)
            [[ $# -eq 1 ]] || fail_usage "لا يمكن جمع --help مع خيارات أخرى"
            usage
            return 0
            ;;
        '')
            ;;
        *)
            fail_usage "خيار غير معروف: $1"
            ;;
    esac

    tn_require_root
    tn_init
    tn_require_setup
    tn_assert_lab_paths
    reject_symlinks
    [[ -f "$REPO_ROOT/config/team.conf" && ! -L "$REPO_ROOT/config/team.conf" ]] || \
        tn_die "ملف إعداد الفريق غير موجود أو رابط رمزي: $REPO_ROOT/config/team.conf"
    # shellcheck source=/home/ubuntu/technova-linux-lab/config/team.conf
    source "$REPO_ROOT/config/team.conf"
    [[ -n "${DEPARTMENTS[*]-}" ]] || tn_die "لم تُعرّف الأقسام في team.conf"
    [[ -n "${STAFF_GROUP-}" ]] || tn_die "لم تُعرّف STAFF_GROUP في team.conf"
    command -v runuser >/dev/null 2>&1 || tn_die "الأداة المطلوبة غير موجودة: runuser"
    require_group "$STAFF_GROUP"
    validate_layout
    trap cleanup EXIT
    create_all_confidential_fixtures

    local i user department other
    for i in "${!EMPLOYEE_USERS[@]}"; do
        user=${EMPLOYEE_USERS[$i]}
        department=${EMPLOYEE_DEPARTMENTS[$i]}
        check_user_exists "$user"
        check_department_access "$user" "$department"
        for other in "${DEPARTMENTS[@]}"; do
            [[ "$other" == "$department" ]] || check_other_department_denied "$user" "$other"
        done
        check_confidential_access "$user" "$department"
        check_cross_department_confidential "$user" "$department"
        check_shared_access "$user"
        check_private_backup_denied "$user"
    done

    printf 'Permission verification complete: PASS=%d FAIL=%d TOTAL=%d\n' \
        "$PASS_COUNT" "$FAIL_COUNT" "$((PASS_COUNT + FAIL_COUNT))"
    if (( FAIL_COUNT > 0 )); then
        return 1
    fi
}

main "$@"
