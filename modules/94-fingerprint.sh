# shellcheck shell=bash
# title: Cảm biến vân tay
# desc: Có đầu đọc vân tay thì cài fprintd để mở màn khoá của shell bằng vân tay.
# desc[en]: With a fingerprint reader, installs fprintd so the shell's lock screen opens with a fingerprint.
# desc[zh]: 检测到指纹读取器时安装 fprintd，以便用指纹解锁 shell 的锁屏。
# detail: Chỉ khi lsusb thấy đầu đọc vân tay (tên có "Fingerprint" hoặc hãng Goodix, FPC, Validity, Egis, UPEK, FocalTech); không thấy thì không cài gì. Đăng ký / xoá ngón: Cài đặt của shell → Thông báo & Nguồn (hoặc fprintd-enroll). Mật khẩu vẫn dùng được như cũ
# title[en]: Fingerprint reader
# detail[en]: Only when lsusb shows a fingerprint reader (named "Fingerprint", or made by Goodix, FPC, Validity, Egis, UPEK, FocalTech); otherwise nothing is installed. Enrol / delete fingers: the shell's Settings → Notifications & power (or fprintd-enroll). The password still works as before
# title[zh]: 指纹读取器
# detail[zh]: 仅当 lsusb 显示指纹读取器（名称含 "Fingerprint"，或厂商为 Goodix、FPC、Validity、Egis、UPEK、FocalTech）时安装；否则不安装任何东西。录入/删除手指：shell 的设置 → 通知与电源（或 fprintd-enroll）。密码仍可照常使用
# default: on
# group: Hệ thống
main() {
    # sell 5.84: the lock screen runs pam_fprintd (its own PAM file) when fprintd has an enrolled finger.
    # USB vendors that make only fingerprint readers; Synaptics / ELAN also make touchpads, so they count
    # only when lsusb names the device a fingerprint reader.
    local usb
    if ! command -v lsusb >/dev/null; then info "Không có lsusb (usbutils): bỏ qua dò cảm biến vân tay"; return 0; fi
    usb="$(lsusb 2>/dev/null)"
    if ! printf '%s\n' "$usb" | grep -qiE 'fingerprint|ID (27c6|10a5|138a|1c7a|147e|2808):'; then
        info "Không thấy cảm biến vân tay: không cài fprintd"
        return 0
    fi
    # python-gobject: Settings deletes one finger over D-Bus (sell scripts/fprint-delete-finger.py, 5.87)
    pkg_install fprintd python-gobject || return 1
    info "Đăng ký vân tay: Cài đặt → Thông báo & Nguồn (hoặc fprintd-enroll)"
    return 0
}
