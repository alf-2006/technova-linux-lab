#!/usr/bin/env bash
# تحديات TechNova العملية؛ كل البيانات المنشأة هنا تجريبية ولا تُحذف بيانات موجودة مسبقاً.
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/lib/common.sh"
tn_init

readonly NEW_HIRE=tn_newhire
readonly NEW_HIRE_UID=24106
readonly STAFF_GROUP=tn_staff
readonly MARKETING_GROUP=tn_marketing
readonly FINANCE_USER=tn_yasmin_hassan
readonly MARKETING_USER=tn_mariam_mostafa

CHALLENGE_SCRATCH=''
LOST_REFERENCE=''
NEW_HIRE_TEST_FILE=''

# يطبع طريقة الاستخدام. الوسيطات: لا شيء؛ الإرجاع: 0 دائماً.
print_usage() {
    cat <<'USAGE'
Usage: scripts/challenges.sh [all|newhire|confidential|lost-file|finance-backup|disk-usage]

  all             run all five practical challenges (default)
  newhire         create/check tn_newhire and test marketing vs Finance access
  confidential    test targeted allowed and denied confidential access
  lost-file       stage, find, and relocate a synthetic misplaced file
  finance-backup  create and validate a Finance archive, then restore a copy
  disk-usage      print actual sorted directory-usage rankings
  --help          show this help
USAGE
}

# ينظف scratch الذي أنشأه هذا التشغيل فقط؛ لا يحذف ملفات الشركة الموجودة مسبقاً.
# الوسيطات: لا شيء؛ الإرجاع: 0، ويُستدعى تلقائياً عند الخروج.
cleanup_challenge_scratch() {
    if [[ -n $NEW_HIRE_TEST_FILE && -f $NEW_HIRE_TEST_FILE ]]; then
        rm -f -- "$NEW_HIRE_TEST_FILE"
    fi
    if [[ -n $LOST_REFERENCE && -f $LOST_REFERENCE ]]; then
        rm -f -- "$LOST_REFERENCE"
    fi
    if [[ -n $CHALLENGE_SCRATCH && -d $CHALLENGE_SCRATCH ]]; then
        rm -rf -- "$CHALLENGE_SCRATCH"
    fi
    return 0
}
trap cleanup_challenge_scratch EXIT

# يتأكد من وجود أدوات الاختبارات المطلوبة. الوسيطات: أسماء أوامر؛ الإرجاع: 0 أو خروج 1.
require_commands() {
    local command_name
    for command_name in "$@"; do
        command -v "$command_name" >/dev/null 2>&1 || tn_die "Required command is unavailable: $command_name"
    done
}

# يتحقق من مستخدم ومجموعة قبل اختبار runuser. الوسيطات: اسم الهوية؛ الإرجاع: 0 أو خروج 1.
require_identity() {
    local identity=$1
    id "$identity" >/dev/null 2>&1 || tn_die "Required training identity does not exist: $identity"
}

