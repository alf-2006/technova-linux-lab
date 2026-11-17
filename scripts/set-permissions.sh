#!/usr/bin/env bash
# تطبيق ملكية وصلاحيات أقل امتيازًا على ملفات المختبر المُدارة فقط.
set -Eeuo pipefail

COMMON_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/lib" && pwd)
# shellcheck source=/home/ubuntu/technova-linux-lab/scripts/lib/common.sh
source "$COMMON_DIR/common.sh"

usage() {
    # الاستخدام: usage؛ يطبع طريقة التشغيل، ولا يغيّر نظام الملفات.
    # الخروج: 0 دائمًا، ما لم يفشل printf بسبب الطرف المستدعي.
    cat <<'USAGE'
Usage: set-permissions.sh [--help]

Apply the TechNova least-privilege ownership and modes to lab/company.
Run as root after setup; no argument runs the operation.
USAGE
}

die_usage() {
    # الاستخدام: die_usage MESSAGE؛ يطبع خطأ استخدام وينهي البرنامج بالرمز 2.
    # الأخطاء: MESSAGE مطلوب منطقيًا، ويُرفض أي خيار غير معروف.
    tn_usage_error "$1"
}

reject_symlinks() {
    # الاستخدام: reject_symlinks؛ يفحص المسار المُدار قبل أي chown أو chmod.
    # الخروج: 0 إذا لم توجد روابط رمزية؛ ينهي tn_die بالرمز 1 عند وجود رابط أو خطأ فحص.
    local first_link
    [[ ! -L "$COMPANY_ROOT" ]] || tn_die "رفض: مسار الشركة نفسه رابط رمزي: $COMPANY_ROOT"
    [[ ! -L "$BACKUP_ROOT" ]] || tn_die "رفض: مسار النسخ الاحتياطية نفسه رابط رمزي: $BACKUP_ROOT"
    if ! first_link=$(find -P "$COMPANY_ROOT" -type l -print -quit 2>/dev/null); then
        tn_die "تعذر فحص الروابط الرمزية داخل: $COMPANY_ROOT"
    fi
    [[ -z "$first_link" ]] || tn_die "رفض آمن: الرابط الرمزي موجود داخل المسار المُدار: $first_link"
    if ! first_link=$(find -P "$BACKUP_ROOT" -type l -print -quit 2>/dev/null); then
        tn_die "تعذر فحص الروابط الرمزية داخل: $BACKUP_ROOT"
    fi
    [[ -z "$first_link" ]] || tn_die "رفض آمن: الرابط الرمزي موجود داخل النسخ الاحتياطية: $first_link"
}

require_group() {
    # الاستخدام: require_group GROUP؛ يتحقق من وجود المجموعة المطلوبة قبل تغيير الملكية.
    # الخروج: 0 عند وجود GROUP؛ ينهي tn_die بالرمز 1 إذا لم توجد أو كان الاسم فارغًا.
    local group=${1:?اسم المجموعة مطلوب}
    getent group "$group" >/dev/null || tn_die "المجموعة المطلوبة غير موجودة: $group"
}

apply_metadata() {
    # الاستخدام: apply_metadata PATH GROUP MODE؛ يضبط المالك root والمجموعة والنمط.
    # الخروج: 0 عند نجاح chown/chgrp/chmod؛ ينهي tn_die بالرمز 1 للمسار غير الآمن أو فشل أمر.
    local path=${1:?المسار مطلوب} group=${2:?المجموعة مطلوبة} mode=${3:?النمط مطلوب}
    [[ -e "$path" && ! -L "$path" ]] || tn_die "مسار مُدار غير صالح أو رابط رمزي: $path"
    chown root -- "$path"
    chgrp "$group" -- "$path"
    chmod "$mode" -- "$path"
}

apply_directory_tree() {
    # الاستخدام: apply_directory_tree DEPARTMENT؛ يطبق setgid وصلاحيات المجلدات داخل القسم.
    # الخروج: 0 عند نجاح كل العناصر؛ ينهي tn_die/الأوامر بالرمز 1 عند خطأ.
    local department=${1:?اسم القسم مطلوب}
    local dept_root="$COMPANY_ROOT/$department"
    local group="tn_$department"
    local path
    local -a directories=()

    require_group "$group"
    [[ -d "$dept_root" && ! -L "$dept_root" ]] || tn_die "مجلد القسم غير موجود أو غير آمن: $dept_root"
    # جذر القسم غير قابل للكتابة؛ إنشاء التقارير مسموح داخل reports فقط.
    # هذا يمنع إعادة تسمية confidential أو استبداله من المجلد الأب.
    apply_metadata "$dept_root" "$group" 2750

    mapfile -d '' directories < <(find -P "$dept_root" -mindepth 1 -type d -print0)
    for path in "${directories[@]}"; do
        # confidential وكل ما تحته لا يملك group صلاحية الكتابة؛ يمنع استبدال ملف سري.
        if [[ "$path" == "$dept_root/confidential" || "$path" == "$dept_root/confidential/"* ]]; then
            apply_metadata "$path" "$group" 2750
        else
            apply_metadata "$path" "$group" 2770
        fi
    done

    local -a files=()
    mapfile -d '' files < <(find -P "$dept_root" -type f -print0)
    for path in "${files[@]}"; do
        if [[ "$path" == "$dept_root/confidential/"* ]]; then
            apply_metadata "$path" "$group" 640
        else
            apply_metadata "$path" "$group" 660
        fi
    done
}

