# shellcheck shell=bash
# install.sh --doctor: a quick check of the desktop, read-only, no sudo.
#   doctor_main     ✓/✗ rows (niri config, shell running, shell loaded, Quickshell on the system's Qt),
#                   then the shell log's warnings and errors, grouped; exit 1 when a row failed
#   doctor_digest   stdin: a shell log → its WARN/ERROR lines, colours gone, duplicates counted,
#                   most frequent first (at most DOCTOR_TOP, 15)
# Needs t (lib/i18n.sh).
DOCTOR_CFG="${DOCTOR_CFG:-hoangducdt}"
DOCTOR_TOP="${DOCTOR_TOP:-15}"

# the shell installed (its config link or its checkout)? Installed without it (another shell), neither the shell nor its login screen is checked (4.24; 4.22: qs absent too)
doctor_sell() { [ -e "$HOME/.config/quickshell/$DOCTOR_CFG" ] || [ -f "${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}/shell.qml" ]; }

doctor_digest() {
    sed 's/\x1b\[[0-9;]*m//g' | grep -E '^[[:space:]]*(WARN|ERROR)' | sed 's/^[[:space:]]*//' | cut -c1-200 \
        | sort | uniq -c | sort -rn -k1,1 | head -n "$DOCTOR_TOP" | awk '{ n = $1; sub(/^[[:space:]]*[0-9]+ /, ""); printf "  %d× %s\n", n, $0 }'
}

# The system the install set up (5.5 A9), read-only: the login screen and the network enabled,
# fstab without a parse error, no failed unit (system / user). Rows for what this machine has the
# tools for; the install prints them at its end too. Uses row() of the caller.
doctor_system() {
    local n u
    if command -v systemctl >/dev/null; then
        doctor_sell && { systemctl is-enabled sddm.service >/dev/null 2>&1 && row ok "$(t "SDDM bật")" || row no "$(t "SDDM chưa bật (màn hình đăng nhập): sudo systemctl enable sddm")"; }
        n=""; for u in NetworkManager iwd systemd-networkd; do systemctl is-enabled "$u.service" >/dev/null 2>&1 && { n=$u; break; }; done
        [ -n "$n" ] && row ok "$(t "Mạng: %1 bật" "$n")" || row no "$(t "Không dịch vụ mạng nào bật: sudo systemctl enable --now NetworkManager")"
        n=$(systemctl --failed --no-legend --plain 2>/dev/null | awk '{ print $1 }' | tr '\n' ' ' | sed 's/ $//')
        [ -z "$n" ] && row ok "$(t "Không unit hệ thống nào lỗi")" || row no "$(t "Unit hệ thống lỗi: %1 (xem: systemctl status <tên>)" "$n")"
        n=$(systemctl --user --failed --no-legend --plain 2>/dev/null | awk '{ print $1 }' | tr '\n' ' ' | sed 's/ $//')
        [ -z "$n" ] && row ok "$(t "Không unit người dùng nào lỗi")" || row no "$(t "Unit người dùng lỗi: %1 (xem: systemctl --user status <tên>)" "$n")"
    fi
    # the DNS the installer / Settings picked, in systemd-resolved itself (audit 11 R4#1: it was in
    # NetworkManager's file only — resolved fell back to its built-in servers, without DoT)
    if [ -f "${DOCTOR_RESOLVED_DNS:-/etc/systemd/resolved.conf.d/zz-hoangducdt-dns.conf}" ] && command -v resolvectl >/dev/null; then
        n=$(resolvectl dns 2>/dev/null | sed -n 's/^Global:[[:space:]]*//p' | head -n 1)
        [ -n "$n" ] && row ok "$(t "DNS: %1" "${n%% *}")" \
            || row no "$(t "DNS đã chọn chưa áp dụng (systemd-resolved không có máy chủ): sudo systemctl restart systemd-resolved")"
    fi
    # a package's new config waiting beside the one in use (pacman never overwrites an edited one):
    # merge with pacdiff (pacman-contrib) — 5.6 B2
    n=$(find "${DOCTOR_ETC:-/etc}" -name '*.pacnew' 2>/dev/null | sort | head -n 20 | tr '\n' ' ' | sed 's/ $//')
    [ -z "$n" ] && row ok "$(t "Không có tệp .pacnew chờ gộp")" || row no "$(t "Tệp cấu hình mới của gói chờ gộp: %1 (gộp: sudo pacdiff)" "$n")"
    if command -v findmnt >/dev/null && [ -r "${DOCTOR_FSTAB:-/etc/fstab}" ]; then
        n=$(findmnt --verify --tab-file "${DOCTOR_FSTAB:-/etc/fstab}" 2>&1 | sed -n 's/^\([0-9][0-9]*\) parse errors.*/\1/p')
        [ "${n:-0}" = 0 ] && row ok "$(t "fstab không lỗi cú pháp")" || row no "$(t "fstab có %1 lỗi cú pháp (findmnt --verify)" "$n")"
    fi
    return 0
}

