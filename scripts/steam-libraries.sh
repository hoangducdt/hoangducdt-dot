#!/usr/bin/env bash
# Khai báo thư viện game Steam theo config.env (STEAM_LIBS — thư mục cách nhau bằng ";" —, STEAM_DEFAULT_LIBRARY).
# - Thư viện đã có trên ổ (có libraryfolder.vdf) được dùng lại nguyên contentid → Steam nhận lại game đã cài.
# - Thư viện chưa có thì tạo mới. Ổ chưa gắn thì bỏ qua.
# Chạy một lần lúc cài máy (install.sh, nhóm GAME); chạy tay lại khi đổi STEAM_LIBRARIES.
# - Máy mới (Steam chưa chạy lần nào): tạo sẵn libraryfolders.vdf để lần đầu Steam đã thấy các ổ.
# - Ổ mặc định (★) lưu theo tài khoản Steam (LastInstallFolderIndex trong localconfig.vdf): máy mới chưa
#   có tài khoản thì ghi vào steam-default-pending (thư mục state của bộ cài); unit
#   hoangducdt-steam-default.path chạy `steam-libraries.sh --pending` mỗi khi Steam ghi config.vdf
#   (lúc thoát) → đặt cho tài khoản chưa tự chọn ★, xoá pending, tắt unit.
#   (Đã thử 2026-12-18, máy đo: ghi LastInstallFolderIndex lúc Steam đang chạy → Steam không đọc lại, ★ giữ
#   nguyên, và lúc thoát Steam ghi đè giá trị cũ — nên chỉ ghi khi Steam đã tắt; Steam đọc khi mở lên.)
# Steam đang chạy thì không làm gì (Steam ghi đè file khi thoát) và thoát 75: module báo cảnh báo, không
# báo "xong" (audit 6 R1#H1).
set -euo pipefail

DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# config.env under the installer's picks (lib/config.sh)
# shellcheck source=../lib/config.sh
. "$DOT/lib/config.sh"
# shellcheck source=../lib/mounts.sh
. "$DOT/lib/mounts.sh"
STEAM="$HOME/.local/share/Steam"
# shellcheck source=../lib/i18n.sh
. "$DOT/lib/i18n.sh"

STATE="${DOT_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot}"
PEND="$STATE/steam-default-pending"
steam_on() { pgrep -x steam >/dev/null || pgrep -f 'steamwebhelper' >/dev/null; }
# --pending (the path unit): only the default kept from the install, once Steam has ended (it writes
# config.vdf on its way out: waited for, STL_WAIT seconds)
ONLY_MISSING=""
if [ "${1:-}" = --pending ]; then
    [ -s "$PEND" ] || exit 0
    w="${STL_WAIT:-60}"; while steam_on && [ "$w" -gt 0 ]; do sleep 1; w=$((w - 1)); done
    STEAM_LIBS=""; STEAM_DEFAULT_LIBRARY="$(head -n 1 -- "$PEND")"; ONLY_MISSING=1
fi
if steam_on; then
    t "Steam đang chạy – bỏ qua (thoát Steam rồi chạy lại)." >&2; echo >&2; exit 75
fi
# Máy mới: tạo khung thư mục + file rỗng; trình cài của Steam giải nén vào đây mà không xoá file có sẵn.
mkdir -p "$STEAM/steamapps" "$STEAM/config"
for f in "$STEAM/steamapps/libraryfolders.vdf" "$STEAM/config/libraryfolders.vdf"; do
    [ -s "$f" ] || printf '"libraryfolders"\n{\n}\n' > "$f"
done

