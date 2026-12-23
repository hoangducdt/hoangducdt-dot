# shellcheck shell=bash
# title: Màn hình đăng nhập
# desc: Màn hình đăng nhập cùng kiểu với màn khoá (nền video, đồng hồ, widget).
# desc[en]: A login screen that matches the lock screen (video background, clock, widgets).
# desc[zh]: 与锁屏一致的登录界面（视频背景、时钟、小组件）。
# detail: SDDM với theme của shell (nền video, bố cục widget dùng chung với màn khoá; chỉnh ở Settings → Đăng nhập)
# title[en]: Login screen
# detail[en]: SDDM with the shell's theme (video background, widget layout shared with the lock screen; edit it in Settings → Login)
# title[zh]: 登录界面
# detail[zh]: 使用外壳主题的 SDDM（视频背景，与锁屏共用小组件布局；在 设置 → 登录 中修改）
# warn: Thay màn hình đăng nhập hiện tại (GDM, LightDM…) bằng SDDM.
# warn[en]: Replaces the current login screen (GDM, LightDM…) with SDDM.
# warn[zh]: 将用 SDDM 替换当前的登录界面（GDM、LightDM 等）。
# default: on
# group: Hệ thống
sddm_display_server() {
    awk '
        FNR == 1 { sec = "" }
        /^[[:space:]]*\[/ { sec = $0; gsub(/[][[:space:]]/, "", sec); next }
        sec == "General" && /^[[:space:]]*DisplayServer[[:space:]]*=/ { v = $0; sub(/^[^=]*=[[:space:]]*/, "", v); sub(/[[:space:]]+$/, "", v); f = FILENAME }
        END { if (v != "") print v (v == "wayland" ? "" : " " f) }' "$@" 2>/dev/null
}
main() {
    local sell="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}" stage="$HOME/.cache/hoangducdt/sddm/hoangducdt"
    if [ ! -f "$sell/scripts/sddm-install.sh" ] && ! dry; then soft_fail "$(t "Màn hình đăng nhập dùng theme của shell Hoàng Đức Sell — chưa cài shell (%1), bỏ qua" "$sell")"; return 0; fi
    info "Theme đăng nhập (mặc định của theme)"
    run untrusted bash "$sell/scripts/sddm-install.sh" stage "$stage" "" "" "" || return 1
    backup_root /etc/sddm.conf.d/hoangducdt.conf || { cant_backup /etc/sddm.conf.d/hoangducdt.conf; return 1; }
    root_dir_note /usr/share/sddm/themes/hoangducdt || { cant_backup /usr/share/sddm/themes/hoangducdt; return 1; }
    local helper=/usr/lib/hoangducdt/sddm-install
    if dry; then root_write "$helper" < /dev/null; as_root chmod 755 "$helper"
    elif ! cmp -s "$sell/scripts/sddm-install.sh" "$helper"; then
        if sell_seal "$sell"; then
            root_write "$helper" < "$SELL_SEALED/scripts/sddm-install.sh" && as_root chmod 755 "$helper" || { sell_unseal; return 1; }
            sell_unseal
        elif [ ! -x "$helper" ]; then
            soft_fail "Không lấy được bản shell đang có (%1) từ %2 — chưa đặt theme đăng nhập (có mạng thì chạy lại: install.sh --repair login)" "$(ugit -C "$sell" rev-parse --short HEAD 2>/dev/null)" "$SELL_REPO"
            return 0
        fi
    fi
    as_root "$helper" install "$stage" 0 || return 1
    local conf=/etc/sddm.conf.d/zz-hoangducdt-wayland.conf old=/etc/sddm.conf.d/20-hoangducdt-wayland.conf
    local sc; sc="$(ui_scale)"
    dry && echo "[dry-run] $conf: DisplayServer=wayland, weston --shell=kiosk, QT_SCALE_FACTOR=$sc"
    printf '[General]\nDisplayServer=wayland\nGreeterEnvironment=QT_WAYLAND_DISABLE_WINDOWDECORATION=1%s\n\n[Wayland]\nCompositorCommand=/usr/bin/weston --shell=kiosk\n' \
        "$([ "$sc" = 1 ] || printf ',QT_SCALE_FACTOR=%s' "$sc")" \
        | root_write "$conf" || { warn "Không ghi được %1" "$conf"; return 1; }
    if [ -f "$old" ] && grep -q 'weston --shell=kiosk' "$old"; then backup_root "$old" && as_root rm -f "$old"; fi
    if ! dry; then
        local ds files=()
        for f in /usr/lib/sddm/sddm.conf.d/*.conf /etc/sddm.conf.d/*.conf /etc/sddm.conf; do [ -f "$f" ] && files+=("$f"); done
        ds="$(sddm_display_server "${files[@]}")"
        [ "${ds%% *}" = wayland ] || soft_fail "SDDM vẫn chạy %1 (DisplayServer trong %2) — sửa file đó thành DisplayServer=wayland" "${ds%% *}" "${ds#* }"
    fi
    local dm; dm="$(basename "$(readlink /etc/systemd/system/display-manager.service 2>/dev/null)" 2>/dev/null)"
    [ -n "$dm" ] && [ "$dm" != sddm.service ] && { info "Tắt %1" "$dm"; svc_disable "$dm"; }
    local dropin=/etc/systemd/system/sddm.service.d/hoangducdt-tty-fallback.conf
    dry && echo "[dry-run] $dropin: OnFailure=getty@tty1.service"
    printf '# hoangducdt-dot: SDDM failed for good -> a text login on tty1, not a black screen\n[Unit]\nOnFailure=getty@tty1.service\n' \
        | root_write "$dropin" || warn "Không ghi được %1" "$dropin"
    as_root systemctl daemon-reload || true
    svc_enable sddm.service || { warn "Không bật được sddm.service"; return 1; }
}
