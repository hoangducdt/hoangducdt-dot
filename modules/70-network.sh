# shellcheck shell=bash
# title: Mạng dây (IP / DNS / DNS-over-TLS)
# desc: Đặt IP cố định cho mạng dây và DNS riêng cho mọi kết nối, cả Wi-Fi (mặc định là tự động).
# desc[en]: A fixed IP for the wired network and your own DNS for every connection, Wi-Fi too (automatic by default).
# desc[zh]: 为有线网络设置固定 IP，并为所有连接（包括 Wi-Fi）设置自定义 DNS（默认自动）。
# detail: Chọn card mạng dây và đặt tên cho nó, DHCP hoặc IP tĩnh, DNS IPv4/IPv6 cho mọi kết nối (DNS chung của NetworkManager), DNS-over-TLS qua systemd-resolved
# title[en]: Wired network (IP / DNS / DNS-over-TLS)
# detail[en]: Pick the wired card and name it, DHCP or a static IP, IPv4/IPv6 DNS for every connection (NetworkManager's global DNS), DNS-over-TLS through systemd-resolved
# title[zh]: 有线网络（IP / DNS / DNS-over-TLS）
# detail[zh]: 选择有线网卡并命名，DHCP 或静态 IP，IPv4/IPv6 DNS 用于所有连接（NetworkManager 全局 DNS），通过 systemd-resolved 使用 DNS-over-TLS
# warn: Đặt IP tĩnh sai (địa chỉ, gateway) là mất mạng dây tới khi sửa lại hoặc chạy --restore.
# warn[en]: A wrong static IP (address, gateway) cuts the wired network until fixed or --restore is run.
# warn[zh]: 静态 IP（地址、网关）设置错误会导致有线网络断开，直到修正或运行 --restore。
# default: off
# group: Riêng của máy
# option: IFACE | iface | | Card mạng dây
# option: LAN_NAME | text | $LAN_NAME | Tên đặt cho card (trống = giữ tên)
# option: STATIC_IPV4 | text | $STATIC_IPV4 | IP tĩnh IPv4, vd 192.0.2.10/24 (trống = DHCP)
# option: GATEWAY_IPV4 | text | $GATEWAY_IPV4 | Gateway (khi dùng IP tĩnh)
# option: DNS_PROVIDER | choice:auto,cloudflare,google,quad9,adguard,custom | auto | Nhà cung cấp DNS
# option: DNS_FALLBACK | multi:cloudflare,google,quad9,adguard | | Nhà cung cấp dự phòng (chọn được nhiều)
# option: DNS_IPV4 | text | $DNS_IPV4 | DNS IPv4 (cách nhau bằng dấu phẩy; "IP#tên" cho DoT)
# option: DNS_IPV6 | text | $DNS_IPV6 | DNS IPv6
# option: DNS_OVER_TLS | choice:yes,opportunistic,no | $DNS_OVER_TLS | DNS-over-TLS
# label[en]: IFACE | Wired card
# label[en]: LAN_NAME | Name for the card (empty = keep its name)
# label[en]: STATIC_IPV4 | Static IPv4, e.g. 192.0.2.10/24 (empty = DHCP)
# label[en]: GATEWAY_IPV4 | Gateway (with a static IP)
# label[en]: DNS_PROVIDER | DNS provider
# label[en]: DNS_FALLBACK | Backup providers (several allowed)
# label[en]: DNS_IPV4 | IPv4 DNS (comma-separated; "IP#name" for DoT)
# label[en]: DNS_IPV6 | IPv6 DNS
# label[en]: DNS_OVER_TLS | DNS-over-TLS
# label[zh]: IFACE | 有线网卡
# label[zh]: LAN_NAME | 网卡名称（留空 = 保持原名）
# label[zh]: STATIC_IPV4 | 静态 IPv4，如 192.0.2.10/24（留空 = DHCP）
# label[zh]: GATEWAY_IPV4 | 网关（使用静态 IP 时）
# label[zh]: DNS_PROVIDER | DNS 提供商
# label[zh]: DNS_FALLBACK | 备用提供商（可多选）
# label[zh]: DNS_IPV4 | IPv4 DNS（以逗号分隔；DoT 用 "IP#名称"）
# label[zh]: DNS_IPV6 | IPv6 DNS
# label[zh]: DNS_OVER_TLS | DNS-over-TLS（加密 DNS）
# when: GATEWAY_IPV4 | STATIC_IPV4!=
# when: DNS_IPV4 | DNS_PROVIDER=custom
# when: DNS_IPV6 | DNS_PROVIDER=custom
# when: DNS_FALLBACK | DNS_PROVIDER!=auto&DNS_PROVIDER!=custom
# when: DNS_OVER_TLS | DNS_PROVIDER!=auto
# hint: IFACE | Card mạng dây cần cấu hình. Tự động = card đầu tiên tìm thấy.
# hint[en]: IFACE | The wired card to set up. Automatic = the first one found.
# hint[zh]: IFACE | 要配置的有线网卡。自动 = 找到的第一块网卡。
# hint: LAN_NAME | Một tên dễ nhớ cho card (vd Lan); để trống thì giữ tên hệ thống đặt.
# hint[en]: LAN_NAME | A friendly name for the card (e.g. Lan); empty keeps the system's name.
# hint[zh]: LAN_NAME | 网卡的易记名称（如 Lan）；留空则保留系统名称。
# hint: STATIC_IPV4 | Để trống nếu bộ định tuyến tự cấp IP (hầu hết trường hợp). Chỉ điền khi máy cần một IP cố định trong mạng nhà.
# hint[en]: STATIC_IPV4 | Leave empty if the router hands out addresses (most cases). Fill in only when this computer needs a fixed address at home.
# hint[zh]: STATIC_IPV4 | 若路由器自动分配地址则留空（大多数情况）。仅当本机需要固定地址时填写。
# hint: GATEWAY_IPV4 | Địa chỉ bộ định tuyến, thường là 192.168.1.1.
# hint[en]: GATEWAY_IPV4 | The router's address, usually 192.168.1.1.
# hint[zh]: GATEWAY_IPV4 | 路由器地址，通常为 192.168.1.1。
# hint: DNS_PROVIDER | Máy chủ dịch tên miền thành địa chỉ. Tự động = theo nhà mạng; các nhà cung cấp kia thường nhanh và riêng tư hơn, AdGuard chặn thêm quảng cáo.
# hint[en]: DNS_PROVIDER | The servers that turn names into addresses. Automatic = your provider's; the others are usually faster and more private, AdGuard also blocks ads.
# hint[zh]: DNS_PROVIDER | 将域名解析为地址的服务器。自动 = 网络运营商提供的；其他通常更快、更私密，AdGuard 还会拦截广告。
# hint: DNS_FALLBACK | Dùng khi hai máy chủ của nhà chính không trả lời, lần lượt theo thứ tự chọn. Không chọn = chỉ dùng nhà chính.
# hint[en]: DNS_FALLBACK | Used when the main provider's two servers don't answer, in the order picked. None = the main provider only.
# hint[zh]: DNS_FALLBACK | 主提供商的两台服务器无响应时按所选顺序依次使用。不选 = 仅使用主提供商。
# hint: DNS_IPV4 | Các DNS IPv4, cách nhau bằng dấu phẩy; thêm "#tên" để dùng DNS-over-TLS (vd 1.1.1.1#cloudflare-dns.com).
# hint[en]: DNS_IPV4 | IPv4 DNS servers, comma-separated; add "#name" for DNS-over-TLS (e.g. 1.1.1.1#cloudflare-dns.com).
# hint[zh]: DNS_IPV4 | IPv4 DNS 服务器，以逗号分隔；加上 "#名称" 以使用 DNS-over-TLS（如 1.1.1.1#cloudflare-dns.com）。
# hint: DNS_IPV6 | Các DNS IPv6, cách nhau bằng dấu phẩy (để trống nếu mạng không có IPv6).
# hint[en]: DNS_IPV6 | IPv6 DNS servers, comma-separated (empty if the network has no IPv6).
# hint[zh]: DNS_IPV6 | IPv6 DNS 服务器，以逗号分隔（网络无 IPv6 时留空）。
# hint: DNS_OVER_TLS | Mã hoá truy vấn DNS để nhà mạng không đọc được. "Khi máy chủ hỗ trợ" an toàn nhất: không hỗ trợ thì vẫn dùng bình thường.
# hint[en]: DNS_OVER_TLS | Encrypts DNS lookups so the network can't read them. "When the server supports it" is safest: it still works when it doesn't.
# hint[zh]: DNS_OVER_TLS | 加密 DNS 查询，使网络无法读取。“DNS 服务器支持时”最稳妥：不支持时仍可正常使用。
# The DNS picked is also NetworkManager's global DNS: it overrides every connection's (Wi-Fi, every
# network, new ones too) — in the wired profile alone, Wi-Fi kept the router's. "IP#name" (DoT) →
# dns+tls://IP#name ([IPv6]); the DoT mode becomes every connection's default. auto (or nothing
# typed) → our file goes: each network's own DNS again.
# The shell's DNS switch writes the same file afterwards (its root helper nm-dns, first line "# hoangducdt…").
# NetworkManager's systemd-resolved plugin takes no global DNS (dns+tls:// is for dnsconfd only): with it
# alone resolved had no server and used its built-in fallback, without DoT (audit 11 R4#1). The servers and
# the DoT mode also go to resolved itself (a drop-in, every domain, no fallback of its own); NM's file is
# kept: with a global DNS it gives resolved no per-network (router) DNS beside the one picked.
NM_DNS_CONF=/etc/NetworkManager/conf.d/zz-hoangducdt-dns.conf
RESOLVED_DNS_CONF=/etc/systemd/resolved.conf.d/zz-hoangducdt-dns.conf
nm_dns_uri() {
    local s="$1" tls="$2" ip name=""
    ip="${s%%#*}"; [ "$ip" != "$s" ] && name="${s#*#}"
    if [ -n "$name" ] && [ "$tls" != no ]; then
        [[ "$ip" == *:* ]] && ip="[$ip]"
        printf 'dns+tls://%s#%s' "$ip" "$name"
    else printf '%s' "$ip"; fi
}
nm_global_dns() {
    local provider="$1" v4="$2" v6="$3" tls="$4" s list="" mode
    if [ "$provider" = auto ] || [ -z "$v4$v6" ]; then
        if dry || sudo test -e "$NM_DNS_CONF"; then
            backup_root "$NM_DNS_CONF"; as_root rm -f -- "$NM_DNS_CONF"; as_root nmcli general reload conf || true
        fi
        if dry || sudo test -e "$RESOLVED_DNS_CONF"; then
            backup_root "$RESOLVED_DNS_CONF"; as_root rm -f -- "$RESOLVED_DNS_CONF"
            as_root systemctl try-reload-or-restart systemd-resolved.service || true
        fi
        return 0
    fi
    for s in ${v4//,/ } ${v6//,/ }; do list+="${list:+,}$(nm_dns_uri "$s" "$tls")"; done
    case "$tls" in yes) mode=2 ;; opportunistic) mode=1 ;; *) mode=0 ;; esac
    local conf
    conf=$(printf '# hoangducdt-dot (Mạng dây): DNS for every connection. Delete to go back to each network'"'"'s own.\n[global-dns-domain-*]\nservers=%s\n\n[connection-hoangducdt-dns]\nconnection.dns-over-tls=%s\n' "$list" "$mode")
    dry && printf '%s\n' "$conf" | sed 's/^/[dry-run]   /'
    printf '%s\n' "$conf" | root_write "$NM_DNS_CONF" && as_root nmcli general reload conf \
        || soft_fail "Không ghi được DNS chung của NetworkManager (%1)" "$NM_DNS_CONF"
    local rmode=no; [ "$mode" = 2 ] && rmode=yes; [ "$mode" = 1 ] && rmode=opportunistic
    conf=$(printf '# hoangducdt-dot (Mạng dây): DNS for every connection. Delete to go back to each network'"'"'s own.\n[Resolve]\nDNS=%s\nDNSOverTLS=%s\nDomains=~.\nFallbackDNS=\n' "${v4//,/ }${v4:+${v6:+ }}${v6//,/ }" "$rmode")
    dry && printf '%s\n' "$conf" | sed 's/^/[dry-run]   /'
    printf '%s\n' "$conf" | root_write "$RESOLVED_DNS_CONF" && as_root systemctl try-reload-or-restart systemd-resolved.service \
        || soft_fail "Không ghi được DNS chung của NetworkManager (%1)" "$RESOLVED_DNS_CONF"
}

