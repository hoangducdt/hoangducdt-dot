#!/usr/bin/env bash
drive_unmounted() {
    local p="$1" top
    case "$p" in /mnt/*) top=/mnt ;; /media/*) top=/media ;; *) return 1 ;; esac
    while [ ! -e "$p" ] && [ "$p" != "$top" ]; do p="$(dirname -- "$p")"; done
    local m t
    m="$(findmnt -n -o TARGET --target "$p" 2>/dev/null)" || return 0
    t="$(findmnt -n -o TARGET --target "$top" 2>/dev/null)" || return 0
    [ "$m" = "$t" ] || return 1
    [ "$t" = "$top" ] && [ "$(stat -f -c %T -- "$top" 2>/dev/null)" != tmpfs ] || return 0
    local mp _
    while read -r _ mp _; do
        printf -v mp '%b' "${mp//\\0/\\00}"
        case "$mp" in "$top"/*) case "$1/" in "$mp"/*) return 0 ;; esac ;; esac
    done < <(grep -sv '^[[:space:]]*#' "${2:-/etc/fstab}")
    return 1
}
