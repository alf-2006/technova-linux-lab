#!/usr/bin/env bash
# النسخ الاحتياطي الخاص بـ TechNova؛ لا يلمس بيانات الشركة ولا يستبدل أرشيفاً قائماً.
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# tn_init يعرّف REPO_ROOT وLAB_ROOT وCOMPANY_ROOT وBACKUP_ROOT من المكتبة المشتركة.
# shellcheck source=/dev/null
source "$SCRIPT_DIR/lib/common.sh"
tn_init
BACKUP_ARCHIVE_PATH=''

# يطبع طريقة الاستخدام. الوسيطات: لا شيء؛ الإرجاع: 0 دائماً.
print_usage() {
    cat <<'USAGE'
Usage: scripts/backup-company.sh [--finance]

Create a private, compressed, timestamped archive outside lab/company.
  (no option)  archive the complete lab/company tree
  --finance    archive only lab/company/finance
  --help       show this help
USAGE
}

# يرفض أي رابط رمزي داخل المصدر حتى لا يخرج tar من شجرة الشركة.
# الوسيطات: مسار المصدر؛ الإرجاع: 0 إن لم يوجد رابط، و1 عند الخطأ ثم tn_die.
assert_no_source_symlinks() {
    local source_dir=$1
    local link_path
    if [[ -L $source_dir ]]; then
        tn_die "Source directory is a symbolic link: $source_dir"
    fi
    while IFS= read -r -d '' link_path; do
        tn_die "Refusing source tree containing symbolic link: $link_path"
    done < <(find -- "$source_dir" -xdev -type l -print0)
}

# ينشئ أرشيفاً جديداً ورفيق checksum ثم يفحص كليهما.
# الوسيطات: اسم النطاق (company أو finance)، وجذر tar، وعضو tar.
# الإرجاع: يضع المسار المطلق في BACKUP_ARCHIVE_PATH؛ الأخطاء غير القابلة للاسترداد تخرج 1.
create_archive() {
    local scope=$1
    local tar_root=$2
    local tar_member=$3
    local stamp archive checksum

    stamp=$(date +%Y%m%d-%H%M%S)
    # mktemp يمنح اسماً حصرياً؛ لذلك لا يحدث overwrite حتى لو تساوى timestamp.
    archive=$(mktemp --tmpdir="$BACKUP_ROOT" "${scope}-${stamp}-XXXXXX.tar.gz")
    checksum="${archive}.sha256"
    chmod 600 -- "$archive"
    chown root:root -- "$archive"

    # احذف الملفات المؤقتة فقط إذا فشل الإنشاء قبل التسليم.
    cleanup_partial() {
        rm -f -- "$archive" "$checksum"
    }
    trap cleanup_partial RETURN

    tar --create --gzip --file="$archive" --directory="$tar_root" -- "$tar_member"
    # -t هو تحقق مستقل من قابلية قراءة gzip وبيانات tar.
    tar --list --gzip --file="$archive" >/dev/null
    sha256sum -- "$archive" > "$checksum"
    chmod 600 -- "$checksum"
    chown root:root -- "$checksum"
    sha256sum --check --status "$checksum"

    trap - RETURN
    BACKUP_ARCHIVE_PATH=$archive
    tn_log "ARCHIVE_PATH=$archive"
    tn_log "CHECKSUM_PATH=$checksum"
    # السطران الصريحان يحافظان على واجهة آلية بسيطة حتى لو غيّرت tn_log تنسيقها.
    printf 'ARCHIVE_PATH=%s\nCHECKSUM_PATH=%s\n' "$archive" "$checksum"
}

# ينفذ النسخ الكامل أو نسخة Finance.
# الوسيطات: لا شيء أو --finance؛ الإرجاع: 0 للنجاح، 1 لفشل البيئة/الأرشفة، 2 لاستعمال غير صحيح.
main() {
    local scope=company source_dir tar_root tar_member archive

    if (($# == 1)) && [[ $1 == --help ]]; then
        print_usage
        return 0
    fi
    if (($# == 0)); then
        scope=company
        source_dir=$COMPANY_ROOT
        tar_root=$LAB_ROOT
        tar_member=company
    elif (($# == 1)) && [[ $1 == --finance ]]; then
        scope=finance
        source_dir=$COMPANY_ROOT/finance
        tar_root=$COMPANY_ROOT
        tar_member=finance
    else
        tn_usage_error "Unknown option or argument. Use --help."
    fi

    tn_require_root
    tn_require_setup
    tn_assert_lab_paths
    [[ -d $source_dir ]] || tn_die "Backup source directory does not exist: $source_dir"
    assert_no_source_symlinks "$source_dir"

    # لا نعتمد على inherited permissions؛ مجلد النسخ نفسه يبقى خاصاً بـ root.
    install -d -m 700 -- "$BACKUP_ROOT"
    chown root:root -- "$BACKUP_ROOT"
    chmod 700 -- "$BACKUP_ROOT"

    create_archive "$scope" "$tar_root" "$tar_member"
    archive=$BACKUP_ARCHIVE_PATH
    [[ -s $archive ]] || tn_die "Archive is empty: $archive"
    [[ $(stat -c '%a' -- "$archive") == 600 ]] || tn_die "Archive mode is not 600: $archive"
    [[ $(stat -c '%a' -- "${archive}.sha256") == 600 ]] || tn_die "Checksum mode is not 600: ${archive}.sha256"
    tn_log "Verified compressed archive and checksum: $archive"
}

main "$@"
