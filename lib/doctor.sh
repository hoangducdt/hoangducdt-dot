# shellcheck shell=bash
DOCTOR_CFG="${DOCTOR_CFG:-hoangducdt}"
DOCTOR_TOP="${DOCTOR_TOP:-15}"

doctor_sell() { [ -e "$HOME/.config/quickshell/$DOCTOR_CFG" ] || [ -f "${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}/shell.qml" ]; }

doctor_digest() {
    sed 's/\x1b\[[0-9;]*m//g' | grep -E '^[[:space:]]*(WARN|ERROR)' | sed 's/^[[:space:]]*//' | cut -c1-200 \
        | sort | uniq -c | sort -rn -k1,1 | head -n "$DOCTOR_TOP" | awk '{ n = $1; sub(/^[[:space:]]*[0-9]+ /, ""); printf "  %d× %s\n", n, $0 }'
}

doctor_system() {
    local n u
    if command -v systemctl >/dev/null; then
        doctor_sell && { n="$(basename -- "$(readlink -- "${DOT_DM_LINK:-/etc/systemd/system/display-manager.service}" 2>/dev/null)" .service)"; [ -n "$n" ] && [ -e "${DOT_DM_LINK:-/etc/systemd/system/display-manager.service}" ] && row ok "$(t "Màn hình đăng nhập: %1" "$n")" || row no "$(t "Không có màn hình đăng nhập nào bật: %1" "install.sh --repair login")"; }
        n=""; for u in NetworkManager iwd systemd-networkd; do systemctl is-enabled "$u.service" >/dev/null 2>&1 && { n=$u; break; }; done
        [ -n "$n" ] && row ok "$(t "Mạng: %1 bật" "$n")" || row no "$(t "Không dịch vụ mạng nào bật: sudo systemctl enable --now NetworkManager")"
        n=$(systemctl --failed --no-legend --plain 2>/dev/null | awk '{ print $1 }' | tr '\n' ' ' | sed 's/ $//')
        [ -z "$n" ] && row ok "$(t "Không unit hệ thống nào lỗi")" || row no "$(t "Unit hệ thống lỗi: %1 (xem: systemctl status <tên>)" "$n")"
        n=$(systemctl --user --failed --no-legend --plain 2>/dev/null | awk '{ print $1 }' | tr '\n' ' ' | sed 's/ $//')
        [ -z "$n" ] && row ok "$(t "Không unit người dùng nào lỗi")" || row no "$(t "Unit người dùng lỗi: %1 (xem: systemctl --user status <tên>)" "$n")"
    fi
    if [ -f "${DOCTOR_RESOLVED_DNS:-/etc/systemd/resolved.conf.d/zz-hoangducdt-dns.conf}" ] && command -v resolvectl >/dev/null; then
        n=$(resolvectl dns 2>/dev/null | sed -n 's/^Global:[[:space:]]*//p' | head -n 1)
        [ -n "$n" ] && row ok "$(t "DNS: %1" "${n%% *}")" \
            || row no "$(t "DNS đã chọn chưa áp dụng (systemd-resolved không có máy chủ): sudo systemctl restart systemd-resolved")"
    fi
    n=$(find "${DOCTOR_ETC:-/etc}" -name '*.pacnew' 2>/dev/null | sort | head -n 20 | tr '\n' ' ' | sed 's/ $//')
    [ -z "$n" ] && row ok "$(t "Không có tệp .pacnew chờ gộp")" || row no "$(t "Tệp cấu hình mới của gói chờ gộp: %1 (gộp: sudo pacdiff)" "$n")"
    if command -v findmnt >/dev/null && [ -r "${DOCTOR_FSTAB:-/etc/fstab}" ]; then
        n=$(LC_ALL=C findmnt --verify --tab-file "${DOCTOR_FSTAB:-/etc/fstab}" 2>&1 | sed -n 's/^\([0-9][0-9]*\) parse errors\{0,1\}.*/\1/p')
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
    if [ -n "$(sh "${DOT:-.}/scripts/quickshell-qt-check.sh" "${DOCTOR_QS_BIN:-}" 2>/dev/null)" ]; then
        row no "$(t "Quickshell được build trên bản Qt khác bản của máy (dễ crash) — build lại: %1" "${DOT_REPO:-${DOT:-.}}/scripts/rebuild-quickshell.sh")"
    else row ok "$(t "Quickshell cùng bản Qt với máy")"; fi
    n="$(qs_hook_stale)"
    [ -z "$n" ] || row no "$(t "Bản cài của hook tự build lại quickshell đã cũ (%1) — chạy: %2" "$n" "${DOT_REPO:-${DOT:-.}}/install.sh --update")"
    v="$(doctor_digest <<< "$log")"
    if [ -n "$v" ]; then echo; t "Cảnh báo / lỗi trong log shell (qs log -c %1):" "$DOCTOR_CFG"; echo; printf '%s\n' "$v"; fi
    return $bad
}

qs_hook_stale() {
    local r="${DOCTOR_ROOT:-}" out=()
    # shellcheck source=qshook.sh
    . "${DOT:-.}/lib/qshook.sh"
    [ -e "$r$QSH_HOOK" ] || return 0
    cmp -s "$r$QSH_RB" "${DOT:-.}/scripts/rebuild-quickshell.sh" || out+=("rebuild-quickshell.sh")
    local at
    at="$(sed -n 's|.*Rebuild it: \(/.*\)/scripts/rebuild-quickshell\.sh (.*|\1|p' "$r$QSH_CHK" 2>/dev/null | head -n 1)"
    if [ -n "$at" ] && { [[ "$at" == /run/hoangducdt-dot.* || "$at" == "${DOT_SEAL_BASE:-/run}"/hoangducdt-dot.* ]] || [ ! -d "$at" ]; }; then
        out+=("quickshell-qt-check.sh")
    else
        cmp -s "$r$QSH_CHK" <(qsh_check_text "${at:-${DOT_REPO:-${DOT:-.}}}" "${DOT:-.}/scripts/quickshell-qt-check.sh" 2>/dev/null) || out+=("quickshell-qt-check.sh")
    fi
    cmp -s "$r$QSH_HOOK" <(qsh_hook_text) || out+=("${QSH_HOOK##*/}")
    cmp -s "$r$QSH_UNIT" <(qsh_unit_text) || out+=("${QSH_UNIT##*/}")
    [ ${#out[@]} -eq 0 ] || echo "${out[*]}"
}