# يتحقق من أن عضوية الموظف الجديد تقتصر على staff وmarketing دون مجموعات إضافية.
# الوسيطات: اسم المستخدم؛ الإرجاع: 0 عند العضوية الصحيحة أو خروج 1 عند المخالفة.
validate_newhire_membership() {
    local identity=$1 group_name
    local -a observed_groups=()
    read -r -a observed_groups <<< "$(id -Gn "$identity")"
    ((${#observed_groups[@]} == 2)) || tn_die "$identity has unexpected supplementary or privileged groups"
    for group_name in "${observed_groups[@]}"; do
        case $group_name in
            "$STAFF_GROUP"|"$MARKETING_GROUP") ;;
            *) tn_die "$identity has forbidden group membership: $group_name" ;;
        esac
    done
}

# ينشئ الموظف الجديد فقط إذا كان UID محجوزاً بأمان، ويرفض أي تصادم.
# الوسيطات: لا شيء؛ الإرجاع: 0 عند إنشاء/تطابق الحساب، و1 عند تصادم أو إعداد غير صحيح.
ensure_newhire() {
    local existing_record existing_uid primary_gid staff_gid

    getent group "$STAFF_GROUP" >/dev/null || tn_die "Required primary group is missing: $STAFF_GROUP"
    getent group "$MARKETING_GROUP" >/dev/null || tn_die "Required department group is missing: $MARKETING_GROUP"
    staff_gid=$(getent group "$STAFF_GROUP" | cut -d: -f3)

    existing_record=$(getent passwd "$NEW_HIRE" || true)
    if [[ -n $existing_record ]]; then
        existing_uid=$(id -u "$NEW_HIRE")
        [[ $existing_uid == "$NEW_HIRE_UID" ]] || tn_die "Username collision: $NEW_HIRE already has UID $existing_uid (expected $NEW_HIRE_UID)"
        primary_gid=$(id -g "$NEW_HIRE")
        [[ $primary_gid == "$staff_gid" ]] || tn_die "Existing $NEW_HIRE has the wrong primary group (expected $STAFF_GROUP)"
        validate_newhire_membership "$NEW_HIRE"
        tn_log "NEW_HIRE_EXISTING=validated username=$NEW_HIRE uid=$NEW_HIRE_UID"
        return 0
    fi

    if getent passwd "$NEW_HIRE_UID" >/dev/null 2>&1; then
        tn_die "UID collision: UID $NEW_HIRE_UID belongs to another account; no account was changed"
    fi
    useradd --uid "$NEW_HIRE_UID" --gid "$STAFF_GROUP" --groups "$MARKETING_GROUP" \
        --shell /usr/sbin/nologin --no-create-home --password '!' "$NEW_HIRE"
    # تحقق بعد useradd، ولا نعيد استخدام حساب أو UID متصادم.
    require_identity "$NEW_HIRE"
    [[ $(id -u "$NEW_HIRE") == "$NEW_HIRE_UID" ]] || tn_die "New hire was not created with fixed UID $NEW_HIRE_UID"
    [[ $(id -g "$NEW_HIRE") == "$staff_gid" ]] || tn_die "New hire primary group is not $STAFF_GROUP"
    validate_newhire_membership "$NEW_HIRE"
    tn_log "NEW_HIRE_CREATED=username=$NEW_HIRE uid=$NEW_HIRE_UID primary=$STAFF_GROUP supplementary=$MARKETING_GROUP"
}

# يعرض البحث باسم الملف وبمحتوى ملفات demo داخل company فقط.
# الوسيطات: لا شيء؛ الإرجاع: 0، أو خروج 1 إذا فشلت أداة البحث نفسها.
challenge_find_grep() {
    local grep_status=0
    tn_log "FIND_TEXT_FILES_ROOT=$COMPANY_ROOT"
    find -- "$COMPANY_ROOT" -xdev -type f -name '*.txt' -print
    tn_log "GREP_DEMO_TEXT_ROOT=$COMPANY_ROOT"
    if grep -RIni --binary-files=without-match --include='*.txt' -- 'demo' "$COMPANY_ROOT"; then
        grep_status=0
    else
        grep_status=$?
    fi
    # grep يعيد 1 عند عدم وجود تطابق، وهذا ليس فشل الأداة في هذا العرض.
    [[ $grep_status == 0 || $grep_status == 1 ]] || tn_die "grep failed with status $grep_status"
    tn_log "FIND_GREP_STATUS=PASS"
}

# ينشئ ملفاً تجريبياً صغيراً للمستخدم الجديد ويفحص الكتابة المسموحة وقراءة Finance الممنوعة.
# الوسيطات: لا شيء؛ الإرجاع: 0 عند نجاح الاختبارين أو خروج 1 عند مخالفة السياسة.
challenge_newhire() {
    local marketing_reports finance_file
    require_commands runuser
    ensure_newhire
    marketing_reports=$COMPANY_ROOT/marketing/reports
    finance_file=$COMPANY_ROOT/finance/confidential/payroll-demo.txt
    [[ -d $marketing_reports ]] || tn_die "Marketing reports directory is missing: $marketing_reports"
    [[ -f $finance_file ]] || tn_die "Finance confidential demo is missing: $finance_file"

    NEW_HIRE_TEST_FILE="$marketing_reports/.challenge-newhire-${EPOCHSECONDS:-0}-$$.txt"
    [[ ! -e $NEW_HIRE_TEST_FILE && ! -L $NEW_HIRE_TEST_FILE ]] \
        || tn_die "Refusing to overwrite pre-existing new-hire test path: $NEW_HIRE_TEST_FILE"
    # shellcheck disable=SC2016
    if runuser -u "$NEW_HIRE" -- sh -c 'set -C; printf "%s\n" "newhire marketing write demo" > "$1"' sh "$NEW_HIRE_TEST_FILE"; then
        tn_log "NEWHIRE_MARKETING_WRITE=PASS path=$NEW_HIRE_TEST_FILE"
    else
        tn_die "New hire could not write the allowed Marketing reports directory"
    fi
    [[ -s $NEW_HIRE_TEST_FILE ]] || tn_die "New hire write did not create expected content"

    if runuser -u "$NEW_HIRE" -- cat -- "$finance_file" >/dev/null 2>&1; then
        tn_die "New hire unexpectedly read Finance confidential data"
    else
        tn_log "NEWHIRE_FINANCE_READ=DENIED_EXPECTED"
    fi
}

# يختبر قراءة confidential المسموحة، والقراءة والكتابة المرفوضتين بهويات تدريبية حقيقية.
# الوسيطات: لا شيء؛ الإرجاع: 0 عند نجاح حالات السماح/الرفض أو خروج 1 عند مخالفة السياسة.
challenge_confidential() {
    local confidential_file=$COMPANY_ROOT/finance/confidential/payroll-demo.txt
    require_commands runuser
    require_identity "$FINANCE_USER"
    require_identity "$MARKETING_USER"
    [[ -f $confidential_file ]] || tn_die "Confidential demo file is missing: $confidential_file"

    tn_log "CONFIDENTIAL_ALLOWED_READ user=$FINANCE_USER"
    runuser -u "$FINANCE_USER" -- cat -- "$confidential_file"
    if runuser -u "$MARKETING_USER" -- cat -- "$confidential_file" >/dev/null 2>&1; then
        tn_die "Unauthorized Marketing identity read Finance confidential data"
    else
        tn_log "CONFIDENTIAL_UNAUTHORIZED_READ=DENIED_EXPECTED user=$MARKETING_USER"
    fi

    # test -w يثبت الرفض دون محاولة تعديل الملف الأصلي؛ لا نستخدم redirection مدمّراً.
    if runuser -u "$MARKETING_USER" -- test -w "$confidential_file"; then
        tn_die "Unauthorized Marketing identity wrote Finance confidential data"
    else
        tn_log "CONFIDENTIAL_UNAUTHORIZED_WRITE=DENIED_EXPECTED user=$MARKETING_USER"
    fi
}

# يضع ملفاً اصطناعياً في shared، يبحث عنه، ثم ينقله إلى Marketing دون استبدال ملف موجود.
# الوسيطات: لا شيء؛ الإرجاع: 0 عند تطابق المحتوى والوضع، أو خروج 1 عند الفشل.
challenge_lost_file() {
    local token misplaced found restored mode_before mode_after
    token="${EPOCHSECONDS:-0}-$$"
    misplaced=$COMPANY_ROOT/shared/lost-file-demo-$token.txt
    restored=$COMPANY_ROOT/marketing/reports/lost-file-demo-$token.txt
    [[ ! -e $misplaced && ! -L $misplaced ]] || tn_die "Unexpected pre-existing staged path: $misplaced"
    [[ ! -e $restored && ! -L $restored ]] || tn_die "Refusing to overwrite existing destination: $restored"

    if ! (set -C; printf '%s\n' "Synthetic lost-file challenge; no confidential data." > "$misplaced"); then
        tn_die "Refusing to overwrite a raced lost-file path: $misplaced"
    fi
    chmod 640 -- "$misplaced"
    LOST_REFERENCE=$(mktemp "$LAB_ROOT/.lost-file-reference.XXXXXX")
    cp --preserve=mode -- "$misplaced" "$LOST_REFERENCE"
    mode_before=$(stat -c '%a' -- "$misplaced")
    tn_log "LOST_FILE_STAGED=$misplaced"
    found=$(find -- "$COMPANY_ROOT" -xdev -type f -name "$(basename -- "$misplaced")" -print -quit)
    [[ $found == "$misplaced" ]] || tn_die "find did not locate the staged misplaced file"
    tn_log "LOST_FILE_FOUND=$found"

    mv -- "$found" "$restored"
    mode_after=$(stat -c '%a' -- "$restored")
    cmp -- "$LOST_REFERENCE" "$restored" || tn_die "Restored lost-file content differs from staged content"
    [[ $mode_before == "$mode_after" ]] || tn_die "Restored lost-file mode changed: $mode_before -> $mode_after"
    tn_log "LOST_FILE_RELOCATED=$restored content=cmp-pass mode=$mode_after"
}

# ينشئ Finance archive عبر السكربت الموثوق، يفحص checksum، ويستعيد نسخة إلى scratch خاص.
# الوسيطات: لا شيء؛ الإرجاع: 0 عند نجاح archive/checksum/cmp أو خروج 1 عند أي فشل.
challenge_finance_backup() {
    local backup_output archive checksum recovery_dir source_demo restored_demo
    require_commands sha256sum tar cmp tail
    backup_output=$("$SCRIPT_DIR/backup-company.sh" --finance)
    printf '%s\n' "$backup_output"
    archive=$(printf '%s\n' "$backup_output" | sed -n 's/.*ARCHIVE_PATH=//p' | tail -n 1)
    [[ -n $archive ]] || tn_die "Finance backup did not report an archive path"
    case $archive in
        "$BACKUP_ROOT"/*) ;;
        *) tn_die "Reported archive is outside BACKUP_ROOT: $archive" ;;
    esac
    [[ -f $archive && ! -L $archive ]] || tn_die "Reported archive is not a regular non-symlink file"
    [[ $(stat -c '%u:%a' -- "$archive") == 0:600 ]] || tn_die "Generated archive is not root-owned mode 600"
    checksum=$archive.sha256
    [[ -f $checksum && ! -L $checksum ]] || tn_die "Archive checksum companion is missing or unsafe"
    [[ $(stat -c '%u:%a' -- "$checksum") == 0:600 ]] || tn_die "Checksum companion is not root-owned mode 600"
    sha256sum --check --status "$checksum"
    tn_log "FINANCE_ARCHIVE_CHECKSUM=PASS archive=$archive"

    CHALLENGE_SCRATCH=$(mktemp -d "$LAB_ROOT/.finance-recovery.XXXXXX")
    chmod 700 -- "$CHALLENGE_SCRATCH"
    recovery_dir=$CHALLENGE_SCRATCH
    tar --extract --gzip --file="$archive" --directory="$recovery_dir" --no-same-owner --no-same-permissions
    source_demo=$recovery_dir/finance/reports/budget-demo.csv
    [[ -f $source_demo && ! -L $source_demo ]] || tn_die "Trusted Finance archive did not restore budget demo"

    # الاستعادة التجريبية إلى اسم جديد داخل scratch؛ الأصل finance/reports/budget-demo.csv لا يُستبدل.
    restored_demo=$recovery_dir/restored-budget-demo.csv
    cp -- "$source_demo" "$restored_demo"
    sha256sum -- "$source_demo" "$restored_demo"
    cmp -- "$COMPANY_ROOT/finance/reports/budget-demo.csv" "$restored_demo"
    tn_log "FINANCE_RESTORE_CMP=PASS restored_copy=$restored_demo original_preserved=$COMPANY_ROOT/finance/reports/budget-demo.csv"
}

# يطبع ترتيباً فعلياً لأحجام مجلدات الشركة والنسخ دون إيقاف du عبر head.
# الوسيطات: لا شيء؛ الإرجاع: 0 عند نجاح du/sort أو خروج 1 عند خطأ النظام.
challenge_disk_usage() {
    tn_log "DU_RANKING_ROOT=$COMPANY_ROOT"
    du -x -h --max-depth=2 -- "$COMPANY_ROOT" | sort -h
    tn_log "DU_BACKUPS_ROOT=$BACKUP_ROOT"
    du -x -h --max-depth=1 -- "$BACKUP_ROOT" | sort -h
}

# يتحقق من البيئة ثم يشغل تحدياً واحداً أو جميع التحديات بالترتيب.
# الوسيطات: all أو اسم تحدٍ واحد؛ الإرجاع: 0 نجاح، 1 خطأ تنفيذ، 2 وسيط غير صحيح.
main() {
    local selected=${1:-all}
    if (($# > 1)); then
        tn_usage_error "Only one challenge may be selected. Use --help."
    fi
    if [[ $selected == --help ]]; then
        print_usage
        return 0
    fi
    case $selected in
        all|newhire|confidential|lost-file|finance-backup|disk-usage) ;;
        *) tn_usage_error "Unknown challenge: $selected. Use --help." ;;
    esac

    tn_require_root
    tn_require_setup
    tn_assert_lab_paths
    require_commands find grep mktemp stat mv cp rm du sort useradd getent id sha256sum tar cmp tail

    case $selected in
        all)
            challenge_find_grep
            challenge_newhire
            challenge_confidential
            challenge_lost_file
            challenge_finance_backup
            challenge_disk_usage
            ;;
        newhire) challenge_newhire ;;
        confidential) challenge_confidential ;;
        lost-file) challenge_lost_file ;;
        finance-backup) challenge_finance_backup ;;
        disk-usage) challenge_disk_usage ;;
    esac
    tn_log "CHALLENGE_RESULT=PASS selected=$selected"
}

main "$@"
