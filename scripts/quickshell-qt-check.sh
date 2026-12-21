#!/bin/sh
hook=0
[ "${1:-}" = --hook ] && { hook=1; shift; }
bin="${1:-$(readlink -f /usr/bin/quickshell 2>/dev/null)}"
[ -f "$bin" ] || exit 0
built="$(tr -c '[:print:]' '\n' < "$bin" | grep -xE '6\.[0-9]+\.[0-9]+' | head -n1)"
inst="$(pacman -Q qt6-base 2>/dev/null | awk '{ print $2 }' | sed 's/-[^-]*$//')"
[ -n "$built" ] && [ -n "$inst" ] && [ "$built" != "$inst" ] || exit 0
vi=0
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in vi*) vi=1 ;; esac
git=0
[ "$(pacman -Qq quickshell-git 2>/dev/null)" = quickshell-git ] && git=1
if [ $hook = 1 ] && [ $git = 0 ] && systemctl start --no-block hoangducdt-quickshell-rebuild.service 2>/dev/null; then
    if [ $vi = 1 ]; then echo ":: quickshell được build trên Qt $built, máy giờ có Qt $inst — đang tự build lại ở nền (journalctl -u hoangducdt-quickshell-rebuild)."
    else echo ":: quickshell built on Qt $built, Qt $inst installed — rebuilding it in the background (journalctl -u hoangducdt-quickshell-rebuild)."; fi
    exit 0
fi
if [ $vi = 1 ]; then
    echo "!! quickshell được build trên Qt $built, máy đang có Qt $inst — shell có thể bị crash tới khi build lại quickshell."
    if [ $git = 1 ]; then echo "   Build lại: @DOT@/scripts/rebuild-quickshell.sh (quickshell-git từ AUR, vài phút)"
    else echo "   Build lại: @DOT@/scripts/rebuild-quickshell.sh (cài lại gói quickshell của repo không sửa được)"; fi
else
    echo "!! quickshell: built on Qt $built, Qt $inst installed — the shell may crash until quickshell is rebuilt."
    if [ $git = 1 ]; then echo "   Rebuild it: @DOT@/scripts/rebuild-quickshell.sh (quickshell-git from the AUR, a few minutes)"
    else echo "   Rebuild it: @DOT@/scripts/rebuild-quickshell.sh (reinstalling the repo's quickshell package does not fix it)"; fi
fi
exit 0
