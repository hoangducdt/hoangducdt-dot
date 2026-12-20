# shellcheck shell=bash
# title: Google Drive
# desc: Toàn bộ Google Drive trong một thư mục: tệp chỉ tải khi mở, giữ trên máy khi cần (đăng nhập trong Cài đặt).
# desc[en]: All of Google Drive in a folder: files download only when opened, kept on this computer when you want (sign in from Settings).
# desc[zh]: 整个 Google Drive 位于一个文件夹中：文件仅在打开时下载，需要时可保留在本机（在“设置”中登录）。
# detail: Google Drive của shell: thư mục ~/GoogleDrive hoặc nơi bạn chọn, biểu tượng trên khay, menu trong Nautilus; Docs / Sheets / Slides là liên kết mở trình duyệt; cần tệp ứng dụng Google của bạn (chọn trong Cài đặt)
# title[en]: Google Drive
# detail[en]: The shell's Google Drive: the ~/GoogleDrive folder or one you pick, a tray icon, a menu in Nautilus; Docs / Sheets / Slides are links that open in the browser; needs your Google application file (chosen in Settings)
# title[zh]: Google Drive
# detail[zh]: 桌面外壳自带的 Google Drive：~/GoogleDrive 或你选择的文件夹、托盘图标、Nautilus 菜单；Docs / Sheets / Slides 为在浏览器中打开的链接；需要你的 Google 应用文件（在“设置”中选择）
# option: GDRIVE_DIR | dir | | Thư mục Google Drive (trống = ~/GoogleDrive)
# label[en]: GDRIVE_DIR | Google Drive folder (empty = ~/GoogleDrive)
# label[zh]: GDRIVE_DIR | Google Drive 文件夹（留空 = ~/GoogleDrive）
# hint: GDRIVE_DIR | Chọn ổ và một thư mục trống; tệp Google Drive hiện ra ở đó, dữ liệu tải về nằm trên ổ đó. Đổi lại được trong Cài đặt.
# hint[en]: GDRIVE_DIR | Pick a drive and an empty folder; your Google Drive files show there and what is downloaded is kept on that drive. Settings can change it later.
# hint[zh]: GDRIVE_DIR | 选择磁盘和一个空文件夹，Google Drive 文件将显示在那里，下载的数据也保存在该磁盘上。之后可在“设置”中更改。
# default: off
# group: Riêng của máy

# The shell's own Google Drive (hoangducdt-sell 6.160): the same program as OneDrive, a service of its own
# (lib/clouddrive.sh). 20-sell leaves the group to this module (SELL_GROUPS_OWNED).
main() {
    local rc=0
    cloud_drive gdrive "Google Drive" "${GDRIVE_DIR:-}" || rc=$?
    dry && return 0
    [ "$rc" = 1 ] && return 1
    [ "$rc" = 2 ] && return 0 # (said: it goes on in Settings)
    next_step sell-gdrive-login
}
