# shellcheck shell=bash
# shellcheck source=lib/redact.sh
. "$DOT/lib/redact.sh"
# shellcheck source=lib/doctor.sh
. "$DOT/lib/doctor.sh"

report_mask() {
    local host user
    host="${DOT_REPORT_HOST:-$(cat /etc/hostname 2>/dev/null || hostname 2>/dev/null)}"; user="${DOT_REPORT_USER:-$(id -un)}"
    redact | sed -E -e "s#$HOME#~#g" \
        -e 's/\b([0-9]{1,3}\.){3}[0-9]{1,3}\b/<ip>/g' -e 's/\b([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}\b/<mac>/g' \
        -e 's/\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b/<uuid>/g' \
        -e 's/\b[0-9a-f]{32}\b/<id>/g' -e 's/\b0x[0-9A-Fa-f]{8}\b/<serial>/g' \
        -e 's/\b([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}\b/<ipv6>/g' \
        -e 's/(^|[^[:alnum:]:])([0-9a-fA-F]{1,4}:)*[0-9a-fA-F]{0,4}::([0-9a-fA-F]{1,4}:)*[0-9a-fA-F]{1,4}\b/\1<ipv6>/g' \
        ${host:+-e "s/(^|[^-[:alnum:]_.])$host([^-[:alnum:]_]|\$)/\\1<host>\\2/g"} \
        ${user:+-e "s/(^|[^-[:alnum:]_.])$user([^-[:alnum:]_]|\$)/\\1<user>\\2/g"}
}

report_main() {
    local rpt="${1:-$HOME/hoangducdt-report-$(date +%Y%m%d-%H%M%S).txt}" st="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot"
    {
        echo "# hoangducdt-dot report $(date '+%F %T')"
        echo "## system"
        grep -E '^(NAME|BUILD_ID|VERSION_ID)=' /etc/os-release 2>/dev/null
        echo "kernel: $(uname -r)"
        echo "cpu: $(awk -F': ' '/^model name/ { print $2; exit }' /proc/cpuinfo 2>/dev/null)"
        lspci 2>/dev/null | grep -iE 'vga|3d|display' | sed 's/^/gpu: /'
        for p in niri quickshell qt6-base mesa nvidia-utils; do pacman -Q "$p" 2>/dev/null; done
        echo "repo: $(git -C "$DOT" describe --tags --always 2>/dev/null)"
        echo "## last install"; cat "$st/last-run" 2>/dev/null || echo "-"
        echo "## doctor"; doctor_main 2>&1
        echo "## log (end)"; tail -n 200 "$DOT_LOGS/install-latest.log" 2>/dev/null
    } 2>/dev/null | report_mask > "$rpt"
    chmod 600 "$rpt"
    printf '%s\n' "$rpt"
}
