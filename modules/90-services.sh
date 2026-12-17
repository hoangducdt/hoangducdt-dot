# shellcheck shell=bash
# title: Dịch vụ hệ thống
# desc: Bật mạng, Bluetooth, chế độ tiết kiệm pin và tường lửa.
# desc[en]: Turns on networking, Bluetooth, power profiles and the firewall.
# desc[zh]: 启用网络、蓝牙、电源模式和防火墙。
# detail: Bật NetworkManager, bluetooth, power-profiles, ufw (tường lửa), profile-sync-daemon, pkgfile, plocate (tìm tệp); TRIM ổ SSD, theo dõi SMART, kiểm firmware (fwupd), chống treo khi hết RAM, zram khi chưa có swap
# title[en]: System services
# detail[en]: Turns on NetworkManager, bluetooth, power-profiles, ufw (firewall), profile-sync-daemon, pkgfile, plocate (file search); SSD TRIM, SMART health watch, firmware checks (fwupd), an out-of-memory guard, zram when there is no swap
# title[zh]: 系统服务
# detail[zh]: 启用 NetworkManager、蓝牙、power-profiles、ufw（防火墙）、profile-sync-daemon、pkgfile、plocate（文件搜索）；SSD TRIM、SMART 健康监控、固件检查（fwupd）、内存不足保护、无交换时启用 zram
# warn: Tường lửa (nếu bật) chặn mọi kết nối từ ngoài vào máy (SSH, chia sẻ trong mạng LAN…) — mở cổng bằng: sudo ufw allow <dịch vụ>.
# warn[en]: The firewall (if on) blocks every incoming connection (SSH, LAN sharing…) — open a port with: sudo ufw allow <service>.
# warn[zh]: 防火墙（若开启）会阻止所有传入连接（SSH、局域网共享等）——用 sudo ufw allow <服务> 开放端口。
# option: FIREWALL | choice:yes,no | yes | Tường lửa (ufw)
# label[en]: FIREWALL | Firewall (ufw)
# label[zh]: FIREWALL | 防火墙（ufw）
# hint: FIREWALL | Chặn kết nối từ ngoài vào. Bật SSH sẵn thì SSH vẫn được mở. Tắt nếu máy cần nhận kết nối (máy chủ, chia sẻ LAN).
# hint[en]: FIREWALL | Blocks incoming connections. SSH, when on, stays open. Turn it off if this computer must accept connections (a server, LAN sharing).
# hint[zh]: FIREWALL | 阻止传入连接。已启用的 SSH 保持开放。若本机需要接受连接（服务器、局域网共享）请关闭。
# option: PSD | choice:yes,no | yes | Hồ sơ trình duyệt trong RAM (profile-sync-daemon)
# label[en]: PSD | Browser profiles in RAM (profile-sync-daemon)
# label[zh]: PSD | 浏览器配置文件放在内存中（profile-sync-daemon）
# hint: PSD | Trình duyệt nhanh hơn, ổ ghi ít hơn; tốn RAM bằng cỡ hồ sơ (thường vài trăm MB).
# hint[en]: PSD | Faster browsers, fewer disk writes; uses RAM as large as the profiles (often a few hundred MB).
# hint[zh]: PSD | 浏览器更快、磁盘写入更少；占用与配置文件同等大小的内存（通常几百 MB）。
# default: on
# group: Hệ thống
# required: yes
main() {
    local s
    # (a network already run by iwd or systemd-networkd is left to it: two managers fight over the
    # cards after the reboot — audit 3 R3#17; Settings' Wi-Fi then needs NetworkManager)
    local nm=NetworkManager
    for s in iwd systemd-networkd; do
        if systemctl is-enabled "$s.service" >/dev/null 2>&1; then
            info "Mạng đang do %1 quản lý — không bật NetworkManager (Wi-Fi trong Cài đặt cần NetworkManager: tắt %1 rồi bật NetworkManager)" "$s"
            nm=""; break
        fi
    done
    for s in $nm bluetooth power-profiles-daemon; do
        svc_enable "$s.service" || soft_fail "Không bật được %1" "$s"
    done
    if [ "${FIREWALL:-yes}" = yes ]; then
        if svc_enable ufw.service 2>/dev/null; then
            # SSH in use stays reachable (a box reached over SSH must not lock itself out)
            systemctl is-enabled sshd >/dev/null 2>&1 && ufw_allow ssh
            # the shell's "Receive files over LAN" (LocalSend protocol: discovery + transfer on 53317)
            # from private networks only, like KDE Connect / Steam (audit 10 R4#2); off in the shell
            # until turned on, so nothing listens there before
            local net proto
            for net in 192.168.0.0/16 10.0.0.0/8 172.16.0.0/12; do
                for proto in tcp udp; do
                    ufw_allow from "$net" to any port 53317 proto "$proto" || soft_fail "ufw: không mở được cổng LocalSend (%1) cho %2" "$proto" "$net"
                done
            done
            ufw_on >/dev/null 2>&1 || soft_fail "Không bật được ufw"
        else soft_fail "Không bật được ufw.service"; fi
    else info "Tường lửa: không bật (theo lựa chọn)"; fi
    if [ "${PSD:-yes}" = yes ]; then run systemctl --user enable psd.service 2>/dev/null
    else info "profile-sync-daemon: không bật (theo lựa chọn)"; run systemctl --user disable --now psd.service 2>/dev/null; fi
    # disks, firmware and memory looked after (5.6 B6) — only what this machine lacks:
    # TRIM weekly on SSDs; SMART health watched (not in a VM); firmware updates from LVFS checked
    # (fwupd-refresh: it installs nothing by itself — fwupdmgr update); an out-of-memory killer
    # before the desktop freezes (systemd-oomd, unless one runs); zram swap when there is no swap
    lsblk -dno ROTA 2>/dev/null | grep -qx 0 && { systemctl is-enabled fstrim.timer >/dev/null 2>&1 || svc_enable fstrim.timer || soft_fail "Không bật được fstrim.timer"; }
    if ! systemd-detect-virt -q 2>/dev/null; then
        as_root pacman -S --needed --noconfirm smartmontools fwupd || soft_fail "Không cài được smartmontools, fwupd"
        systemctl is-enabled smartd.service >/dev/null 2>&1 || svc_enable --now smartd.service || soft_fail "Không bật được smartd"
        systemctl is-enabled fwupd-refresh.timer >/dev/null 2>&1 || svc_enable --now fwupd-refresh.timer || soft_fail "Không bật được fwupd-refresh.timer"
    fi
    if ! systemctl is-enabled systemd-oomd.service >/dev/null 2>&1 && ! systemctl is-enabled earlyoom.service >/dev/null 2>&1; then
        svc_enable --now systemd-oomd.service || soft_fail "Không bật được systemd-oomd"
    fi
    local zc z=""; for zc in ${DOT_ZRAM_CONFS:-/etc/systemd/zram-generator.conf /usr/lib/systemd/zram-generator.conf}; do [ -e "$zc" ] && z=1; done
    if [ -z "$(swapon --noheadings 2>/dev/null)" ] && [ -z "$z" ]; then
        info "Chưa có swap: bật zram (nửa RAM, nén zstd)"
        as_root pacman -S --needed --noconfirm zram-generator \
            && printf '[zram0]\nzram-size = ram / 2\ncompression-algorithm = zstd\n' | root_write /etc/systemd/zram-generator.conf \
            || soft_fail "Không bật được zram"
    fi
    # pkgfile ("which package has this command"): filled now, then kept fresh by its timer
    if command -v pkgfile >/dev/null; then
        as_root pkgfile -u >/dev/null 2>&1
        svc_enable pkgfile-update.timer || soft_fail "Không bật được pkgfile-update.timer"
    fi
    # plocate (the shell launcher's "@" file search, sell 5.80): its database filled now, then daily by its timer
    if command -v plocate >/dev/null; then
        # on btrfs a subvolume (@home) looks like a bind mount in mountinfo, and updatedb skips those by
        # default: "@" found nothing under home on CachyOS's layout (audit 7 R3#M4). DOT_UPDATEDB_CONF: tests
        local udb="${DOT_UPDATEDB_CONF:-/etc/updatedb.conf}"
        if [ "$(findmnt -no FSTYPE -T "$HOME" 2>/dev/null)" = btrfs ] && grep -qE '^\s*PRUNE_BIND_MOUNTS\s*=\s*"?(yes|1)"?' "$udb" 2>/dev/null; then
            sed -E 's/^\s*PRUNE_BIND_MOUNTS\s*=.*/PRUNE_BIND_MOUNTS = "no"/' "$udb" | root_write "$udb" || soft_fail "Không sửa được %1" "$udb"
        fi
        as_root updatedb || soft_fail "Không tạo được CSDL plocate"
        svc_enable plocate-updatedb.timer || soft_fail "Không bật được plocate-updatedb.timer"
    fi
    info "Xong phần hệ thống. Khởi động lại máy để vào niri."
    return 0
}
