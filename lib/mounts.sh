#!/usr/bin/env bash
drive_unmounted() {
    local p="$1" top
    case "$p" in /mnt/*) top=/mnt ;; /media/*) top=/media ;; *) return 1 ;; esac
    while [ ! -e "$p" ] && [ "$p" != "$top" ]; do p="$(dirname -- "$p")"; done
    local m t
    m="$(stat -c %m -- "$p" 2>/dev/null)" || return 0
    t="$(stat -c %m -- "$top" 2>/dev/null)" || return 0
    [ "$m" = "$t" ]
}