# Mỗi thư mục: bỏ khoảng trắng hai đầu và "/" cuối, không trùng; thư viện mặc định chưa có trong
# danh sách thì thêm vào (Steam chỉ đặt mặc định được cho một thư viện nó biết).
libs=() seen=" "
IFS=';' read -r -a STEAM_LIBRARIES <<< "${STEAM_LIBS:-};${STEAM_DEFAULT_LIBRARY:-}"
trim() { local x="$1"; x="${x#"${x%%[![:space:]]*}"}"; x="${x%"${x##*[![:space:]]}"}"; while [ "${#x}" -gt 1 ] && [ "${x%/}" != "$x" ]; do x="${x%/}"; done; printf '%s' "$x"; }
STEAM_DEFAULT_LIBRARY="$(trim "${STEAM_DEFAULT_LIBRARY:-}")"
for l in "${STEAM_LIBRARIES[@]}"; do
    l="$(trim "$l")"
    [ -n "$l" ] || continue
    [[ "$seen" == *" $l "* ]] && continue
    seen+="$l "
    # chỉ đường dẫn tuyệt đối; không bao giờ chỗ tạm (chỗ xem ổ của bộ cài trong /run: mất khi cài xong)
    case "$l" in
        /run/*|/proc/*|/sys/*|/dev/*|*/hoangducdt-dot.*/drives/*) echo "   bỏ qua $l (chỗ tạm, không phải thư mục trên ổ — chọn lại trong bộ cài)" >&2; continue ;;
        /*) ;;
        *) echo "   bỏ qua $l (không phải đường dẫn tuyệt đối)" >&2; continue ;;
    esac
    if drive_unmounted "$l"; then
        echo "   bỏ qua $l (ổ chưa gắn)"; continue
    fi
    mkdir -p "$l/steamapps" || { echo "   bỏ qua $l (không tạo được thư mục)" >&2; continue; }
    libs+=("$l")
done

# the Python part's lines in the install's language ({0} {1}: filled in there; audit 6 R4)
STL_BAD="$(t "%1 hỏng — giữ lại ở %2, tạo mới" "{0}" "{1}")" \
STL_ADD="$(t "%1  (thư viện %2)" "{0}" "{1}")" \
STL_DEF_LATER="$(t "★ %1 thành thư viện mặc định sau lần đầu đăng nhập rồi thoát Steam (chưa có tài khoản Steam nào trên máy)" "{0}")" \
STL_DEF="$(t "★ mặc định: %1" "{0}")" \
STL_PEND="$PEND" STL_ONLY_MISSING="$ONLY_MISSING" \
python3 -I - "$STEAM" "${STEAM_DEFAULT_LIBRARY:-}" "${libs[@]}" <<'EOF'
import os, re, sys, glob, random, shutil

def msg(key, *a):
    s = os.environ.get(key, key)
    for i, v in enumerate(a): s = s.replace('{%d}' % i, str(v))
    return s

steam, default, libs = sys.argv[1], sys.argv[2], sys.argv[3:]

# ── VDF (KeyValues dạng text) tối giản: giữ thứ tự khoá ──
def parse(text):
    toks = re.findall(r'"((?:[^"\\]|\\.)*)"|([{}])', text)
    pos = 0
    def block():
        nonlocal pos
        d = {}
        while pos < len(toks):
            s, br = toks[pos]
            if br == '}': pos += 1; return d
            pos += 1
            ns, nbr = toks[pos]
            if nbr == '{': pos += 1; d[s] = block()
            else: pos += 1; d[s] = ns
        return d
    return block()

def dump(d, ind=0):
    out, t = [], '\t' * ind
    for k, v in d.items():
        if isinstance(v, dict):
            out += [f'{t}"{k}"', f'{t}{{'] + dump(v, ind + 1) + [f'{t}}}']
        else:
            out.append(f'{t}"{k}"\t\t"{v}"')
    return out

def load(p): return parse(open(p, encoding='utf-8').read())
def save(p, d):
    new = '\n'.join(dump(d)) + '\n'
    if os.path.exists(p):
        if open(p, encoding='utf-8').read() == new: return   # không đổi gì thì không ghi
        shutil.copy2(p, p + '.bak')
    write_whole(p, new)

def write_whole(p, text):  # next to it, then renamed over it: never half a file
    tmp = p + '.sell-tmp'
    with open(tmp, 'w', encoding='utf-8') as f: f.write(text)
    if os.path.exists(p): shutil.copymode(p, tmp)
    os.replace(tmp, p)

def marker(lib):  # libraryfolder.vdf trên ổ: giữ contentid cũ nếu có
    p = os.path.join(lib, 'libraryfolder.vdf')
    if os.path.exists(p):
        try:
            return load(p)['libraryfolder']['contentid']
        except Exception:
            # broken (cut short, edited): kept aside, a new marker written — the script went on to the next
            # drive instead of stopping (audit 6 R1#L9)
            shutil.copy2(p, p + '.bad'); os.remove(p)
            print('   ! ' + msg('STL_BAD', p, p + '.bad'))
    cid = str(random.getrandbits(63))
    save(p, {'libraryfolder': {'contentid': cid, 'label': ''}})
    return cid

def disk_size(lib):
    st = os.statvfs(lib); return str(st.f_blocks * st.f_frsize)

files = [os.path.join(steam, 'steamapps', 'libraryfolders.vdf'),
         os.path.join(steam, 'config', 'libraryfolders.vdf')]
index_of = {}
shown = set()   # mỗi thư viện chỉ in một lần (có hai file libraryfolders.vdf)
steam_cid = str(random.getrandbits(63))  # cùng một mã cho thư viện 0 ở cả hai file
for f in files:
    if not os.path.exists(f): continue
    root = load(f).setdefault('libraryfolders', {}) if os.path.getsize(f) else {}
    data = {'libraryfolders': root}
    paths = {v.get('path'): k for k, v in root.items() if isinstance(v, dict)}
    if '0' not in root:  # thư viện 0 luôn là chính thư mục Steam (máy mới chưa có)
        root['0'] = {'path': steam, 'label': '', 'contentid': steam_cid, 'totalsize': '0',
                     'update_clean_bytes_tally': '0', 'time_last_update_verified': '0', 'apps': {}}
        paths[steam] = '0'
    for lib in libs:
        if lib in paths: continue
        k = str(max([int(x) for x in root if x.isdigit()] + [-1]) + 1)
        root[k] = {'path': lib, 'label': '', 'contentid': marker(lib), 'totalsize': disk_size(lib),
                   'update_clean_bytes_tally': '0', 'time_last_update_verified': '0', 'apps': {}}
        paths[lib] = k
        if lib not in shown: print('   + ' + msg('STL_ADD', lib, k)); shown.add(lib)
    save(f, data)
    index_of = paths

# Ổ mặc định khi cài game (★ trong Steam → Storage): LastInstallFolderIndex trong localconfig.vdf mỗi tài khoản.
if default and default in index_of:
    accounts = glob.glob(os.path.join(steam, 'userdata', '*', 'config', 'localconfig.vdf'))
    pend, only_missing = os.environ.get('STL_PEND', ''), os.environ.get('STL_ONLY_MISSING') == '1'
    if not accounts:
        # no account signed in on this machine yet: nothing to write it in (audit 6 R1#L8) — kept for the
        # path unit (--pending), set after the first session
        if not only_missing: print('   ' + msg('STL_DEF_LATER', default))
        if pend:
            os.makedirs(os.path.dirname(pend), exist_ok=True)
            write_whole(pend, default + '\n')
    for p in accounts:
        txt = open(p, encoding='utf-8').read()
        # (the kept default: never over one the user picked in Steam since)
        if only_missing and re.search(r'"LastInstallFolderIndex"\s+"\d+"', txt): continue
        new, n = re.subn(r'("LastInstallFolderIndex"\s+)"\d+"', rf'\1"{index_of[default]}"', txt)
        if n == 0:  # chưa có khoá: thêm vào khối gốc UserLocalConfigStore
            new = re.sub(r'("UserLocalConfigStore"\s*\{)', rf'\1\n\t"LastInstallFolderIndex"\t\t"{index_of[default]}"', txt, count=1)
        if new != txt:
            shutil.copy2(p, p + '.bak'); write_whole(p, new)
    if accounts:
        print('   ' + msg('STL_DEF', default))
        if pend and os.path.exists(pend): os.remove(pend)
EOF
# the kept default set: its unit has nothing left to do
if [ -n "$ONLY_MISSING" ] && [ ! -e "$PEND" ]; then systemctl --user disable --now hoangducdt-steam-default.path >/dev/null 2>&1 || true; fi
t "Thư viện Steam: xong."; echo
