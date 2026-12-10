# shellcheck shell=bash
# title: KDE Connect
# desc: Nối điện thoại với máy tính: thông báo, chép dán, gửi tệp, điều khiển nhạc.
# desc[en]: Connect your phone: notifications, clipboard, file sharing, media control.
# desc[zh]: 连接手机：通知、剪贴板、文件传输、媒体控制。
# detail: kdeconnect (daemon chạy khi đăng nhập), mở cổng 1714–1764 TCP/UDP chỉ cho mạng riêng (192.168/16, 10/8, 172.16/12); ghép đôi từ ứng dụng KDE Connect trên điện thoại
# title[en]: KDE Connect
# detail[en]: kdeconnect (daemon started at login), ports 1714–1764 TCP/UDP opened to private networks only (192.168/16, 10/8, 172.16/12); pair from the KDE Connect app on the phone
# title[zh]: KDE Connect
# detail[zh]: kdeconnect（登录时启动守护进程），仅对私有网络（192.168/16、10/8、172.16/12）开放 1714–1764 TCP/UDP 端口；在手机上的 KDE Connect 应用中配对
# warn: Tên máy được phát trong mạng nội bộ (cả Wi-Fi quán cà phê, khách sạn); điện thoại đã ghép đôi có thể chạy lệnh, gõ phím, đọc clipboard — tắt các plugin đó trong KDE Connect nếu không dùng.
# warn[en]: The computer's name is announced on the local network (café and hotel Wi-Fi too); a paired phone can run commands, type and read the clipboard — turn those plugins off in KDE Connect if you don't use them.
# warn[zh]: 电脑名称会在局域网中广播（包括咖啡馆、酒店 Wi-Fi）；已配对的手机可以运行命令、输入按键、读取剪贴板——不用时请在 KDE Connect 中关闭这些插件。
# default: off
# group: Ứng dụng
main() {
    pkg_install kdeconnect || return 1
    # the daemon starts by itself (XDG autostart through niri-session's systemd, D-Bus activation);
    # the session starts the tray icon, once the tray is there — /usr/lib/kdeconnectd it used to
    # start does not exist (audit 6 R4 F2); the same id replaces that line
    autostart_add kdeconnect "exec kdeconnect-indicator"
    # the firewall (90-services) blocks KDE Connect's discovery and links: open its ports to
    # private networks only (the same ranges as Steam's LAN ports in 55-gaming)
    if dry || command -v ufw >/dev/null; then
        local net proto
        for net in 192.168.0.0/16 10.0.0.0/8 172.16.0.0/12; do
            for proto in tcp udp; do
                ufw_allow from "$net" to any port 1714:1764 proto "$proto" || soft_fail "ufw: không mở được cổng KDE Connect (%1) cho %2" "$proto" "$net"
            done
        done
    fi
    info "Ghép đôi: cài KDE Connect trên điện thoại, cùng mạng Wi-Fi, rồi chấp nhận yêu cầu ghép đôi (biểu tượng KDE Connect trên khay)"
    return 0
}
