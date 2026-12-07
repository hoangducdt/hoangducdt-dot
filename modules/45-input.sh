# shellcheck shell=bash
# title: Bộ gõ tiếng Việt Lotus
# desc: Gõ tiếng Việt bằng bộ gõ Lotus.
# desc[en]: Type Vietnamese with the Lotus input method.
# desc[zh]: 使用 Lotus 输入法输入越南语。
# detail: fcitx5 + Lotus (udev, uinput, fcitx5-lotus-server); biến môi trường đã có trong niri/cfg/misc.kdl
# title[en]: Lotus Vietnamese input
# detail[en]: fcitx5 + Lotus (udev, uinput, fcitx5-lotus-server); the environment variables are already in niri/cfg/misc.kdl
# title[zh]: Lotus 越南语输入法
# detail[zh]: fcitx5 + Lotus（udev、uinput、fcitx5-lotus-server）；环境变量已写在 niri/cfg/misc.kdl 中
# warn: Lotus chạy một dịch vụ hệ thống đọc bàn phím và gửi phím (/dev/uinput) — cần để gõ tiếng Việt mọi nơi.
# warn[en]: Lotus runs a system service that reads the keyboard and sends keys (/dev/uinput) — needed to type Vietnamese everywhere.
# warn[zh]: Lotus 运行一个读取键盘并发送按键（/dev/uinput）的系统服务——用于在任何地方输入越南语。
# default: on
# group: Hệ thống
main() {
    pkg_install fcitx5-lotus-bin || return 1
    as_root udevadm control --reload-rules
    as_root udevadm trigger
    as_root modprobe uinput
    local svc="fcitx5-lotus-server@$USER.service"
    svc_enable --now "$svc" || { as_root systemd-sysusers && svc_enable --now "$svc"; } || soft_fail "Không bật được %1" "$svc"
    if pacman -Q ibus >/dev/null 2>&1; then warn "Máy đang có IBus — nên gỡ để khỏi xung đột với Fcitx5: paru -Rns ibus"; fi
    return 0
}
