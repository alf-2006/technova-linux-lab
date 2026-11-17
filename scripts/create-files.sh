#!/usr/bin/env bash
# إنشاء هيكل ملفات TechNova الاصطناعي مع الحفاظ على أي عمل موجود.
# الوسائط: --help فقط؛ بلا وسائط ينفّذ الإنشاء الكامل.
# الخروج: 0 عند النجاح، 1 عند خطأ التنفيذ/الأمان، و2 عند وسيط غير مدعوم.
# لا يكتب خارج lab/company ولا يتبع الروابط الرمزية.
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/common.sh"
tn_init

usage() {
    # usage: usage; يطبع واجهة السكربت ولا يغيّر الحالة، وقد يفشل فقط إذا تعذر إخراج النص.
    cat <<'USAGE'
Usage: scripts/create-files.sh [--help]

Create the synthetic TechNova company directory tree and demo files.
Existing regular directories/files are preserved; symlinks are rejected.
The file-operation demonstration is run after the company files are ready.
USAGE
}

require_no_symlink_dir() {
    # usage: require_no_symlink_dir PATH; يتحقق من أن المسار مجلد حقيقي أو ينشئه.
    # exit: 1 عبر tn_die عند وجود رابط رمزي أو نوع غير مناسب أو فشل mkdir.
    local path=$1
    if [[ -L "$path" ]]; then
        tn_die "رفض المسار الرمزي للمجلد: $path"
    fi
    if [[ -e "$path" ]]; then
        [[ -d "$path" ]] || tn_die "المسار موجود لكنه ليس مجلدًا: $path"
        return 0
    fi
    mkdir -- "$path" || tn_die "تعذر إنشاء المجلد: $path"
}

ensure_regular_file() {
    # usage: ensure_regular_file PATH CONTENT; ينشئ ملفًا جديدًا فقط ويحافظ على الملف المنتظم الموجود.
    # exit: 1 عبر tn_die عند رابط رمزي/نوع غير مناسب/فشل الكتابة؛ لا يستبدل ملفًا قائمًا.
    local path=$1
    local content=$2
    if [[ -L "$path" ]]; then
        tn_die "رفض المسار الرمزي للملف: $path"
    fi
    if [[ -e "$path" ]]; then
        [[ -f "$path" ]] || tn_die "المسار موجود لكنه ليس ملفًا منتظمًا: $path"
        tn_log "preserve existing file: $path"
        return 0
    fi

    # noclobber يستخدم إنشاءً حصريًا حتى لا تُستبدل نتيجة سباق بملف آخر.
    if ! (set -o noclobber; umask 0027; printf '%s\n' "$content" > "$path"); then
        tn_die "تعذر إنشاء الملف بأمان: $path"
    fi
    tn_log "created synthetic file: $path"
}

main() {
    # usage: main [--help]; يبني المسارات الثابتة داخل المختبر ثم يشغّل عرض العمليات.
    # exit: 0 نجاح، 1 خطأ بيئة/ملفات، 2 وسيط غير معروف؛ يتطلب root للتعديل.
    if (($# > 1)) || { (($# == 1)) && [[ $1 != --help ]]; }; then
        tn_usage_error "وسيط غير معروف؛ استخدم --help"
    fi
    if (($# == 1)); then
        usage
        return 0
    fi

    tn_require_root
    tn_require_setup
    tn_assert_lab_paths

    local dept
    local dept_root
    local reports_dir
    local confidential_dir

    require_no_symlink_dir "$COMPANY_ROOT"
    for dept in it hr finance marketing; do
        dept_root="$COMPANY_ROOT/$dept"
        reports_dir="$dept_root/reports"
        confidential_dir="$dept_root/confidential"
        require_no_symlink_dir "$dept_root"
        require_no_symlink_dir "$reports_dir"
        require_no_symlink_dir "$confidential_dir"
    done
    require_no_symlink_dir "$COMPANY_ROOT/shared"

    ensure_regular_file "$COMPANY_ROOT/it/readme.txt" \
        'TechNova IT department - synthetic training data.'
    ensure_regular_file "$COMPANY_ROOT/hr/readme.txt" \
        'TechNova HR department - synthetic training data.'
    ensure_regular_file "$COMPANY_ROOT/finance/readme.txt" \
        'TechNova Finance department - synthetic training data.'
    ensure_regular_file "$COMPANY_ROOT/marketing/readme.txt" \
        'TechNova Marketing department - synthetic training data.'

    ensure_regular_file "$COMPANY_ROOT/finance/reports/budget-demo.csv" \
        $'category,amount\nsoftware,12500\ntraining,3200\ntravel,1800'
    ensure_regular_file "$COMPANY_ROOT/finance/confidential/payroll-demo.txt" \
        'SYNTHETIC DEMO ONLY - no real payroll or personal data.'
    ensure_regular_file "$COMPANY_ROOT/hr/confidential/employees-demo.csv" \
        $'employee_id,department,status\nDEMO-001,HR,active\nDEMO-002,HR,training'
    ensure_regular_file "$COMPANY_ROOT/it/reports/inventory-demo.txt" \
        'SYNTHETIC DEMO INVENTORY: laptops=12; monitors=18; status=sample.'
    ensure_regular_file "$COMPANY_ROOT/marketing/reports/campaign-demo.txt" \
        'SYNTHETIC DEMO CAMPAIGN: spring-launch; channel=internal; status=draft.'
    ensure_regular_file "$COMPANY_ROOT/shared/welcome.txt" \
        'Welcome to the TechNova shared area. Synthetic training content only.'

    # العرض جزء من الإعداد الكامل، ويستخدم مساحة مؤقتة خاصة داخل shared.
    "$SCRIPT_DIR/file-operations.sh"
    tn_log "company file layout ready: $COMPANY_ROOT"
}

main "$@"
