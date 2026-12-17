# shellcheck shell=bash
# title: Đèn RGB
# desc: Điều khiển đèn RGB / ARGB của bo mạch chủ, RAM, quạt, chuột, bàn phím, tai nghe.
# desc[en]: Control the RGB / ARGB lighting of the motherboard, RAM, fans, mouse, keyboard, headset.
# desc[zh]: 控制主板、内存、风扇、鼠标、键盘、耳机的 RGB / ARGB 灯光。
# detail: OpenRGB (quy tắc udev cho thiết bị), module i2c-dev mỗi lần khởi động (RAM / bo mạch chủ qua SMBus); chọn hiệu ứng trong Cài đặt → Đèn RGB của shell
# title[en]: RGB lighting
# detail[en]: OpenRGB (udev rules for the devices), the i2c-dev module at every boot (RAM / motherboards on SMBus); pick the effects in the shell's Settings → RGB lighting
# title[zh]: RGB 灯光
# detail[zh]: OpenRGB（设备的 udev 规则），每次启动加载 i2c-dev 模块（通过 SMBus 的内存 / 主板）；在 shell 的 设置 → RGB 灯光 中选择灯效
# default: off
# group: Hệ thống
main() {
    pkg_install openrgb || return 1
    # RAM sticks and most motherboard controllers sit on the SMBus: OpenRGB reaches them through
    # /dev/i2c-* (the package's udev rules give the logged-in user access)
    printf 'i2c-dev\n' | root_write /etc/modules-load.d/hoangducdt-i2c-dev.conf || soft_fail "Không ghi được %1" /etc/modules-load.d/hoangducdt-i2c-dev.conf
    as_root modprobe i2c-dev || soft_fail "Không nạp được module %1" i2c-dev
    as_root udevadm control --reload-rules
    as_root udevadm trigger
    # the shell's switch stays the user's: OpenRGB probes the SMBus when it starts (sell docs/6.143)
    info "Bật và chọn hiệu ứng trong Cài đặt → Đèn RGB của shell"
    return 0
}
