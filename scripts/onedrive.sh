#!/usr/bin/env bash
# OneDrive trên Linux, thay cho OneDrive của Windows:
#   - abraunegg/onedrive: đồng bộ THẬT, hai chiều, chạy nền — chỉ các thư mục trong ONEDRIVE_SYNC_LIST
#     (tương đương "Luôn giữ trên thiết bị") vào ONEDRIVE_SYNC_DIR.
#   - rclone mount: TOÀN BỘ OneDrive ở ONEDRIVE_MOUNT, file chỉ tải khi mở (Files On-Demand).
# Giá trị lấy từ config.env. Chạy bằng user thường (không sudo), cần trình duyệt để đăng nhập.
# Chạy lại an toàn: đã đăng nhập thì bỏ qua bước đăng nhập.
#
#   scripts/onedrive.sh            cài đặt / cập nhật cấu hình + đăng nhập + bật dịch vụ
#   scripts/onedrive.sh --resync   sau khi sửa ONEDRIVE_SYNC_LIST (bắt buộc với abraunegg)
#   scripts/onedrive.sh --mount-only   chỉ cài/bật rclone mount (~/OneDrive), để nguyên phần đồng bộ
set -euo pipefail

DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# config.env under the installer's picks (lib/config.sh)
# shellcheck source=../lib/config.sh
. "$DOT/lib/config.sh"
# shellcheck source=../lib/mounts.sh
. "$DOT/lib/mounts.sh"
RESYNC=0
MOUNT_ONLY=0
case "${1:-}" in
    --resync) RESYNC=1 ;;
    --mount-only) MOUNT_ONLY=1 ;;   # chỉ rclone mount, không đụng abraunegg/OneDriveGUI đang chạy
esac

c_info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
c_warn() { printf '\033[1;33m!!\033[0m %s\n' "$*"; }
[ "$(id -u)" -eq 0 ] && { echo "Đừng chạy bằng root." >&2; exit 1; }
# values written into the systemd unit below: no newline / double quote / backslash (they would
# end the quoted argument or add lines to the unit), "%" doubled (systemd specifiers); a size only
# as rclone takes it (digits + K/M/G/T)
unit_q() {
    case $1 in *$'\n'*|*'"'*|*'\\'*) echo "Giá trị không hợp lệ cho unit systemd (xuống dòng / ngoặc kép / \\): $1" >&2; exit 1 ;; esac
    printf '%s' "${1//\%/%%}"
}
[[ "$ONEDRIVE_CACHE_MAX" =~ ^[0-9]+[KMGT]?$ ]] || { echo "ONEDRIVE_CACHE_MAX phải là số + K/M/G/T (vd 20G): $ONEDRIVE_CACHE_MAX" >&2; exit 1; }
u_mount=$(unit_q "$ONEDRIVE_MOUNT"); u_cache=$(unit_q "$ONEDRIVE_CACHE")
for b in onedrive rclone; do
    command -v "$b" >/dev/null || { echo "Thiếu '$b' – cài: paru -S onedrive-abraunegg onedrivegui rclone" >&2; exit 1; }
done
if drive_unmounted "$ONEDRIVE_SYNC_DIR"; then
    echo "Ổ chứa $ONEDRIVE_SYNC_DIR chưa được gắn." >&2; exit 1
fi

if [ "$MOUNT_ONLY" -eq 0 ]; then
# ───────────── abraunegg/onedrive: đồng bộ thật ─────────────
c_info "abraunegg/onedrive → $ONEDRIVE_SYNC_DIR"
cfg="$HOME/.config/onedrive"
mkdir -p "$cfg" "$ONEDRIVE_SYNC_DIR"
# client config + OneDriveGUI profile (shared with the install: modules/76-onedrive.sh)
bash "$DOT/scripts/onedrive-profile.sh"
new_list="$(sync_list_lines "${ONEDRIVE_SYNC_FOLDERS:-}")"
mapfile -t ONEDRIVE_SYNC_LIST <<< "$new_list"
list_changed=0
[ "$(cat "$cfg/sync_list" 2>/dev/null)" = "$new_list" ] || { printf '%s\n' "$new_list" > "$cfg/sync_list"; list_changed=1; }
printf '   giữ trên máy: %s\n' "${ONEDRIVE_SYNC_LIST[@]}"

# --resync phải liệt kê lại TOÀN BỘ OneDrive (hơn 1 TB → hàng chục phút), nên chỉ dùng khi bắt buộc:
# lần đầu, đổi sync_list, hoặc khi abraunegg báo cấu hình đổi cần resync.
systemctl --user stop onedrive.service 2>/dev/null || true
pkill -x onedrivegui 2>/dev/null || true
# its "onedrive --monitor" outlives it a moment: the sync below would stop at "already running"
# (seen on a real install, audit 4)
pkill -x onedrive 2>/dev/null || true
for _ in $(seq 30); do pgrep -x onedrive >/dev/null || break; sleep 0.5; done
if [ ! -s "$cfg/refresh_token" ]; then
    c_info "Đăng nhập Microsoft cho abraunegg/onedrive"
    echo "   Trình duyệt sẽ mở trang đăng nhập Microsoft; đăng nhập xong quay lại đây."
