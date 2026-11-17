#!/usr/bin/env bash
# عرض عمليات الملفات على ملفات مؤقتة أنشأها هذا التشغيل فقط.
# الوسائط: --help فقط؛ بلا وسائط ينفّذ copy/move/rename/delete.
# الخروج: 0 عند النجاح، 1 عند خطأ التنفيذ/الأمان، و2 عند وسيط غير مدعوم.
# جميع المسارات ثابتة تحت lab/company/shared/file-operations-demo.
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/common.sh"
tn_init

usage() {
    # usage: usage; يطبع واجهة السكربت ولا يغيّر الحالة.
    cat <<'USAGE'
Usage: scripts/file-operations.sh [--help]

Demonstrate cp, mv (rename and relocation), and rm using private scratch files.
Only files created by this invocation are removed; existing files are preserved.
USAGE
}

require_real_dir() {
    # usage: require_real_dir PATH; يتحقق من مجلد حقيقي ولا يتبع رابطًا رمزيًا.
    # exit: 1 عبر tn_die عند وجود رابط/نوع غير مناسب أو فشل إنشاء المجلد.
    local path=$1
    if [[ -L "$path" ]]; then
        tn_die "رفض المسار الرمزي للمجلد: $path"
    fi
    if [[ -e "$path" ]]; then
        [[ -d "$path" ]] || tn_die "المسار موجود لكنه ليس مجلدًا: $path"
        return 0
    fi
    mkdir -- "$path" || tn_die "تعذر إنشاء مجلد العمليات: $path"
}

remove_owned_file() {
    # usage: remove_owned_file PATH; يحذف ملفًا منتظمًا متتبعًا أنشأه هذا التشغيل فقط.
    # exit: 0 إذا لم يعد موجودًا، و1 عبر tn_die إذا ظهر رابط أو نوع غير آمن.
    local path=$1
    [[ -e "$path" || -L "$path" ]] || return 0
    [[ ! -L "$path" ]] || tn_die "رفض حذف رابط رمزي: $path"
    [[ -f "$path" ]] || tn_die "رفض حذف نوع غير منتظم: $path"
    rm -- "$path" || tn_die "تعذر حذف الملف المؤقت: $path"
}

main() {
    # usage: main [--help]; ينفذ العمليات الفعلية على scratch خاص ثم ينظفه.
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

    local shared_root="$COMPANY_ROOT/shared"
    local demo_root="$shared_root/file-operations-demo"
    local scratch=''
    local source_file=''
    local copy_file=''
    local renamed_file=''
    local relocated_file=''

    require_real_dir "$shared_root"
    require_real_dir "$demo_root"

    # cleanup لا يعرف إلا المسارات التي عيّنها mktemp في هذا التشغيل، ويرفض الروابط.
    cleanup() {
        # usage: cleanup؛ دالة trap داخلية تنظف artefacts المملوكة لهذا التشغيل فقط.
        # exit: لا تغيّر رمز الخروج؛ تسجل خطأً إن منع الأمان إزالة artefact.
        local cleanup_status=0
        if [[ -n "$relocated_file" && ( -e "$relocated_file" || -L "$relocated_file" ) ]]; then
            if [[ -L "$relocated_file" ]]; then
                printf 'ERROR: refusing to remove symlink during cleanup: %s\n' "$relocated_file" >&2
                cleanup_status=1
            elif [[ -f "$relocated_file" ]]; then
                rm -- "$relocated_file" || cleanup_status=1
            else
                printf 'ERROR: refusing to remove unexpected cleanup path: %s\n' "$relocated_file" >&2
                cleanup_status=1
            fi
        fi
        if [[ -n "$scratch" && -d "$scratch" && ! -L "$scratch" ]]; then
            # احذف الملفات ذات الأسماء المعروفة ثم المجلد الفارغ؛ لا نستخدم rm عوديًا.
            local scratch_file
            for scratch_file in "$source_file" "$copy_file" "$renamed_file"; do
                if [[ -L "$scratch_file" ]]; then
                    printf 'ERROR: refusing to remove symlink during cleanup: %s\n' "$scratch_file" >&2
                    cleanup_status=1
                elif [[ -e "$scratch_file" && -f "$scratch_file" ]]; then
                    rm -- "$scratch_file" || cleanup_status=1
                elif [[ -e "$scratch_file" ]]; then
                    printf 'ERROR: refusing to remove unexpected cleanup path: %s\n' "$scratch_file" >&2
                    cleanup_status=1
                fi
            done
            rmdir -- "$scratch" 2>/dev/null || cleanup_status=1
        elif [[ -n "$scratch" && -L "$scratch" ]]; then
            printf 'ERROR: refusing to remove symlink scratch: %s\n' "$scratch" >&2
            cleanup_status=1
        fi
        if ((cleanup_status != 0)); then
            printf 'ERROR: temporary cleanup was incomplete\n' >&2
        fi
    }
    trap cleanup EXIT

    scratch=$(mktemp -d "$demo_root/.scratch.XXXXXX") || tn_die "تعذر إنشاء scratch خاص"
    chmod 700 -- "$scratch" || tn_die "تعذر حماية scratch بصلاحية 700"
    source_file="$scratch/source.txt"
    copy_file="$scratch/copied.txt"
    renamed_file="$scratch/renamed.txt"
    # mktemp ينشئ الهدف بنفسه؛ لذلك mv لا يمكنه الكتابة فوق ملف سابق غير مملوك لهذا التشغيل.
    relocated_file=$(mktemp "$demo_root/.relocated.XXXXXX") || tn_die "تعذر حجز مسار النقل"
    chmod 600 -- "$relocated_file" || tn_die "تعذر حماية ملف النقل المؤقت"

    (set -o noclobber; umask 0077; printf '%s\n' 'Synthetic file-operations scratch.' > "$source_file") \
        || tn_die "تعذر إنشاء مصدر العمليات"
    tn_log "copy: $source_file -> $copy_file"
    cp -- "$source_file" "$copy_file" || tn_die "فشلت عملية cp"

    tn_log "rename: $copy_file -> $renamed_file"
    mv -- "$copy_file" "$renamed_file" || tn_die "فشلت عملية rename"

    tn_log "relocate: $renamed_file -> $relocated_file"
    mv -- "$renamed_file" "$relocated_file" || tn_die "فشلت عملية relocation"

    # rm يطال فقط الملف الذي حجزه mktemp في هذا التشغيل.
    tn_log "delete: $relocated_file"
    remove_owned_file "$relocated_file"
    relocated_file=''
    remove_owned_file "$source_file"
    tn_log "file operations completed; private scratch will be removed"
    cleanup
    trap - EXIT
}

main "$@"
