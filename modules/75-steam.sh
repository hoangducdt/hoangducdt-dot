# shellcheck shell=bash
# title: Thư viện Steam
# desc: Cho Steam biết các thư mục game sẵn có trên ổ khác.
# desc[en]: Tells Steam about game folders you already have on other drives.
# desc[zh]: 让 Steam 识别其他磁盘上已有的游戏文件夹。
# detail: Khai báo các thư mục thư viện game (chọn từng thư mục rồi thêm vào danh sách) trước khi Steam chạy lần đầu
# title[en]: Steam libraries
# detail[en]: Declares the game library folders (pick each folder and add it to the list) before Steam runs for the first time
# title[zh]: Steam 游戏库
# detail[zh]: 在 Steam 首次运行前声明游戏库文件夹（逐个选择文件夹并加入列表）
# default: off
# group: Riêng của máy
# option: STEAM_LIBS | dirs | $STEAM_LIBS | Các thư mục thư viện game
# option: STEAM_DEFAULT_LIBRARY | dir | $STEAM_DEFAULT_LIBRARY | Thư viện mặc định khi cài game mới
# label[en]: STEAM_LIBS | Game library folders
# label[en]: STEAM_DEFAULT_LIBRARY | Default library for new games
# label[zh]: STEAM_LIBS | 游戏库文件夹
# label[zh]: STEAM_DEFAULT_LIBRARY | 新游戏的默认库
# hint: STEAM_LIBS | Các thư mục game Steam đã có sẵn (vd trên ổ dữ liệu, từ lần cài trước) để Steam nhận lại game mà không tải lại.
# hint[en]: STEAM_LIBS | Steam game folders you already have (e.g. on a data drive, from before) so Steam finds the games without downloading them again.
# hint[zh]: STEAM_LIBS | 已有的 Steam 游戏文件夹（如数据盘上、之前安装的），让 Steam 直接识别游戏而无需重新下载。
# hint: STEAM_DEFAULT_LIBRARY | Game mới cài vào đây — chọn ổ lớn, nhanh (chưa có trong danh sách trên thì tự thêm).
# hint[en]: STEAM_DEFAULT_LIBRARY | New games install here — pick a large, fast drive (added to the list above if missing).
# hint[zh]: STEAM_DEFAULT_LIBRARY | 新游戏安装到这里——请选择容量大、速度快的磁盘（不在上方列表中则自动加入）。
main() {
    [ -n "${STEAM_LIBS:-}${STEAM_DEFAULT_LIBRARY:-}" ] || { info "Chưa nhập thư mục thư viện nào — bỏ qua."; return 0; }
    if dry; then echo "[dry-run] scripts/steam-libraries.sh"; return 0; fi
    # 75: Steam is running (it writes its files over on exit) — nothing done, so a warning, not "ok"
    local rc=0
    bash "$DOT/scripts/steam-libraries.sh" || rc=$?
    [ "$rc" != 75 ] || { soft_fail "Steam đang chạy — thoát Steam rồi chạy lại: install.sh --repair steam"; return 0; }
    return "$rc"
}
