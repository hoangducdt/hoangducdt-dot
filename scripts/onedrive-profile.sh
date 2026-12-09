#!/usr/bin/env bash
# OneDrive, the part that needs no network and no sign-in: the client's config (~/.config/onedrive/config
# + sync_list) from config.env, and a OneDriveGUI profile pointing at it, so OneDriveGUI lists the
# account right away and only the Microsoft sign-in is left (its "Login" button).
# Run by modules/76-onedrive.sh at install and by scripts/onedrive.sh; safe to run again.
# DOT_DRY=1: only says what it would write.
set -euo pipefail

DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../lib/config.sh
. "$DOT/lib/config.sh"

cfg="$HOME/.config/onedrive"
gui="$HOME/.config/onedrive-gui"
: "${ONEDRIVE_SYNC_DIR:?ONEDRIVE_SYNC_DIR trống (config.env)}"

new_cfg="$(cat <<EOF
# Sinh bởi dotfiles/scripts/onedrive-profile.sh – sửa ở config.env rồi chạy lại scripts/onedrive.sh.
sync_dir = "$ONEDRIVE_SYNC_DIR"
# Đẩy thay đổi trên máy lên ngay (inotify), kéo thay đổi từ cloud mỗi 5 phút.
monitor_interval = "300"
# Không đồng bộ file tạm của trình soạn thảo / Office.
skip_file = "~*|.~*|*.tmp|*.swp|*.partial"
# IPv6 + HTTP/2 làm abraunegg treo giữa chừng (kết nối mở nhưng không có dữ liệu): dùng IPv4 + HTTP/1.1.
ip_protocol_version = "1"
force_http_11 = "true"
EOF
)"
new_list="$(sync_list_lines "${ONEDRIVE_SYNC_FOLDERS:-}")"

if [ "${DOT_DRY:-0}" = 1 ]; then
    echo "[dry-run] ghi $cfg/config (sync_dir = $ONEDRIVE_SYNC_DIR), $cfg/sync_list"
    echo "[dry-run] thêm profile OneDriveGUI → $gui/profiles"
    exit 0
fi

mkdir -p "$cfg" "$gui"
[ "$(cat "$cfg/config" 2>/dev/null)" = "$new_cfg" ] || printf '%s\n' "$new_cfg" > "$cfg/config"
# sync_list changed → scripts/onedrive.sh needs --resync; it compares the same file, so it is
# written here only when there is none yet (onedrive.sh owns later changes)
[ -e "$cfg/sync_list" ] || { [ -n "$new_list" ] && printf '%s\n' "$new_list" > "$cfg/sync_list"; } || true

# The OneDriveGUI profile: one section whose config_file is this config (kept when already there,
# the person's other profiles untouched). Auto-sync only once signed in: before that it only fails.
python3 -I - "$gui/profiles" "$cfg/config" "$([ -s "$cfg/refresh_token" ] && echo 1 || echo 0)" <<'PY'
import configparser, os, sys
path, conf, signed = sys.argv[1], sys.argv[2], sys.argv[3] == "1"
p = configparser.ConfigParser()
p.read(path)
name = next((s for s in p.sections()
             if os.path.realpath(os.path.expanduser(p[s].get("config_file", "").strip('"'))) == os.path.realpath(conf)), None)
if name is None:
    name, n = "OneDrive", 2
    while p.has_section(name):
        name, n = f"OneDrive-{n}", n + 1
    p[name] = {"config_file": conf, "auto_sync": "False", "account_type": "", "free_space": ""}
if signed:
    p[name]["auto_sync"] = "True"
with open(path, "w") as f:
    p.write(f)
print(f"OneDriveGUI: profile [{name}] → {conf}")
PY

# OneDriveGUI's settings once it has made them (its first start): open minimised to the tray (else
# its window pops up at every login), and its debug log off — on by its defaults, the client then
# runs -v and writes ~60 MB of log per sync cycle to /tmp (RAM), a core busy ~30 s every ~5 min
# (audit 5 R5#2). The same edit runs before each start at login (modules/76-onedrive.sh): the GUI
# writes its settings back on exit
[ ! -f "$gui/gui_settings" ] || sed -i -e '/^start_minimized/s/False/True/' -e '/^show_debug/s/True/False/' \
    -e '/^save_debug/s/True/False/' -e '/^debug_level/s/DEBUG/INFO/' "$gui/gui_settings"