preflight_layout() {
    # الاستخدام: preflight_layout؛ يتحقق من كل مجلد مطلوب قبل أي تغيير ملكية أو نمط.
    # الخروج: 0 عند اكتمال البنية؛ ينهي tn_die بالرمز 1 عند نقص أو رابط رمزي.
    local department
    [[ -d "$COMPANY_ROOT/shared" && ! -L "$COMPANY_ROOT/shared" ]] || \
        tn_die "المجلد المشترك غير موجود أو غير آمن: $COMPANY_ROOT/shared"
    for department in "${DEPARTMENTS[@]}"; do
        [[ -d "$COMPANY_ROOT/$department" && ! -L "$COMPANY_ROOT/$department" ]] || \
            tn_die "مجلد القسم غير موجود أو غير آمن: $COMPANY_ROOT/$department"
        [[ -d "$COMPANY_ROOT/$department/reports" && ! -L "$COMPANY_ROOT/$department/reports" ]] || \
            tn_die "مجلد التقارير غير موجود أو غير آمن: $COMPANY_ROOT/$department/reports"
        [[ -d "$COMPANY_ROOT/$department/confidential" && ! -L "$COMPANY_ROOT/$department/confidential" ]] || \
            tn_die "مجلد confidential غير موجود أو غير آمن: $COMPANY_ROOT/$department/confidential"
    done
}

secure_backup_root() {
    # الاستخدام: secure_backup_root؛ يحمي مجلد الأرشيفات الخاص بالمدير root:root 700.
    # الخروج: 0 عند النجاح؛ ينهي tn_die/الأوامر بالرمز 1 عند مسار غير آمن أو فشل.
    [[ -d "$BACKUP_ROOT" && ! -L "$BACKUP_ROOT" ]] || tn_die "مجلد النسخ الاحتياطية غير آمن: $BACKUP_ROOT"
    chown root:root -- "$BACKUP_ROOT"
    chmod 700 -- "$BACKUP_ROOT"
}

apply_shared_tree() {
    # الاستخدام: apply_shared_tree؛ يطبق root:tn_staff وsetgid على المساحة المشتركة.
    # الخروج: 0 عند نجاح كل العناصر؛ ينهي tn_die/الأوامر بالرمز 1 عند خطأ.
    local path
    local -a directories=()
    local -a files=()
    require_group "$STAFF_GROUP"
    [[ -d "$COMPANY_ROOT/shared" && ! -L "$COMPANY_ROOT/shared" ]] || \
        tn_die "المجلد المشترك غير موجود أو غير آمن: $COMPANY_ROOT/shared"

    apply_metadata "$COMPANY_ROOT/shared" "$STAFF_GROUP" 2770
    mapfile -d '' directories < <(find -P "$COMPANY_ROOT/shared" -mindepth 1 -type d -print0)
    for path in "${directories[@]}"; do
        apply_metadata "$path" "$STAFF_GROUP" 2770
    done
    mapfile -d '' files < <(find -P "$COMPANY_ROOT/shared" -type f -print0)
    for path in "${files[@]}"; do
        apply_metadata "$path" "$STAFF_GROUP" 660
    done
}

main() {
    # الاستخدام: main [--help]؛ بلا خيارات يطبّق السياسة على lab/company.
    # الخروج: 0 عند النجاح، 1 عند فشل التهيئة/الأوامر، و2 لخيار غير معروف.
    case "${1-}" in
        --help)
            [[ $# -eq 1 ]] || die_usage "لا يمكن جمع --help مع خيارات أخرى"
            usage
            return 0
            ;;
        '')
            ;;
        *)
            die_usage "خيار غير معروف: $1"
            ;;
    esac

    tn_require_root
    tn_init
    tn_require_setup
    tn_assert_lab_paths
    # لا يبدأ أي تغيير ملكية/صلاحية قبل اكتمال فحص الروابط.
    reject_symlinks

    [[ -f "$REPO_ROOT/config/team.conf" && ! -L "$REPO_ROOT/config/team.conf" ]] || \
        tn_die "ملف إعداد الفريق غير موجود أو رابط رمزي: $REPO_ROOT/config/team.conf"
    # shellcheck source=/home/ubuntu/technova-linux-lab/config/team.conf
    source "$REPO_ROOT/config/team.conf"

    [[ -n "${DEPARTMENTS[*]-}" ]] || tn_die "لم تُعرّف الأقسام في team.conf"
    [[ -n "${STAFF_GROUP-}" ]] || tn_die "لم تُعرّف STAFF_GROUP في team.conf"
    require_group "$STAFF_GROUP"
    preflight_layout
    secure_backup_root
    apply_metadata "$COMPANY_ROOT" "$STAFF_GROUP" 2750

    local department
    for department in "${DEPARTMENTS[@]}"; do
        apply_directory_tree "$department"
    done
    apply_shared_tree
    printf 'Permissions applied safely under %s.\n' "$COMPANY_ROOT"
}

main "$@"
