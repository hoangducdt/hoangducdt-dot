# shellcheck shell=bash
# title: OneDrive
# desc: Toàn bộ OneDrive trong thư mục nhà: tệp chỉ tải khi mở, giữ trên máy khi cần (đăng nhập trong Cài đặt).
# desc[en]: All of OneDrive in your home folder: files download only when opened, kept on this computer when you want (sign in from Settings).
# desc[zh]: 整个 OneDrive 位于主文件夹中：文件仅在打开时下载，需要时可保留在本机（在“设置”中登录）。
# detail: OneDrive của shell: ổ ~/OneDrive, biểu tượng trên khay, menu trong Nautilus; đăng nhập tài khoản Microsoft trong Cài đặt
# title[en]: OneDrive
# detail[en]: The shell's OneDrive: the ~/OneDrive drive, a tray icon, a menu in Nautilus; sign in to your Microsoft account in Settings
# title[zh]: OneDrive
# detail[zh]: 桌面外壳自带的 OneDrive：~/OneDrive 驱动器、托盘图标、Nautilus 菜单；在“设置”中登录 Microsoft 账户
# default: off
# group: Riêng của máy

# The shell's own OneDrive (hoangducdt-sell 6.159): its group "onedrive" — the packages its installer
# lists for it, then built for this user by its scripts/onedrive-build.sh (no root) and turned on.
# 20-sell leaves the group to this module (SELL_GROUPS_OWNED), so OneDrive comes only when picked.
# What this module put on a machine before (the older OneDrive: the onedrive client run by OneDriveGUI
# or its user unit, an rclone mount of all of OneDrive) turned off — both would sync the same drive
# beside Sell's. Their sign-ins, settings and synced folder stay (the user's files); the packages stay.
onedrive_old_off() {
    local u f="$HOME/.config/niri/cfg/autostart.local.kdl"
    for u in onedrive.service rclone-onedrive.service; do
        systemctl --user is-enabled --quiet "$u" 2>/dev/null || systemctl --user is-active --quiet "$u" 2>/dev/null || continue
        systemctl --user disable --now "$u" 2>/dev/null || true
    done
    lines_set "$f" onedrivegui
    return 0
}

main() {
    local dir="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}" pk
    # (a dry run's plan comes before the shell is downloaded: what would be done, nothing asked of it)
    if dry; then
        echo "[dry-run] pkg_install <$dir/scripts/install.sh --list onedrive>; $dir/scripts/onedrive-build.sh; systemctl --user enable sell-onedrive.service; tắt OneDrive cũ (onedrive.service, rclone-onedrive.service, OneDriveGUI)"
        return 0
    fi
    if [ ! -f "$dir/scripts/onedrive-build.sh" ]; then
        warn "OneDrive: chưa có shell (mục Sell) — bỏ qua"; return 1
    fi
    # (the shell's clone is the user's: its list read off the sudo ticket — lib/trust.sh)
    pk="$(untrusted bash "$dir/scripts/install.sh" --list onedrive 2>/dev/null | grep -E '^[a-z0-9][a-z0-9.+_-]*$')" || pk=""
    [ -n "$pk" ] || { warn "OneDrive: shell không có nhóm onedrive — cập nhật shell rồi chạy lại"; return 1; }
    # shellcheck disable=SC2086  # (package names: one word each)
    pkg_install $pk || return 1
    untrusted bash "$dir/scripts/onedrive-build.sh" >/dev/null || { soft_fail "OneDrive: chưa build được — Cài đặt → Ổ mạng & OneDrive"; return 0; }
    systemctl --user enable sell-onedrive.service 2>/dev/null \
        || soft_fail "OneDrive: chưa bật được — bật trong Cài đặt → Ổ mạng & OneDrive"
    onedrive_old_off
    # (enabled, not started: the installer runs before the session — sell audit 6.159.10 R3-11)
    # (signing in needs a browser and the person: a step the shell shows until done — audit 11 R4#4)
    next_step sell-onedrive-login
    info "OneDrive: đã cài, chạy từ lần đăng nhập niri tới. Đăng nhập tài khoản: biểu tượng OneDrive trên khay, hoặc Cài đặt → Ổ mạng & OneDrive"
    return 0
}