main() {
    local dev="${IFACE:-}" mac name
    # no pick: the first wired card
    [ -n "$dev" ] || dev="$(bash "$DOT/lib/detect.sh" | awk -F'\t' '$1 == "iface" { print $2; exit }')"
    if [ -z "$dev" ]; then warn "Không tìm thấy card mạng dây — bỏ qua."; return 0; fi
    name="${LAN_NAME:-$dev}"
    # values checked before anything changes (a bad one would leave the machine without a profile)
    [[ "$name" =~ ^[A-Za-z0-9_-]{1,15}$ ]] || { warn "Tên card không hợp lệ: '%1' (chữ, số, _ -; tối đa 15 ký tự)" "$name"; return 1; }
    case "${DNS_OVER_TLS:-no}" in yes|opportunistic|no) ;; *) warn "DNS-over-TLS phải là yes/opportunistic/no"; return 1 ;; esac
    # the DNS: a provider's primary + backup (lib/dns.tsv), the network's own (auto), or typed (custom)
    case "${DNS_PROVIDER:-custom}" in
        custom) ;;
        auto) DNS_IPV4="" DNS_IPV6="" DNS_OVER_TLS="${DNS_OVER_TLS:-no}" ;;
        *)
            # the main provider's two servers, then each backup provider's, in the order picked
            local row p fb used=",$DNS_PROVIDER,"; row=$(awk -F'\t' -v p="$DNS_PROVIDER" '$1 == p { print; exit }' "$DOT/lib/dns.tsv")
            [ -n "$row" ] || { warn "Không biết nhà cung cấp DNS: %1" "$DNS_PROVIDER"; return 1; }
            DNS_IPV4=$(cut -f2 <<< "$row"); DNS_IPV6=$(cut -f3 <<< "$row")
            for p in ${DNS_FALLBACK//,/ }; do
                [ "$p" = auto ] && continue                       # (an older single choice: none)
                [[ "$used" == *",$p,"* ]] && continue; used+="$p,"
                fb=$(awk -F'\t' -v p="$p" '$1 == p { print; exit }' "$DOT/lib/dns.tsv")
                [ -n "$fb" ] || { warn "Không biết nhà cung cấp DNS dự phòng: %1" "$p"; return 1; }
                DNS_IPV4+=",$(cut -f2 <<< "$fb")"; DNS_IPV6+=",$(cut -f3 <<< "$fb")"
            done
            if [ -n "${DNS_FALLBACK:-}" ]; then info "DNS: %1 (dự phòng: %2)" "$DNS_PROVIDER" "$DNS_FALLBACK"; else info "DNS: %1" "$DNS_PROVIDER"; fi ;;
    esac
    if [ -n "${STATIC_IPV4:-}" ]; then
        [[ "$STATIC_IPV4" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/[0-9]{1,2}$ ]] || { warn "IP tĩnh cần dạng 192.168.1.10/24"; return 1; }
        [ -n "${GATEWAY_IPV4:-}" ] || { warn "IP tĩnh cần gateway"; return 1; }
    fi
    if [ "$name" != "$dev" ]; then
        mac="$(cat "/sys/class/net/$dev/address" 2>/dev/null)"
        info "Mạng dây: %1 (%2) → %3" "$dev" "$mac" "$name"
        dry && echo "[dry-run] /etc/systemd/network/10-lan.link: $mac → $name"
        if [ -n "$mac" ] || dry; then printf '[Match]\nMACAddress=%s\n\n[Link]\nName=%s\n' "$mac" "$name" | root_write /etc/systemd/network/10-lan.link || { warn "Không ghi được 10-lan.link"; return 1; }; fi
    fi
    svc_enable --now systemd-resolved.service
    # avahi announces this machine on the LAN; systemd-resolved announcing it too makes avahi
    # rename it (<host>-2.local). resolved keeps resolving .local (nsswitch goes through it), stops
    # announcing; LLMNR off (the firewall drops its answers anyway).
    if pacman -Q avahi >/dev/null 2>&1; then
        local mdns=$'[Resolve]\nMulticastDNS=resolve\nLLMNR=no'
        dry && printf '%s\n' "$mdns" | sed 's/^/[dry-run]   /'
        printf '%s\n' "$mdns" | root_write /etc/systemd/resolved.conf.d/zz-hoangducdt-mdns.conf \
            && as_root systemctl try-reload-or-restart systemd-resolved.service \
            || soft_fail "Không ghi được cấu hình mDNS của systemd-resolved"
    fi
    # the profile bound to the (new) name, effective after reboot. Run again, the existing "Wired"
    # (the one in use) is changed in place — deleting it would drop the network mid-install.
    local dns4="${DNS_IPV4:-}" dns6="${DNS_IPV6:-}"
    # a static address gets no DNS from DHCP: "auto" there means the gateway (the router answers DNS
    # on almost every home network) — never an empty list (no lookups at all on IPv4-only) (R3#10)
    if [ -n "${STATIC_IPV4:-}" ] && [ -z "$dns4" ]; then
        dns4="$GATEWAY_IPV4"; info "DNS: IP tĩnh không nhận DNS tự động — dùng gateway %1" "$GATEWAY_IPV4"
    fi
    nm_global_dns "${DNS_PROVIDER:-custom}" "${DNS_IPV4:-}" "${DNS_IPV6:-}" "${DNS_OVER_TLS:-no}"
    if nmcli -t -f NAME con show 2>/dev/null | grep -qx Wired; then
        local mod=(con modify Wired connection.interface-name "$name" connection.autoconnect yes
                   connection.autoconnect-priority 100 connection.dns-over-tls "${DNS_OVER_TLS:-no}" ipv6.method auto)
        if [ -n "${STATIC_IPV4:-}" ]; then mod+=(ipv4.method manual ipv4.addresses "$STATIC_IPV4" ipv4.gateway "${GATEWAY_IPV4:-}")
        else mod+=(ipv4.method auto ipv4.addresses "" ipv4.gateway ""); fi
        mod+=(ipv4.dns "$dns4" ipv6.dns "$dns6")
        nm_note_change Wired                  # (its file saved: --restore puts it back)
        as_root nmcli "${mod[@]}" || { warn "nmcli không sửa được profile 'Wired'"; return 1; }
        info "Profile 'Wired' đã cập nhật; có hiệu lực sau khi khởi động lại."
        return 0
    fi
    as_root nmcli con delete "Wired-new" >/dev/null 2>&1
    local args=(con add type ethernet con-name "Wired-new" ifname "$name" autoconnect yes
                connection.autoconnect-priority 100 connection.dns-over-tls "${DNS_OVER_TLS:-no}" ipv6.method auto)
    if [ -n "${STATIC_IPV4:-}" ]; then args+=(ipv4.method manual ipv4.addresses "$STATIC_IPV4" ipv4.gateway "${GATEWAY_IPV4:-}")
    else args+=(ipv4.method auto); fi
    [ -n "$dns4" ] && args+=(ipv4.dns "$dns4")
    [ -n "$dns6" ] && args+=(ipv6.dns "$dns6")
    as_root nmcli "${args[@]}" || { warn "nmcli không tạo được profile — giữ profile cũ"; return 1; }
    as_root nmcli con modify "Wired-new" connection.id "Wired" || return 1
    nm_note_new Wired                         # (--restore deletes it)
    info "Profile 'Wired' đã tạo; có hiệu lực sau khi khởi động lại."
}