fi
c_info "Đồng bộ (lần đầu có thể lâu: liệt kê toàn bộ OneDrive rồi mới tải)"
if [ "$list_changed" -eq 1 ] || [ "$RESYNC" -eq 1 ] || [ ! -e "$cfg/items.sqlite3" ]; then
    onedrive --sync --resync --resync-auth
elif ! onedrive --sync; then
    c_warn "Đồng bộ thường lỗi – thử lại với --resync"
    onedrive --sync --resync --resync-auth
fi
[ -s "$cfg/refresh_token" ] || { c_warn "Chưa đăng nhập được – chạy lại script."; exit 1; }
# Có OneDriveGUI (icon khay hệ thống) thì để nó chạy "onedrive --monitor"; không thì chạy bằng systemd.
# Không được chạy cả hai cùng lúc (hai tiến trình cùng ghi một database).
if command -v onedrivegui >/dev/null; then
    systemctl --user disable --now onedrive.service 2>/dev/null || true
    echo "   Đồng bộ nền do OneDriveGUI chạy (niri tự mở khi đăng nhập)."
    # signed in now: the profile turns auto-sync on (and exists even if the install never made it)
    bash "$DOT/scripts/onedrive-profile.sh"
    # Khởi động ngầm xuống khay (nếu không, mỗi lần đăng nhập cửa sổ bật lên).
    gui="$HOME/.config/onedrive-gui"
    [ -f "$gui/gui_settings" ] && sed -i 's/^start_minimized = False/start_minimized = True/' "$gui/gui_settings"
else
    systemctl --user enable --now onedrive.service
    systemctl --user restart onedrive.service
fi
fi  # hết khối abraunegg


# ───────────── rclone mount: toàn bộ OneDrive, tải khi mở ─────────────
# (onedriver bỏ: tài khoản Microsoft cá nhân chặn cách dán URL, cửa sổ WebKit của nó không đăng nhập được.)
c_info "rclone mount → $ONEDRIVE_MOUNT (cache: $ONEDRIVE_CACHE, tối đa $ONEDRIVE_CACHE_MAX)"
# Không dùng "rclone config create": bước tự chọn ổ lấy nhầm ổ dạng mới (b!…) → HTTP 400 "ObjectHandle is Invalid"
# lặp mãi. Lấy token bằng "rclone authorize" rồi tự ghi remote với ONEDRIVE_DRIVE_ID (cùng ổ abraunegg dùng).
conf="$(rclone config file | tail -1)"
# it holds the OneDrive token: only the user may read it
mkdir -p "$(dirname "$conf")"; ( umask 077; touch "$conf" ); chmod 600 "$conf"
authorize() {
    c_info "Đăng nhập Microsoft cho rclone"
    echo "   Trình duyệt mở trang đăng nhập; đăng nhập xong rclone tự nhận (qua 127.0.0.1)."
    token="$(rclone authorize onedrive | grep '^{')" || true
    [ -n "$token" ] || { c_warn "Chưa đăng nhập được – chạy lại script."; exit 1; }
}
# the [onedrive] remote in rclone.conf (python: the token never goes through a command line)
#   rconf get            → "<drive_id>|<drive_type>" set now (empty: none)
#   rconf find           → the account's own drive from Graph /me/drive ("<id>|<type>");
#                          exit 3: the token is out of date (a new sign-in first)
#   rconf set ID TYPE    → write them (and $OD_TOKEN when set): a copy kept first, then the file
#                          replaced whole — a write cut short never leaves half a file; 0600 both
rconf() {
    OD_TOKEN="${token:-}" ONEDRIVE_GRAPH="${ONEDRIVE_GRAPH:-https://graph.microsoft.com/v1.0/me/drive}" \
        python3 -I - "$conf" "$@" <<'PY'
import datetime, json, os, re, shutil, sys, tempfile, time, urllib.request
p, op = sys.argv[1], sys.argv[2]
s = open(p).read()
m = re.search(r'^\[onedrive\]\n(?:(?!^\[).*\n?)*', s, re.M)
sec = m.group(0) if m else ''
def val(k):
    v = re.search(rf'^{k} = (.*)$', sec, re.M)
    return v.group(1).strip() if v else ''
if op == 'get':
    print(f"{val('drive_id')}|{val('drive_type')}")
elif op == 'find':
    try:
        tok = json.loads(val('token') or '{}')
        exp = re.sub(r'(\.\d{6})\d+', r'\1', tok.get('expiry', ''))
        ok = tok.get('access_token') and datetime.datetime.fromisoformat(exp) > datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(minutes=2)
    except ValueError:
        ok = False
    if not ok: sys.exit(3)
    req = urllib.request.Request(os.environ['ONEDRIVE_GRAPH'], headers={'Authorization': 'Bearer ' + tok['access_token']})
    try:
        d = json.load(urllib.request.urlopen(req, timeout=30))
    except Exception as e:
        print(f'Graph: {e}', file=sys.stderr); sys.exit(1)
    if not re.fullmatch(r'[A-Za-z0-9!_.-]+', d.get('id', '')) or d.get('driveType') not in ('personal', 'business', 'documentLibrary'):
        print('Graph: no drive', file=sys.stderr); sys.exit(1)
    print(f"{d['id']}|{d['driveType']}")
elif op == 'set':
    drive, dtype, tok = sys.argv[3], sys.argv[4], os.environ.get('OD_TOKEN', '')
    if not sec:
        s = s.rstrip('\n') + ('\n\n' if s.strip() else '') + '[onedrive]\ntype = onedrive\n'
        m = re.search(r'^\[onedrive\]\n(?:(?!^\[).*\n?)*', s, re.M); sec = m.group(0)
    keys = 'drive_id|drive_type' + ('|token' if tok else '')
    new_sec = re.sub(rf'^({keys}) = .*\n?', '', sec, flags=re.M).rstrip('\n')
    new_sec += (f'\ntoken = {tok}' if tok else '') + f'\ndrive_id = {drive}\ndrive_type = {dtype}\n'
    new = s[:m.start()] + new_sec + ('\n' if s[m.end():] else '') + s[m.end():]
    if new != s:
        old = os.umask(0o077)
        if s.strip(): shutil.copy2(p, p + '.bak-' + time.strftime('%Y%m%d-%H%M%S'))
        fd, tmp = tempfile.mkstemp(dir=os.path.dirname(p), prefix='.rclone.conf.', suffix='.tmp')
        try:
            with os.fdopen(fd, 'w') as f: f.write(new); f.flush(); os.fsync(f.fileno())
            os.chmod(tmp, 0o600); os.replace(tmp, p)
        except BaseException:
            os.unlink(tmp); raise
        os.umask(old)
PY
}
token=""
grep -q '^\[onedrive\]' "$conf" || authorize
# the drive: ONEDRIVE_DRIVE_ID; empty (the default) → the one set already, else the account's own
# (Graph /me/drive — never an empty drive_id: rclone refuses it, "unable to get drive_id")
drive="$ONEDRIVE_DRIVE_ID" dtype=personal
if [ -n "$drive" ]; then
    IFS='|' read -r _ cur_type < <(rconf get); [ -n "$cur_type" ] && dtype="$cur_type"
