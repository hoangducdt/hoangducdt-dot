# shellcheck shell=bash
# title: OneDrive
# desc: Toàn bộ OneDrive trong thư mục nhà: tệp chỉ tải khi mở, giữ trên máy khi cần (đăng nhập trong Cài đặt).
# desc[en]: All of OneDrive in your home folder: files download only when opened, kept on this computer when you want (sign in from Settings).
# desc[zh]: 整个 OneDrive 位于主文件夹中：文件仅在打开时下载，需要时可保留在本机（在“设置”中登录）。
# detail: OneDrive của shell: thư mục ~/OneDrive hoặc nơi bạn chọn, biểu tượng trên khay, menu trong Nautilus; đăng nhập tài khoản Microsoft trong Cài đặt
# title[en]: OneDrive
# detail[en]: The shell's OneDrive: the ~/OneDrive folder or one you pick, a tray icon, a menu in Nautilus; sign in to your Microsoft account in Settings
# title[zh]: OneDrive
# detail[zh]: 桌面外壳自带的 OneDrive：~/OneDrive 或你选择的文件夹、托盘图标、Nautilus 菜单；在“设置”中登录 Microsoft 账户
# option: ONEDRIVE_DIR | dir | | Thư mục OneDrive (trống = ~/OneDrive)
# label[en]: ONEDRIVE_DIR | OneDrive folder (empty = ~/OneDrive)
# label[zh]: ONEDRIVE_DIR | OneDrive 文件夹（留空 = ~/OneDrive）
# hint: ONEDRIVE_DIR | Chọn ổ và một thư mục trống; tệp OneDrive hiện ra ở đó, dữ liệu tải về nằm trên ổ đó. Đổi lại được trong Cài đặt.
# hint[en]: ONEDRIVE_DIR | Pick a drive and an empty folder; your OneDrive files show there and what is downloaded is kept on that drive. Settings can change it later.
# hint[zh]: ONEDRIVE_DIR | 选择磁盘和一个空文件夹，OneDrive 文件将显示在那里，下载的数据也保存在该磁盘上。之后可在“设置”中更改。
# default: off
# group: Riêng của máy

# The shell's own OneDrive (hoangducdt-sell 6.159): its group "onedrive" — the packages its installer
# lists for it, then built for this user by its scripts/onedrive-build.sh (no root) and turned on
# (lib/clouddrive.sh, shared with 78-gdrive).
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
    local rc=0
    cloud_drive onedrive OneDrive "${ONEDRIVE_DIR:-}" || rc=$?
    if dry; then echo "[dry-run] tắt OneDrive cũ (onedrive.service, rclone-onedrive.service, OneDriveGUI)"; return 0; fi
    [ "$rc" = 1 ] && return 1
    [ "$rc" = 2 ] && return 0 # (said: it goes on in Settings)
    onedrive_old_off
    next_step sell-onedrive-login
}
