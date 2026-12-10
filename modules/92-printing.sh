# shellcheck shell=bash
# title: Máy in
# desc: In ấn: tìm máy in trong mạng và cắm USB, thêm máy in bằng giao diện.
# desc[en]: Printing: printers on the network and over USB, added from a window.
# desc[zh]: 打印：网络和 USB 打印机，通过窗口添加。
# detail: CUPS, system-config-printer, driver Gutenprint + HP (hplip), tìm máy in mạng (Avahi); cups.socket chỉ chạy khi có lệnh in
# title[en]: Printers
# detail[en]: CUPS, system-config-printer, Gutenprint + HP (hplip) drivers, network printers found (Avahi); cups.socket starts only when something prints
# title[zh]: 打印机
# detail[zh]: CUPS、system-config-printer、Gutenprint + HP（hplip）驱动、发现网络打印机（Avahi）；cups.socket 仅在打印时启动
# default: off
# group: Ứng dụng
main() {
    # (5.6 B7) network printers announce themselves over mDNS: avahi + nss-mdns (core) find them;
    # the firewall needs nothing for that (outgoing), IPP Everywhere printers need no driver
    pkg_install cups cups-filters cups-pdf system-config-printer gutenprint hplip avahi || return 1
    svc_enable cups.socket || soft_fail "Không bật được cups.socket"
    svc_enable --now avahi-daemon.service || soft_fail "Không bật được avahi-daemon"
    info "Thêm máy in: mở \"Print Settings\" (system-config-printer) hoặc http://localhost:631"
    # many HP printers need HP's closed plugin, which hplip does not ship (audit 6 R4 F4)
    info "Máy in HP báo thiếu plugin: chạy hp-plugin -i"
    return 0
}
