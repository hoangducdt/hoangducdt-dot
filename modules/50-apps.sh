# shellcheck shell=bash
# title: Ứng dụng
# desc: Trình duyệt, chat, ghi màn hình, xem video, chỉnh ảnh… — chọn từng phần mềm bên dưới.
# desc[en]: Browsers, chat, screen recording, video, image editing… — pick each program below.
# desc[zh]: 浏览器、聊天、录屏、视频、图片编辑…——可在下方逐个选择。
# detail: Brave, Edge, Discord, Claude, OBS, VLC, GIMP, Inkscape, Krita (+ G'MIC), GitHub Desktop, Ghost Downloader (packages/apps.txt)
# title[en]: Applications
# detail[en]: Brave, Edge, Discord, Claude, OBS, VLC, GIMP, Inkscape, Krita (+ G'MIC), GitHub Desktop, Ghost Downloader (packages/apps.txt)
# title[zh]: 应用程序
# detail[zh]: Brave、Edge、Discord、Claude、OBS、VLC、GIMP、Inkscape、Krita（+ G'MIC）、GitHub Desktop、Ghost Downloader（packages/apps.txt）
# default: on
# group: Ứng dụng
# option: PKGS_APPS | packages:apps | all | Phần mềm
# label[en]: PKGS_APPS | Programs
# label[zh]: PKGS_APPS | 软件
# hint: PKGS_APPS | Bỏ chọn phần mềm bạn không cần; chọn "Cài tất cả" để cài hết.
# hint[en]: PKGS_APPS | Untick what you don't need; "Install all" installs everything.
# hint[zh]: PKGS_APPS | 取消勾选不需要的软件；选择“全部安装”即全部安装。
main() {
    local list
    mapfile -t list < <(picked apps "${PKGS_APPS-all}")
    pkg_install "${list[@]}" || return 1
    # started at login (minimised, in the tray) — Discord once it was signed in to (its profile):
    # before, it opens the browser at its sign-in page over the shell at the first login (audit 10 R4#1)
    [[ " ${list[*]} " == *" discord "* ]] && autostart_add discord "[ -d ~/.config/discord/'Local Storage' ] && exec discord --start-minimized"
    [[ " ${list[*]} " == *" ghost-downloader-git "* ]] && autostart_add ghost-downloader "exec ghost-downloader --silence"
    return 0
}
