# shellcheck shell=bash
# title: Cảm biến vân tay
# desc: Có đầu đọc vân tay thì cài fprintd để mở màn khoá của shell bằng vân tay.
# desc[en]: With a fingerprint reader, installs fprintd so the shell's lock screen opens with a fingerprint.
# desc[zh]: 检测到指纹读取器时安装 fprintd，以便用指纹解锁 shell 的锁屏。
# detail: Chỉ khi máy có đầu đọc vân tay libfprint hỗ trợ (theo mã USB trong danh sách của systemd, hoặc lsusb ghi "Fingerprint"); không có thì không cài gì. Đăng ký / xoá ngón: Cài đặt của shell → Thông báo & Nguồn (hoặc fprintd-enroll). Mật khẩu vẫn dùng được như cũ
# title[en]: Fingerprint reader
# detail[en]: Only when the machine has a fingerprint reader libfprint supports (by its USB id in systemd's list, or named "Fingerprint" by lsusb); otherwise nothing is installed. Enrol / delete fingers: the shell's Settings → Notifications & power (or fprintd-enroll). The password still works as before
# title[zh]: 指纹读取器
# detail[zh]: 仅当本机有 libfprint 支持的指纹读取器（按 systemd 列表中的 USB ID，或 lsusb 名称含 "Fingerprint"）时安装；否则不安装任何东西。录入/删除手指：shell 的设置 → 通知与电源（或 fprintd-enroll）。密码仍可照常使用
# default: auto
# group: Hệ thống

# A reader libfprint supports: the plugged USB devices' ids (sysfs) against libfprint's list as systemd
# ships it (60-autosuspend-fingerprint-reader.hwdb, up to "Known unsupported devices") — usb.ids names
# only some readers, most ELAN (04f3) / Synaptics (06cb) ones show as the vendor alone (audit 7 R3#H2).
# Then lsusb: a device named a fingerprint reader, or a vendor that makes only readers (a reader newer
# than the list). DOT_SYS / DOT_HWDB: tests.
fp_reader() {
    local hwdb="${DOT_HWDB:-/usr/lib/udev/hwdb.d/60-autosuspend-fingerprint-reader.hwdb}" ids="" d v p
    if [ -r "$hwdb" ]; then
        ids="$(sed -n '/Known unsupported/q; s/^usb:v\([0-9A-Fa-f]\{4\}\)p\([0-9A-Fa-f]\{4\}\)\*.*/\1:\2/p' "$hwdb" | tr 'a-f' 'A-F')"
        for d in "${DOT_SYS:-/sys}"/bus/usb/devices/*; do
            [ -r "$d/idVendor" ] && [ -r "$d/idProduct" ] || continue
            v="$(tr 'a-f' 'A-F' <"$d/idVendor")"; p="$(tr 'a-f' 'A-F' <"$d/idProduct")"
            printf '%s\n' "$ids" | grep -qx "$v:$p" && return 0
        done
    fi
    command -v lsusb >/dev/null && lsusb 2>/dev/null | grep -qiE 'fingerprint|ID (27c6|10a5|138a|1c7a|147e|2808):'
}
detect() { fp_reader; }

main() {
    # sell 5.84: the lock screen runs pam_fprintd (its own PAM file) when fprintd has an enrolled finger.
    if ! fp_reader; then
        info "Không thấy cảm biến vân tay: không cài fprintd"
        return 0
    fi
    # python-gobject: Settings deletes one finger over D-Bus (sell scripts/fprint-delete-finger.py, 5.87)
    pkg_install fprintd python-gobject || return 1
    info "Đăng ký vân tay: Cài đặt → Thông báo & Nguồn (hoặc fprintd-enroll)"
    # (a step the shell shows until a finger is enrolled — audit 7 R4#F9)
    next_step fingerprint-enroll
    return 0
}