else
    IFS='|' read -r drive dtype < <(rconf get)
    if [ -z "$drive" ]; then
        found="$(rconf find)" || {
            [ $? -eq 3 ] || { c_warn "Không tìm được ổ OneDrive của tài khoản (Microsoft Graph)."; exit 1; }
            [ -n "$token" ] || authorize
            # the new token written first, then the drive looked up with it
            rconf set "" personal; token=""
            found="$(rconf find)" || { c_warn "Không tìm được ổ OneDrive của tài khoản (Microsoft Graph)."; exit 1; }
        }
        IFS='|' read -r drive dtype <<< "$found"
    fi
    [ -n "$dtype" ] || dtype=personal
fi
rconf set "$drive" "$dtype"
rclone lsd onedrive: --max-depth 1 >/dev/null || { c_warn "rclone không đọc được OneDrive (xem ONEDRIVE_DRIVE_ID)."; exit 1; }
mkdir -p "$ONEDRIVE_MOUNT" "$ONEDRIVE_CACHE" "$HOME/.config/systemd/user"
cat > "$HOME/.config/systemd/user/rclone-onedrive.service" <<UNIT
# Sinh bởi dotfiles/scripts/onedrive.sh – sửa ở config.env rồi chạy lại script.
[Unit]
Description=OneDrive (rclone mount, tải khi mở) → $u_mount
After=network-online.target
Wants=network-online.target

[Service]
Type=notify
ExecStart=/usr/bin/rclone mount onedrive: "$u_mount" \\
    --vfs-cache-mode full --cache-dir "$u_cache" \\
    --vfs-cache-max-size $ONEDRIVE_CACHE_MAX --vfs-cache-max-age 720h \\
    --dir-cache-time 1h --poll-interval 1m --log-level NOTICE
ExecStop=/usr/bin/fusermount3 -uz "$u_mount"
Restart=on-failure
RestartSec=10

[Install]
WantedBy=default.target
UNIT
systemctl --user daemon-reload
systemctl --user enable rclone-onedrive.service
systemctl --user restart rclone-onedrive.service

c_info "Xong."
cat <<INFO
   $ONEDRIVE_SYNC_DIR   đồng bộ thật, hai chiều, dùng được khi mất mạng (OneDriveGUI)
   $ONEDRIVE_MOUNT      toàn bộ OneDrive, file tải khi mở (cần mạng)
   Trạng thái: icon OneDriveGUI trên khay; mount: systemctl --user status rclone-onedrive
   Thêm/bớt thư mục giữ trên máy: sửa ONEDRIVE_SYNC_LIST trong config.env rồi chạy lại script.
INFO
