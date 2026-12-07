#!/usr/bin/env bash
# What an install will change on the system, said before it runs (4.26) — the graphical installer's
# summary, the text installer and install.sh --plan show it:
#   plan.sh id,id,… [--set KEY=VALUE]…      (engine/run.sh --plan, as text in DOT_LANG)
#   plan.sh --text < lines                  (only the formatting, for lines already made — tests)
# Headings end with ":"; each change is a line starting with "  • ". Packages are not listed (pacman
# keeps them; install.sh --uninstall lists what the runs added).
set -uo pipefail
DOT="${DOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DOT
# shellcheck source=i18n.sh
. "$DOT/lib/i18n.sh"

plan_text() {
    local kind a b files=() shellf=() svcs=() other=() line
    while IFS=$'\t' read -r kind a b; do
        case "$kind" in
            file | dir) files+=("$a") ;;
            mkdir) files+=("$(t "tạo thư mục %1" "$a")") ;;
            shellfile) shellf+=("$a") ;;
            svc) if [ "$b" = disable ]; then svcs+=("$(t "tắt %1" "$a")"); else svcs+=("$(t "bật %1" "$a")"); fi ;;
            group) other+=("$(t "thêm tài khoản của bạn vào nhóm %1" "$a")") ;;
            shell) other+=("$(t "đổi shell đăng nhập sang %1" "$a")") ;;
            ufw) if [ "$a" = enable ]; then other+=("$(t "bật tường lửa ufw")"); else other+=("$(t "mở tường lửa: %1" "$a")"); fi ;;
            nm) other+=("$(t "tạo hồ sơ mạng %1" "$a")") ;;
        esac
    done
    if [ ${#files[@]} -eq 0 ] && [ ${#shellf[@]} -eq 0 ] && [ ${#svcs[@]} -eq 0 ] && [ ${#other[@]} -eq 0 ]; then
        t "Không sửa tệp hệ thống nào (chỉ cài gói và cấu hình trong thư mục nhà)."; echo; return 0
    fi
    if [ ${#files[@]} -gt 0 ]; then
        t "Tệp hệ thống sẽ sửa hoặc tạo (sao lưu trước — install.sh --restore trả lại như cũ):"; echo
        for line in "${files[@]}"; do printf '  • %s\n' "$line"; done
    fi
    if [ ${#shellf[@]} -gt 0 ]; then
        t "Tệp hệ thống của shell (gỡ bằng scripts/install.sh --uninstall trong thư mục shell):"; echo
        for line in "${shellf[@]}"; do printf '  • %s\n' "$line"; done
    fi
    if [ ${#svcs[@]} -gt 0 ]; then
        t "Dịch vụ (--restore trả lại):"; echo
        for line in "${svcs[@]}"; do printf '  • %s\n' "$line"; done
    fi
    if [ ${#other[@]} -gt 0 ]; then
        t "Thay đổi khác (--restore trả lại):"; echo
        for line in "${other[@]}"; do printf '  • %s\n' "$line"; done
    fi
    return 0
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
    if [ "${1:-}" = --text ]; then plan_text; exit 0; fi
    out="$(bash "$DOT/engine/run.sh" --plan "$@")" || exit $?
    plan_text <<< "$out"
fi
