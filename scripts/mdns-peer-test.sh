#!/usr/bin/env bash
# Kiểm phân giải "<tên>.local" của MỘT MÁY KHÁC khi LAN không có máy nào: dựng network namespace
# + cặp veth, trong đó một responder mDNS nhỏ trả lời cho tên đó, rồi hỏi qua systemd-resolved
# (resolvectl) và NSS (getent). systemd-resolved bỏ qua gói mDNS từ chính địa chỉ của máy, nên
# avahi-publish trên cùng máy không thử được — cần một "máy" có địa chỉ riêng.
# Cần sudo (ip netns). Dọn sạch khi thoát.  Dùng: scripts/mdns-peer-test.sh [tên.local]
set -euo pipefail
name="${1:-fakepeer.local}"
ns=mdnstest host_if=vmdh0 peer_if=vmdp0 host_ip=10.77.0.1 peer_ip=10.77.0.2
tmp=$(mktemp -d)
cleanup() {
    [ -n "${resp:-}" ] && sudo kill "$resp" 2>/dev/null
    sudo ip netns del "$ns" 2>/dev/null; sudo ip link del "$host_if" 2>/dev/null; rm -rf "$tmp"
}
trap cleanup EXIT

cat > "$tmp/resp.py" <<'EOF'
import socket, struct, sys
name, ip = sys.argv[1].encode(), socket.inet_aton(sys.argv[2])
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM, socket.IPPROTO_UDP)
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(('', 5353))
s.setsockopt(socket.IPPROTO_IP, socket.IP_ADD_MEMBERSHIP, socket.inet_aton('224.0.0.251') + ip)
s.setsockopt(socket.IPPROTO_IP, socket.IP_MULTICAST_IF, ip)
s.setsockopt(socket.IPPROTO_IP, socket.IP_MULTICAST_TTL, 255)
enc = lambda n: b''.join(bytes([len(p)]) + p for p in n.split(b'.')) + b'\0'
q = enc(name).lower()
while True:
    d, _ = s.recvfrom(9000)
    if struct.unpack('!H', d[2:4])[0] & 0x8000 or q not in d.lower():
        continue
    # one A record, cache-flush bit, TTL 120
    s.sendto(struct.pack('!HHHHHH', 0, 0x8400, 0, 1, 0, 0) + enc(name) + struct.pack('!HHIH', 1, 0x8001, 120, 4) + ip,
             ('224.0.0.251', 5353))
EOF

sudo ip netns add "$ns"
sudo ip link add "$host_if" type veth peer name "$peer_if"
sudo ip link set "$peer_if" netns "$ns"
sudo ip addr add "$host_ip/24" dev "$host_if"; sudo ip link set "$host_if" up
sudo ip -n "$ns" addr add "$peer_ip/24" dev "$peer_if"; sudo ip -n "$ns" link set "$peer_if" up
sleep 2                                          # resolved picks up the new link
resolvectl mdns "$host_if"
sudo ip netns exec "$ns" python3 -I "$tmp/resp.py" "$name" "$peer_ip" & resp=$!
sleep 1
if resolvectl query "$name" && grep -q "$peer_ip" < <(getent hosts "$name"); then
    echo "ĐẠT: $name → $peer_ip (resolved + NSS)"
else
    echo "KHÔNG ĐẠT: $name không phân giải"; exit 1
fi
