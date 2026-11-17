#!/usr/bin/env bash
# ينشئ هويات التدريب فقط؛ لا يحذف حساباً ولا يعيد استخدام تصادم غير متوقع.
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=scripts/lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"
CONFIG_FILE="${REPO_ROOT}/config/team.conf"
[[ -f "$CONFIG_FILE" && ! -L "$CONFIG_FILE" ]] || tn_die 'team.conf is missing or is a symbolic link'
# shellcheck source=config/team.conf
source "$CONFIG_FILE"

usage() {
    cat <<'USAGE'
Usage: scripts/create-users.sh [--help]

ينشئ مجموعات tn_* وحسابات الموظفين ذات UID/GID الثابتة، ثم يجهز lab/company
وlab/backups وmarker آمن. التنفيذ الحقيقي يتطلب root ولا يحذف أو يعيد تسمية
أي حساب أو مجموعة موجودة.
USAGE
}

[[ $# -eq 0 ]] || [[ $# -eq 1 && "$1" == --help ]] || tn_usage_error 'only --help or no arguments are supported'
if [[ $# -eq 1 ]]; then
    usage
    exit 0
fi

tn_init
tn_require_root

(( ${#EMPLOYEE_USERS[@]} == ${#EMPLOYEE_UIDS[@]} )) || tn_die 'employee user/UID arrays differ in length'
(( ${#EMPLOYEE_USERS[@]} == ${#EMPLOYEE_DEPARTMENTS[@]} )) || tn_die 'employee user/department arrays differ in length'
(( ${#EMPLOYEE_USERS[@]} == ${#EMPLOYEE_NAMES[@]} )) || tn_die 'employee user/name arrays differ in length'

# افحص قيمة معرّفاً من getent؛ النتيجة فارغة تعني أنه غير محجوز.
existing_group_name_for_gid() {
    local gid=$1 entry
    entry="$(getent group "$gid" 2>/dev/null || true)"
    [[ -n "$entry" ]] && printf '%s\n' "${entry%%:*}"
}

existing_user_name_for_uid() {
    local uid=$1 entry
    entry="$(getent passwd "$uid" 2>/dev/null || true)"
    [[ -n "$entry" ]] && printf '%s\n' "${entry%%:*}"
}

# تحقق من مجموعة موجودة: الاسم وGID والمستخدمون الموجودون فيها يجب أن يكونوا متوقعين.
assert_group_identity() {
    local name=$1 gid=$2 expected_members=$3 entry actual_gid member
    local -a members=()
    entry="$(getent group "$name" 2>/dev/null || true)"
    [[ -n "$entry" ]] || return 0
    IFS=: read -r _ _ actual_gid member <<< "$entry"
    [[ "$actual_gid" == "$gid" ]] || tn_die "group ${name} exists with unexpected GID ${actual_gid}"
    IFS=, read -ra members <<< "${member:-}"
    for member in "${members[@]}"; do
        [[ -z "$member" ]] && continue
        [[ " $expected_members " == *" $member "* ]] || \
            tn_die "group ${name} has unexpected member ${member}"
    done
}

assert_gid_free_or_expected() {
    local name=$1 gid=$2 other
    other="$(existing_group_name_for_gid "$gid" || true)"
    [[ -z "$other" || "$other" == "$name" ]] || tn_die "GID ${gid} is already used by group ${other}"
}

# لا نعتمد حساباً موجوداً إلا إذا كانت هويته كاملة ومحدودة بالمجموعات المتوقعة.
assert_user_identity() {
    local user=$1 uid=$2 dept=$3 full_name=$4 entry actual_uid actual_gid gecos home shell shadow_field group
    entry="$(getent passwd "$user" 2>/dev/null || true)"
    [[ -n "$entry" ]] || return 0
    IFS=: read -r _ _ actual_uid actual_gid gecos home shell <<< "$entry"
    [[ "$actual_uid" == "$uid" ]] || tn_die "user ${user} exists with unexpected UID ${actual_uid}"
    [[ "$actual_gid" == "$STAFF_GID" ]] || tn_die "user ${user} has unexpected primary GID ${actual_gid}"
    [[ "$gecos" == "$full_name" ]] || tn_die "user ${user} has unexpected full name"
    [[ "$home" == "/home/${user}" && "$shell" == /bin/bash ]] || \
        tn_die "user ${user} has unexpected home or shell"
    [[ -d "/home/${user}" && ! -L "/home/${user}" ]] || \
        tn_die "user ${user} has an unsafe home path"
    [[ "$(stat -c '%u:%g' -- "/home/${user}" 2>/dev/null)" == "${uid}:${STAFF_GID}" ]] || \
        tn_die "user ${user} has unexpected home ownership"

    shadow_field="$(getent shadow "$user" 2>/dev/null | awk -F: 'NR==1 {print $2}')"
    [[ -n "$shadow_field" && ( "$shadow_field" == '!'* || "$shadow_field" == '*'* ) ]] || \
        tn_die "user ${user} has an enabled password or unavailable shadow record"

    while read -r group; do
        [[ -z "$group" ]] && continue
        case "$group" in
            "$STAFF_GROUP"|"$dept") ;;
            root|sudo|adm|wheel|shadow|disk|docker|lxd|systemd-journal|operator|staff)
                tn_die "user ${user} belongs to privileged group ${group}" ;;
            *) tn_die "user ${user} has unexpected supplementary group ${group}" ;;
        esac
    done < <(id -nG "$user" | tr ' ' '\n')
    id -nG "$user" | tr ' ' '\n' | grep -Fxq -- "$dept" || \
        tn_die "user ${user} is not a member of ${dept}"
}

validate_config() {
    local i user uid dept name
    [[ "$STAFF_GROUP" == tn_staff && "$STAFF_GID" =~ ^[0-9]+$ ]] || tn_die 'invalid staff group configuration'
    assert_gid_free_or_expected "$STAFF_GROUP" "$STAFF_GID"
    assert_group_identity "$STAFF_GROUP" "$STAFF_GID" "${EMPLOYEE_USERS[*]} tn_newhire"
    for i in "${!DEPARTMENTS[@]}"; do
        dept=${DEPARTMENTS[$i]}
        [[ "$dept" =~ ^[a-z][a-z0-9_]*$ ]] || tn_die "invalid department name ${dept}"
        [[ "${DEPARTMENT_GIDS[$dept]:-}" =~ ^[0-9]+$ ]] || tn_die "invalid GID for ${dept}"
        assert_gid_free_or_expected "tn_${dept}" "${DEPARTMENT_GIDS[$dept]}"
        assert_group_identity "tn_${dept}" "${DEPARTMENT_GIDS[$dept]}" "${EMPLOYEE_USERS[*]} tn_newhire"
    done
    for i in "${!EMPLOYEE_USERS[@]}"; do
        user=${EMPLOYEE_USERS[$i]}; uid=${EMPLOYEE_UIDS[$i]}; dept=${EMPLOYEE_DEPARTMENTS[$i]}; name=${EMPLOYEE_NAMES[$i]}
        [[ "$user" == tn_* && "$uid" =~ ^[0-9]+$ && "$dept" =~ ^[a-z][a-z0-9_]*$ && -n "$name" ]] || tn_die "invalid employee configuration for ${user}"
        [[ -n "${DEPARTMENT_GIDS[$dept]:-}" ]] || tn_die "unknown department ${dept} for ${user}"
        local other
        other="$(existing_user_name_for_uid "$uid" || true)"
        [[ -z "$other" || "$other" == "$user" ]] || tn_die "UID ${uid} is already used by user ${other}"
        assert_user_identity "$user" "$uid" "tn_${dept}" "$name"
    done
}

create_group_if_absent() {
    local name=$1 gid=$2
    if getent group "$name" >/dev/null 2>&1; then
        tn_log "preserving existing group ${name} (${gid})"
    else
        groupadd --gid "$gid" -- "$name"
        tn_log "created group ${name} (${gid})"
    fi
}

create_user_if_absent() {
    local user=$1 uid=$2 dept=$3 full_name=$4
    if getent passwd "$user" >/dev/null 2>&1; then
        tn_log "preserving existing user ${user} (${uid})"
    else
        [[ ! -e "/home/${user}" && ! -L "/home/${user}" ]] || tn_die "home path collision for ${user}"
        useradd --uid "$uid" --gid "$STAFF_GROUP" --groups "tn_${dept}" \
            --create-home --shell /bin/bash --comment "$full_name" -- "$user"
        passwd --lock -- "$user" >/dev/null
        tn_log "created user ${user} (${uid})"
    fi
}

validate_config
create_group_if_absent "$STAFF_GROUP" "$STAFF_GID"
for dept in "${DEPARTMENTS[@]}"; do
    create_group_if_absent "tn_${dept}" "${DEPARTMENT_GIDS[$dept]}"
done
for i in "${!EMPLOYEE_USERS[@]}"; do
    create_user_if_absent "${EMPLOYEE_USERS[$i]}" "${EMPLOYEE_UIDS[$i]}" \
        "${EMPLOYEE_DEPARTMENTS[$i]}" "${EMPLOYEE_NAMES[$i]}"
done

# إعادة الفحص بعد الإنشاء تمنع نجاحاً صامتاً عند تغيّر العضويات.
validate_config

tn_assert_lab_paths
for directory in "$LAB_ROOT" "$COMPANY_ROOT" "$BACKUP_ROOT"; do
    [[ ! -e "$directory" && ! -L "$directory" ]] && mkdir -- "$directory"
    [[ -d "$directory" && ! -L "$directory" ]] || tn_die "unsafe lab directory: ${directory}"
done
chown root:root -- "$LAB_ROOT" "$COMPANY_ROOT" "$BACKUP_ROOT"
chmod 755 -- "$LAB_ROOT"
chown root:"$STAFF_GROUP" -- "$COMPANY_ROOT"
chmod 2750 -- "$COMPANY_ROOT"
chmod 700 -- "$BACKUP_ROOT"

marker="${LAB_ROOT}/.technova-lab"
if [[ -e "$marker" || -L "$marker" ]]; then
    [[ -f "$marker" && ! -L "$marker" ]] || tn_die 'lab marker is not a regular file'
    grep -Fxq 'TechNova Linux Lab marker v1' "$marker" || tn_die 'lab marker content is unexpected'
else
    tmp_marker="${LAB_ROOT}/.technova-lab.tmp.$$"
    (umask 077; printf '%s\n' 'TechNova Linux Lab marker v1' > "$tmp_marker")
    chown root:root -- "$tmp_marker"
    chmod 600 -- "$tmp_marker"
    mv -- "$tmp_marker" "$marker"
fi
chown root:root -- "$marker"
chmod 600 -- "$marker"

tn_log 'fixed-ID users, groups, and safe lab marker are ready'
