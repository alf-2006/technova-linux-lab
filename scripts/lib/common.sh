#!/usr/bin/env bash
# مكتبة TechNova المشتركة: لا تغيّر نظام الملفات عند تحميلها.
# تُحمّل من سكربتات المشروع باستخدام مسار BASH_SOURCE لا مسار العمل الحالي.

# إعادة التحميل آمنة: لا نعيد تعريف المتغيرات readonly بقيمة مختلفة.
if [[ -z "${TN_COMMON_LOADED:-}" ]]; then
    TN_COMMON_LOADED=1

    # احسب الجذر الحقيقي للمستودع حتى لا تتبع أدوات اللاب رابطاً رمزياً.
    _tn_common_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
    _tn_repo_root="$(cd -- "${_tn_common_dir}/../.." && pwd -P)"
    readonly REPO_ROOT="${_tn_repo_root}"
    readonly LAB_ROOT="${REPO_ROOT}/lab"
    readonly COMPANY_ROOT="${LAB_ROOT}/company"
    readonly BACKUP_ROOT="${LAB_ROOT}/backups"
    unset _tn_common_dir _tn_repo_root
fi

# tn_log MESSAGE
# يطبع رسالة معلومات إلى stderr. لا يغيّر الحالة ولا يفشل بسبب محتوى الرسالة.
tn_log() {
    printf '[INFO] %s\n' "$*" >&2
}

# tn_die MESSAGE
# يطبع خطأ إلى stderr ثم ينهي العملية بكود 1.
tn_die() {
    printf '[ERROR] %s\n' "$*" >&2
    exit 1
}

# tn_usage_error MESSAGE
# يطبع خطأ استخدام ثم ينهي العملية بكود 2.
tn_usage_error() {
    printf '[USAGE ERROR] %s\n' "$*" >&2
    exit 2
}

# tn_require_root
# يتطلب EUID=0؛ ينهي العملية بكود 1 عند التشغيل كمستخدم غير root.
tn_require_root() {
    [[ "${EUID}" -eq 0 ]] || tn_die 'root privileges are required for this operation'
}

# tn_path_is_safe_dir TARGET LABEL
# يفحص أن TARGET مكوّن ثابت داخل REPO_ROOT، وأن كل مكوّن موجود ليس رابطاً رمزياً.
# ينهي العملية بكود 1 عند وجود رابط أو مكوّن غير آمن أو مسار خارج المستودع.
tn_path_is_safe_dir() {
    local target=${1:?target path is required} label=${2:-path}
    local repo_prefix="${REPO_ROOT}/"
    local current component rest

    [[ "$target" == "${repo_prefix}"* ]] || tn_die "${label} is outside repository: ${target}"
    [[ "$target" != *$'\n'* && "$target" != *$'\r'* ]] || tn_die "${label} contains a newline"
    [[ "$target" != *'/../'* && "$target" != ../* && "$target" != *'/..' && "$target" != .. ]] || tn_die "unsafe parent traversal in ${label}"

    # افحص المكونات الموجودة فقط؛ المكونات غير الموجودة ستُنشأ لاحقاً بعد هذا الفحص.
    current=/
    rest="${target#/}"
    while [[ -n "$rest" ]]; do
        component=${rest%%/*}
        if [[ "$rest" == */* ]]; then
            rest=${rest#*/}
        else
            rest=
        fi
        [[ -n "$component" && "$component" != . && "$component" != .. ]] || continue
        current="${current%/}/${component}"
        [[ ! -L "$current" ]] || tn_die "${label} contains a symbolic link: ${current}"
        if [[ -e "$current" ]]; then
            [[ -d "$current" ]] || tn_die "${label} component is not a directory: ${current}"
        else
            # بعد أول مكوّن غير موجود لا توجد مكونات لاحقة موجودة يمكن الوثوق بها.
            break
        fi
    done
}

# tn_assert_lab_paths
# يفحص LAB_ROOT وCOMPANY_ROOT وBACKUP_ROOT ضد الروابط والمسارات خارج المستودع.
# لا ينشئ أي مسار؛ ينهي العملية بكود 1 عند فشل الفحص.
tn_assert_lab_paths() {
    tn_path_is_safe_dir "$LAB_ROOT" LAB_ROOT
    tn_path_is_safe_dir "$COMPANY_ROOT" COMPANY_ROOT
    tn_path_is_safe_dir "$BACKUP_ROOT" BACKUP_ROOT
}

# tn_init
# يهيئ المسارات الثابتة (المعرّفة عند تحميل المكتبة) ويفحص سلامتها.
# لا ينشئ ملفات أو مجلدات؛ ينهي العملية بكود 1 إذا كان المسار غير آمن.
tn_init() {
    tn_assert_lab_paths
}

# tn_require_setup
# يتطلب marker صالحاً ومجلدات lab/company وlab/backups الموجودة.
# يتحقق من أن marker ملف عادي root:root بصلاحية 600، ثم ينهي بكود 1 عند الفشل.
tn_require_setup() {
    tn_assert_lab_paths
    local marker="${LAB_ROOT}/.technova-lab"
    [[ -f "$marker" && ! -L "$marker" ]] || tn_die "lab marker is missing: ${marker}"
    [[ "$(stat -c '%U:%G %a' -- "$marker" 2>/dev/null)" == 'root:root 600' ]] || \
        tn_die "lab marker has unsafe ownership or mode: ${marker}"
    [[ -d "$LAB_ROOT" && -d "$COMPANY_ROOT" && -d "$BACKUP_ROOT" ]] || \
        tn_die 'lab directories are incomplete'
}
