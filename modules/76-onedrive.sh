# shellcheck shell=bash
# title: OneDrive
# desc: Đồng bộ thư mục với OneDrive và mở toàn bộ OneDrive như một ổ đĩa (cần đăng nhập Microsoft).
# desc[en]: Syncs folders with OneDrive and opens all of OneDrive as a drive (needs a Microsoft sign-in).
# desc[zh]: 与 OneDrive 同步文件夹，并将整个 OneDrive 作为磁盘打开（需要登录 Microsoft）。
# detail: Đồng bộ hai chiều các thư mục chọn (abraunegg/onedrive) + rclone mount toàn bộ; cần đăng nhập Microsoft
# title[en]: OneDrive
# detail[en]: Two-way sync of chosen folders (abraunegg/onedrive) + an rclone mount of everything; needs a Microsoft sign-in
# title[zh]: OneDrive
# detail[zh]: 双向同步所选文件夹（abraunegg/onedrive）+ 用 rclone 挂载全部内容；需要登录 Microsoft 账户
# default: off
# group: Riêng của máy
# option: ONEDRIVE_SYNC_DIR | dir | $ONEDRIVE_SYNC_DIR | Thư mục OneDrive trên máy (đồng bộ hai chiều)
# option: ONEDRIVE_SYNC_FOLDERS | text | $ONEDRIVE_SYNC_FOLDERS | Thư mục OneDrive luôn có trên máy (cách nhau bằng ";")
# option: ONEDRIVE_DRIVE_ID | text | $ONEDRIVE_DRIVE_ID | Mã ổ OneDrive (thường để trống)
# option: ONEDRIVE_MOUNT | dir | $ONEDRIVE_MOUNT | Nơi mở toàn bộ OneDrive như một ổ đĩa
# option: ONEDRIVE_CACHE | dir | $ONEDRIVE_CACHE | Thư mục tạm của ổ OneDrive
# label[en]: ONEDRIVE_SYNC_DIR | OneDrive folder on this computer (two-way sync)
# label[en]: ONEDRIVE_SYNC_FOLDERS | OneDrive folders always on this computer (separated by ";")
# label[en]: ONEDRIVE_DRIVE_ID | OneDrive drive ID (usually empty)
# label[en]: ONEDRIVE_MOUNT | Where all of OneDrive opens like a drive
# label[en]: ONEDRIVE_CACHE | Temporary folder for the OneDrive drive
# label[zh]: ONEDRIVE_SYNC_DIR | 本机上的 OneDrive 文件夹（双向同步）
# label[zh]: ONEDRIVE_SYNC_FOLDERS | 始终保留在本机的 OneDrive 文件夹（以 ";" 分隔）
# label[zh]: ONEDRIVE_DRIVE_ID | OneDrive 驱动器 ID（通常留空）
# label[zh]: ONEDRIVE_MOUNT | 像磁盘一样打开整个 OneDrive 的位置
# label[zh]: ONEDRIVE_CACHE | OneDrive 磁盘的临时文件夹
# hint: ONEDRIVE_SYNC_DIR | Bản sao thật trên máy của các thư mục OneDrive ở ô dưới: dùng được cả khi mất mạng, sửa ở đây thì OneDrive đổi theo và ngược lại. Chiếm đúng dung lượng các thư mục đó — đặt trên ổ còn nhiều chỗ.
# hint[en]: ONEDRIVE_SYNC_DIR | A real copy on this computer of the OneDrive folders below: usable offline, changes here go to OneDrive and back. Takes those folders' full size — put it on a drive with room.
# hint[zh]: ONEDRIVE_SYNC_DIR | 下方 OneDrive 文件夹在本机的真实副本：离线可用，此处修改会同步到 OneDrive，反之亦然。占用这些文件夹的全部空间——请放在空间充足的磁盘上。
# hint: ONEDRIVE_SYNC_FOLDERS | Những thư mục trên OneDrive luôn giữ sẵn trên máy (vd Documents;Pictures/Phone). Các thư mục khác vẫn mở được ở ô "Nơi mở toàn bộ OneDrive" bên dưới mà không tốn chỗ.
# hint[en]: ONEDRIVE_SYNC_FOLDERS | The OneDrive folders always kept on this computer (e.g. Documents;Pictures/Phone). Other folders still open from "Where all of OneDrive opens" below without taking space.
# hint[zh]: ONEDRIVE_SYNC_FOLDERS | 始终保留在本机的 OneDrive 文件夹（如 Documents;Pictures/Phone）。其他文件夹仍可从下方“像磁盘一样打开整个 OneDrive 的位置”打开，不占空间。
# hint: ONEDRIVE_DRIVE_ID | Chỉ cần khi tài khoản có nhiều ổ OneDrive. Để trống: lúc đăng nhập sẽ tự hỏi.
# hint[en]: ONEDRIVE_DRIVE_ID | Only needed when the account has several OneDrive drives. Leave empty: it is asked at sign-in.
# hint[zh]: ONEDRIVE_DRIVE_ID | 仅当账户有多个 OneDrive 驱动器时需要。留空：登录时会询问。
# hint: ONEDRIVE_MOUNT | Toàn bộ OneDrive hiện ra ở đây như một ổ đĩa, tệp chỉ tải về khi mở (không tốn chỗ). Chọn một thư mục trống, thường trong thư mục nhà.
# hint[en]: ONEDRIVE_MOUNT | All of OneDrive shows up here like a drive; files download only when opened (no space used). Pick an empty folder, usually in your home folder.
# hint[zh]: ONEDRIVE_MOUNT | 整个 OneDrive 会像磁盘一样显示在这里，文件仅在打开时下载（不占空间）。请选择一个空文件夹，通常在主文件夹中。
# hint: ONEDRIVE_CACHE | Nơi giữ tạm các tệp vừa mở từ ổ OneDrive ở trên (vài GB). Nên đặt trên SSD cho nhanh.
# hint[en]: ONEDRIVE_CACHE | Where files just opened from the OneDrive mount above are kept for a while (a few GB). An SSD makes it faster.
# hint[zh]: ONEDRIVE_CACHE | 临时保存从上方 OneDrive 挂载打开过的文件（几 GB）。放在 SSD 上更快。
main() {
    pkg_install onedrive-abraunegg onedrivegui rclone || return 1
    # the picked folders: created when missing (as the user; sudo only outside a writable parent)
    local d
    for d in "${ONEDRIVE_SYNC_DIR:-}" "${ONEDRIVE_MOUNT:-}" "${ONEDRIVE_CACHE:-}"; do
        [ -n "$d" ] && [ ! -d "$d" ] || continue
        # never a system folder: one made by root there and given to this user (a systemd drop-in
        # folder…) would let this user's files run as root (audit 4 R2#7)
        if [[ "$d" != /* || "$d" =~ (^|/)\.\.?(/|$) ]] || system_dir "$d"; then
            warn "OneDrive: bỏ qua thư mục %1 — không dùng thư mục hệ thống (chọn trong thư mục nhà hoặc trên ổ)" "$d"; continue
        fi
        # a drive not mounted (yet): never a folder on the root disk in its place
        if drive_unmounted "$d"; then warn "OneDrive: ổ chứa %1 chưa được gắn — chưa tạo thư mục (gắn ổ rồi chạy %2/scripts/onedrive.sh)" "$d" "${DOT_REPO:-$DOT}"; continue; fi
        if dry; then echo "[dry-run] mkdir -p $d"
        elif mkdir -p "$d" 2>/dev/null; then info "+ %1" "$d"
        else as_root mkdir -p "$d"; as_root chown "$USER:" "$d"; fi
    done
    # the client config + a OneDriveGUI profile pointing at it: OneDriveGUI lists the account at
    # once, only the Microsoft sign-in is left (its Login button)
    bash "$DOT/scripts/onedrive-profile.sh" || warn "OneDrive: chưa tạo được profile — chạy %1/scripts/onedrive.sh" "${DOT_REPO:-$DOT}"
    # Signing in needs a browser and the keyboard: never during the install (under cage there is
    # neither, and the install would wait forever). It is the first thing to do on the desktop.
    # the sync tray icon at login; OneDriveGUI writes its settings back on exit, so right before it
    # starts: minimised (or its window pops up at every login) and its debug log off (on by its
    # defaults: ~60 MB of log per sync cycle in /tmp, a core busy ~30 s every ~5 min — audit 5 R5#2;
    # the same edit as scripts/onedrive-profile.sh) — once signed in (the client's refresh_token):
    # before, its window at the first login (audit 10 R4#1); the sign-in itself is a step left to do
    autostart_add onedrivegui "[ -s ~/.config/onedrive/refresh_token ] || exit 0; sed -i -e /^start_minimized/s/False/True/ -e /^show_debug/s/True/False/ -e /^save_debug/s/True/False/ -e /^debug_level/s/DEBUG/INFO/ ~/.config/onedrive-gui/gui_settings 2>/dev/null; exec onedrivegui"
    # both left for the desktop: the shell lists them (Settings → About → Left to do after the install)
    next_step onedrive-login
    next_step onedrive-mount
    info "OneDrive: đã cài, tạo thư mục và profile. Sau khi vào desktop: Cài đặt → Giới thiệu → Việc còn lại (OneDriveGUI → Login; ổ rclone: %1/scripts/onedrive.sh --mount-only)" "${DOT_REPO:-$DOT}"
    return 0
}
