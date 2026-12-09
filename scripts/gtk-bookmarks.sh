#!/usr/bin/env bash
# Pin the XDG folders (Downloads, Documents, Music, Pictures, Videos) in the file manager sidebar
# (GTK bookmarks: Nautilus, Thunar…), at the top of the bookmarks — right under Home / Recent /
# Trash (Nautilus fixes that first group: nothing can be added to it). Keeps the person's own
# bookmarks after them; never adds one twice.
set -euo pipefail
bm="${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/bookmarks"
mkdir -p "${bm%/*}"
touch "$bm"

uri() {   # path → file:// URI (bytes outside the unreserved set percent-encoded)
    local LC_ALL=C s="$1" out="" c i
    for (( i = 0; i < ${#s}; i++ )); do
        c="${s:i:1}"
        case "$c" in [A-Za-z0-9/._~-]) out+="$c" ;; *) printf -v c '%%%02X' "'$c"; out+="$c" ;; esac
    done
    printf 'file://%s' "$out"
}

new=""
for name in DOWNLOAD DOCUMENTS MUSIC PICTURES VIDEOS; do
    d="$(xdg-user-dir "$name" 2>/dev/null || true)"
    [ -n "$d" ] && [ "$d" != "$HOME" ] && [ -d "$d" ] || continue
    u="$(uri "$d")"
    # a line is "URI" or "URI label"
    grep -q -F -x -e "$u" "$bm" || grep -q -F -e "$u " "$bm" || new+="$u"$'\n'
done
[ -z "$new" ] && exit 0
old="$(cat "$bm")"
# rewritten in place (the file may be a link into the dotfiles)
printf '%s%s' "$new" "${old:+$old$'\n'}" > "$bm"
