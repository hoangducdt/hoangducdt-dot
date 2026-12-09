#!/usr/bin/env bash
# drive_unmounted <path>: the path is on a /mnt/* or /media/* drive that is not mounted (it would
# land on the root disk) — sourced by lib/common.sh (modules) and the scripts that create folders
drive_unmounted() {
    [[ "$1" == /mnt/* || "$1" == /media/* ]] && [ "$(findmnt -n -o TARGET --target "$1" 2>/dev/null || echo /)" = "/" ]
}
