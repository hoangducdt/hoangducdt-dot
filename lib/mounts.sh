#!/usr/bin/env bash
# drive_unmounted <path>: the path is on a /mnt/* or /media/* drive that is not mounted (it would
# land on the disk of /mnt or /media itself) — sourced by lib/common.sh (modules) and the scripts that create
# folders. A folder not made yet is looked at through its nearest existing parent: findmnt --target failed
# on it, taken for "/" — a new folder on a mounted drive was refused (sell audit 6.160.8 R1-11). Not known
# (stat failed): unmounted, nothing made there.
drive_unmounted() {
    local p="$1" top
    case "$p" in /mnt/*) top=/mnt ;; /media/*) top=/media ;; *) return 1 ;; esac
    while [ ! -e "$p" ] && [ "$p" != "$top" ]; do p="$(dirname -- "$p")"; done
    local m t
    m="$(stat -c %m -- "$p" 2>/dev/null)" || return 0
    t="$(stat -c %m -- "$top" 2>/dev/null)" || return 0
    [ "$m" = "$t" ]
}
