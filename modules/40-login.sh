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
# The DisplayServer SDDM ends up with: its files are read in this order (/usr/lib/sddm/sddm.conf.d/*,
# /etc/sddm.conf.d/* by name, /etc/sddm.conf), the last [General] DisplayServer wins. Prints the
# value, and the file it comes from when it isn't wayland; nothing when no file sets it.
sddm_display_server() {
    awk '
        FNR == 1 { sec = "" }
        /^[[:space:]]*\[/ { sec = $0; gsub(/[][[:space:]]/, "", sec); next }
        sec == "General" && /^[[:space:]]*DisplayServer[[:space:]]*=/ { v = $0; sub(/^[^=]*=[[:space:]]*/, "", v); sub(/[[:space:]]+$/, "", v); f = FILENAME }
        END { if (v != "") print v (v == "wayland" ? "" : " " f) }' "$@" 2>/dev/null
}
main() {
    local sell="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}" stage="$HOME/.cache/hoangducdt/sddm/hoangducdt"
    # (the shell left out — another shell: the login screen is the shell's theme, nothing to install)
    if [ ! -f "$sell/scripts/sddm-install.sh" ] && ! dry; then soft_fail "$(t "Màn hình đăng nhập dùng theme của shell Hoàng Đức Sell — chưa cài shell (%1), bỏ qua" "$sell")"; return 0; fi
    info "Theme đăng nhập (mặc định của theme)"
    run bash "$sell/scripts/sddm-install.sh" stage "$stage" "" "" "" || return 1
    # the theme and its conf saved (or noted as new) first: --restore puts back what was there
    backup_root /etc/sddm.conf.d/hoangducdt.conf
    root_dir_note /usr/share/sddm/themes/hoangducdt
    # root never runs a script from the user's shell folder (any program of theirs can change it): the
    # helper is copied into the root-owned place the shell's installer and pkexec use, then that copy
    # runs (4.16 B2; the shell's own scripts/install.sh refreshes it on every update)
    local helper=/usr/lib/hoangducdt/sddm-install
    # (root_write: saved first — new → --restore takes it away; there before → put back)
    # (dry-run: the shell isn't fetched, so there's nothing to read — root_write only says it)
    local src="$sell/scripts/sddm-install.sh"; dry && src=/dev/null
    # (the shell's own installer — the sell part, just before — usually put the same copy there: not
    # noted again, else --uninstall would put the shell's file back after the shell took it away)
    if dry || ! cmp -s "$src" "$helper"; then
        root_write "$helper" < "$src" && as_root chmod 755 "$helper" || return 1
    fi
    as_root "$helper" install "$stage" 0 || return 1
    # the greeter on Wayland (weston kiosk) — the theme (video background, several screens, HiDPI)
    # is made for it; SDDM's own default is X11
    # (zz-: read last in its folder — a file of another package there can't turn it back to X11;
    # the name before 4.7 was 20-…, taken away when it is still ours)
    local conf=/etc/sddm.conf.d/zz-hoangducdt-wayland.conf old=/etc/sddm.conf.d/20-hoangducdt-wayland.conf
    # (weston kiosk scales nothing: a HiDPI panel gets Qt's scale, from its density — R3#9)
    local sc; sc="$(ui_scale)"
    dry && echo "[dry-run] $conf: DisplayServer=wayland, weston --shell=kiosk, QT_SCALE_FACTOR=$sc"
    printf '[General]\nDisplayServer=wayland\nGreeterEnvironment=QT_WAYLAND_DISABLE_WINDOWDECORATION=1%s\n\n[Wayland]\nCompositorCommand=/usr/bin/weston --shell=kiosk\n' \
        "$([ "$sc" = 1 ] || printf ',QT_SCALE_FACTOR=%s' "$sc")" \
        | root_write "$conf" || { warn "Không ghi được %1" "$conf"; return 1; }
    if [ -f "$old" ] && grep -q 'weston --shell=kiosk' "$old"; then backup_root "$old"; as_root rm -f "$old"; fi
    # what SDDM will really use (/etc/sddm.conf comes after every conf.d file)
    if ! dry; then
        local ds files=()
        for f in /usr/lib/sddm/sddm.conf.d/*.conf /etc/sddm.conf.d/*.conf /etc/sddm.conf; do [ -f "$f" ] && files+=("$f"); done
        ds="$(sddm_display_server "${files[@]}")"
        [ "${ds%% *}" = wayland ] || soft_fail "SDDM vẫn chạy %1 (DisplayServer trong %2) — sửa file đó thành DisplayServer=wayland" "${ds%% *}" "${ds#* }"
    fi
    # another display manager in place: switch it off first (systemctl enable would fail on the alias)
    local dm; dm="$(basename "$(readlink /etc/systemd/system/display-manager.service 2>/dev/null)" 2>/dev/null)"
    [ -n "$dm" ] && [ "$dm" != sddm.service ] && { info "Tắt %1" "$dm"; svc_disable "$dm"; }
    # SDDM crashing past its start limit (2 in 30 s) leaves the unit failed and tty1 empty — sddm.service
    # has Conflicts=getty@tty1 — so a black screen: a text login on tty1 instead (4.23; OnFailure fires
    # on start-limit-hit, measured). root_write: --restore takes it away.
    local dropin=/etc/systemd/system/sddm.service.d/hoangducdt-tty-fallback.conf
    dry && echo "[dry-run] $dropin: OnFailure=getty@tty1.service"
    printf '# hoangducdt-dot: SDDM failed for good -> a text login on tty1, not a black screen\n[Unit]\nOnFailure=getty@tty1.service\n' \
        | root_write "$dropin" || warn "Không ghi được %1" "$dropin"
    as_root systemctl daemon-reload || true
    svc_enable sddm.service || { warn "Không bật được sddm.service"; return 1; }
}