doctor_main() {
    local bad=0 v pid log n
    row() { if [ "$1" = ok ]; then printf '✓ %s\n' "$2"; else printf '✗ %s\n' "$2"; bad=1; fi; }
    doctor_system
    if ! command -v niri >/dev/null; then row no "$(t "không có niri")"
    elif [ -f "$HOME/.config/niri/config.kdl" ]; then
        if v="$(niri validate -c "$HOME/.config/niri/config.kdl" 2>&1)"; then row ok "niri validate"
        else row no "niri validate"; printf '%s\n' "$v" | grep -vE '^(DEBUG|INFO)|^[[:space:]]*$' | head -n 10 | sed 's/^/    /'; fi
    else row no "$(t "không có %1" "$HOME/.config/niri/config.kdl")"; fi
    if ! doctor_sell; then row ok "$(t "Không cài shell Hoàng Đức Sell (dùng shell khác) — bỏ qua phần kiểm shell")"; return $bad; fi
    if ! command -v qs >/dev/null; then row no "$(t "không có qs")"; return 1; fi
    pid="$(qs list --any-display -c "$DOCTOR_CFG" 2>/dev/null | awk '/Process ID:/ { print $3; exit }')"
    if [ -z "$pid" ]; then row no "$(t "Shell không chạy (qs -c %1)" "$DOCTOR_CFG")"; return 1; fi
    row ok "$(t "Shell đang chạy (PID %1)" "$pid")"
    log="$(timeout 10 qs log --any-display -c "$DOCTOR_CFG" 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g')"
    if grep -q 'Configuration Loaded' <<< "$log"; then row ok "Configuration Loaded"
    else row no "$(t "Shell chưa nạp xong cấu hình (không thấy Configuration Loaded)")"; fi
    # (the binary on disk, not quickshell's own "built against Qt" line: a shell started before the
    # rebuild still has it. Any version apart counts, a patch release too — quickshell uses Qt's
    # private API: scripts/quickshell-qt-check.sh, audit 5 R3#5/R3#14)
    if [ -n "$(sh "${DOT:-.}/scripts/quickshell-qt-check.sh" "${DOCTOR_QS_BIN:-}" 2>/dev/null)" ]; then
        row no "$(t "Quickshell được build trên bản Qt khác bản của máy (dễ crash) — build lại: %1" "${DOT_REPO:-${DOT:-.}}/scripts/rebuild-quickshell.sh")"
    else row ok "$(t "Quickshell cùng bản Qt với máy")"; fi
    n="$(qs_hook_stale)"
    [ -z "$n" ] || row no "$(t "Bản cài của hook tự build lại quickshell đã cũ (%1) — chạy: %2" "$n" "${DOT_REPO:-${DOT:-.}}/install.sh --update")"
    v="$(doctor_digest <<< "$log")"
    if [ -n "$v" ]; then echo; t "Cảnh báo / lỗi trong log shell (qs log -c %1):" "$DOCTOR_CFG"; echo; printf '%s\n' "$v"; fi
    return $bad
}

# The Qt hook's root-owned copies (modules/20-sell.sh) older than this checkout, or its service
# missing: their names ("" = fine, or no hook of ours at all). A machine set up before the background
# rebuild kept the old hook — --doctor said all was well (audit 4 R3#L1)
# The hook and the unit are compared too, with the text the module writes (lib/qshook.sh): a hook
# without "Target = quickshell-git", a unit without the build's limits (audit 5 R3#13)
qs_hook_stale() {
    local r="${DOCTOR_ROOT:-}" out=()
    # shellcheck source=qshook.sh
    . "${DOT:-.}/lib/qshook.sh"
    [ -e "$r$QSH_HOOK" ] || return 0
    cmp -s "$r$QSH_RB" "${DOT:-.}/scripts/rebuild-quickshell.sh" || out+=("rebuild-quickshell.sh")
    # (the check names the checkout it was written from, @DOT@: compared with that folder, not this one —
    # --doctor run from another checkout called it stale, and --update from there would point root's
    # hook at it — audit 6 R3#M4)
    local at
    at="$(sed -n 's|.*Rebuild it: \(/.*\)/scripts/rebuild-quickshell\.sh (.*|\1|p' "$r$QSH_CHK" 2>/dev/null | head -n 1)"
    # (a folder that is gone — the installer's root copy /run/hoangducdt-dot.XXXXXX, removed when it ended —
    # leaves the user a "Rebuild it:" path that leads nowhere: stale, --update writes the checkout's — audit 10 R1#2)
    if [ -n "$at" ] && { [[ "$at" == /run/hoangducdt-dot.* || "$at" == "${DOT_SEAL_BASE:-/run}"/hoangducdt-dot.* ]] || [ ! -d "$at" ]; }; then
        out+=("quickshell-qt-check.sh")
    else
        cmp -s "$r$QSH_CHK" <(qsh_check_text "${at:-${DOT_REPO:-${DOT:-.}}}" "${DOT:-.}/scripts/quickshell-qt-check.sh" 2>/dev/null) || out+=("quickshell-qt-check.sh")
    fi
    cmp -s "$r$QSH_HOOK" <(qsh_hook_text) || out+=("${QSH_HOOK##*/}")
    cmp -s "$r$QSH_UNIT" <(qsh_unit_text) || out+=("${QSH_UNIT##*/}")
    [ ${#out[@]} -eq 0 ] || echo "${out[*]}"
}
