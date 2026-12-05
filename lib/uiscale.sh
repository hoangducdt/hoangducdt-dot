# shellcheck shell=bash
# The UI scale for a screen outside niri (the installer in cage, the login screen in weston): from the
# pixel density of the built-in panel if there is one, else the first screen connected — resolution
# from /sys/class/drm/*/modes, physical size from its EDID (bytes 21–22, cm). No size known → 1.
#   ui_scale [<drm sysfs dir>]  → 1 | 1.25 | 1.5 | 1.75 | 2 (audit 3 R3#9)
ui_scale() {
    local sys="${1:-${DOT_DRM_SYS:-/sys/class/drm}}" c pick="" px cm   # (DOT_DRM_SYS: tests)
    for c in "$sys"/card*-eDP-* "$sys"/card*-*; do
        [ -f "$c/status" ] && [ "$(cat "$c/status")" = connected ] && [ -s "$c/modes" ] && { pick="$c"; break; }
    done
    [ -n "$pick" ] || { echo 1; return; }
    px="$(head -n1 "$pick/modes" | cut -dx -f1)"
    cm="$(od -An -tu1 -j21 -N1 "$pick/edid" 2>/dev/null | tr -d ' ')"
    awk -v px="${px:-0}" -v cm="${cm:-0}" 'BEGIN {
        if (px <= 0 || cm <= 0) { print 1; exit }
        dpi = px / (cm / 2.54)
        print (dpi < 140) ? 1 : (dpi < 170) ? 1.25 : (dpi < 200) ? 1.5 : (dpi < 235) ? 1.75 : 2 }'
}
