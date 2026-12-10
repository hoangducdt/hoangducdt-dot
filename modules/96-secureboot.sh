# shellcheck shell=bash
# title: Secure Boot (khoá riêng)
# desc: Bật Secure Boot bằng khoá của chính máy này (sbctl): firmware chỉ khởi động hệ thống đã ký.
# desc[en]: Secure Boot with this machine's own keys (sbctl): the firmware boots only what is signed.
# desc[zh]: 使用本机自己的密钥启用安全启动（sbctl）：固件只启动已签名的系统。
# detail: chỉ khi firmware ở Setup Mode (xoá khoá Secure Boot trong firmware trước); nạp kèm khoá Microsoft (ROM card đồ hoạ), ký bootloader + kernel, pacman tự ký lại khi cập nhật
# title[en]: Secure Boot (own keys)
# detail[en]: only when the firmware is in Setup Mode (clear the Secure Boot keys in the firmware first); Microsoft's keys enrolled too (graphics card ROMs), bootloader + kernels signed, re-signed by pacman on updates
# title[zh]: 安全启动（自有密钥）
# detail[zh]: 仅当固件处于 Setup Mode 时（先在固件中清除安全启动密钥）；同时登记 Microsoft 密钥（显卡 ROM），签名引导程序和内核，更新时由 pacman 自动重新签名
# warn: Chỉ dùng khi bạn biết vào firmware (BIOS) để tắt Secure Boot nếu máy không khởi động được.
# warn[en]: Only if you know how to get into the firmware (BIOS) to turn Secure Boot off should the machine not start.
# warn[zh]: 仅当你知道如何进入固件（BIOS）在无法启动时关闭安全启动时才使用。
# default: off
# group: Hệ thống
main() {
    # (5.7 C4) the firmware's state from sbctl itself; nothing enrolled outside Setup Mode
    [ -d "${DOT_EFI:-/sys/firmware/efi}" ] || { info "Máy không khởi động UEFI — bỏ qua Secure Boot"; return 0; }
    # not in Setup Mode (the firmware's own variable) and no keys of our own: nothing sbctl could do —
    # not installed at all (its pacman hook printed "not signing!" at every transaction, audit 4 R4#F7)
    local sm="${DOT_EFI:-/sys/firmware/efi}/efivars/SetupMode-8be4df61-93ca-11d2-aa0d-00e098032b8c"
    local keys="${DOT_SBCTL_KEYS:-}"
    [ -n "$keys" ] || for keys in /var/lib/sbctl/keys /usr/share/secureboot/keys; do [ -d "$keys" ] && break; done
    # UEFI without any Secure Boot variable (OVMF without secboot, old firmware): nothing to enroll in
    # (sbctl was installed and the firmware called "vendor keys present" — audit 6 R3#BK5-L1)
    if [ -d "${DOT_EFI:-/sys/firmware/efi}/efivars" ] && ! [ -e "$sm" ] && ! [ -d "$keys" ]; then
        soft_fail "Secure Boot: firmware không hỗ trợ Secure Boot (không có biến SetupMode) — bỏ qua"
        return 0
    fi
    if [ -r "$sm" ] && [ "$(od -An -tu1 -j4 -N1 "$sm" 2>/dev/null | tr -d ' ')" = 0 ] && ! [ -d "$keys" ]; then
        soft_fail "Secure Boot: firmware không ở Setup Mode — muốn dùng khoá riêng: vào firmware xoá khoá Secure Boot (Setup Mode), rồi chạy: install.sh --repair secureboot"
        return 0
    fi
    pkg_install sbctl || return 1
    local st setup on own f unsigned=()
    st="$(sbctl status --json 2>/dev/null)"   # (no root needed to read it)
    setup=$(grep -o '"setup_mode": *[a-z]*' <<< "$st" | grep -c true); on=$(grep -o '"secure_boot": *[a-z]*' <<< "$st" | grep -c true)
    own=$(grep -o '"installed": *[a-z]*' <<< "$st" | grep -c true)
    sb_sign_all() {
        mapfile -t unsigned < <(sudo sbctl verify 2>/dev/null | sed -n 's/^[^/]*\(\/[^ ]*\) is not signed.*/\1/p')
        for f in "${unsigned[@]}"; do as_root sbctl sign -s "$f" || soft_fail "Không ký được %1" "$f"; done
    }
    if [ "$setup" = 1 ]; then
        info "Firmware ở Setup Mode: tạo khoá riêng, nạp kèm khoá Microsoft, ký bootloader và kernel"
        [ "$own" = 1 ] || as_root sbctl create-keys || { warn "sbctl create-keys lỗi"; return 1; }
        as_root sbctl enroll-keys -m || { warn "sbctl enroll-keys lỗi — firmware giữ nguyên"; return 1; }
        sb_sign_all
        info "Xong: vào firmware (BIOS) bật Secure Boot. Không khởi động được thì tắt nó lại ở đó."
    elif [ "$own" = 1 ]; then
        info "Secure Boot dùng khoá riêng: ký các tệp còn thiếu chữ ký"
        sb_sign_all
    else
        local st; if [ "$on" = 1 ]; then st="$(t "đang bật với khoá của hãng")"; else st="$(t "đang tắt, có khoá của hãng")"; fi
        soft_fail "Secure Boot: firmware không ở Setup Mode (%1) — muốn dùng khoá riêng: vào firmware xoá khoá Secure Boot (Setup Mode), rồi chạy: install.sh --repair secureboot" "$st"
    fi
    return 0
}
