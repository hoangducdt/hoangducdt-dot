#!/usr/bin/env bash
set -euo pipefail

DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../lib/config.sh
. "$DOT/lib/config.sh"
# shellcheck source=../lib/mounts.sh
. "$DOT/lib/mounts.sh"
STEAM="$HOME/.local/share/Steam"
# shellcheck source=../lib/i18n.sh
. "$DOT/lib/i18n.sh"

if pgrep -x steam >/dev/null || pgrep -f 'steamwebhelper' >/dev/null; then
    t "Steam đang chạy – bỏ qua (thoát Steam rồi chạy lại)." >&2; echo >&2; exit 75
fi
mkdir -p "$STEAM/steamapps" "$STEAM/config"
for f in "$STEAM/steamapps/libraryfolders.vdf" "$STEAM/config/libraryfolders.vdf"; do
    [ -s "$f" ] || printf '"libraryfolders"\n{\n}\n' > "$f"
done

libs=() seen=" "
IFS=';' read -r -a STEAM_LIBRARIES <<< "${STEAM_LIBS:-};${STEAM_DEFAULT_LIBRARY:-}"
trim() { local x="$1"; x="${x#"${x%%[![:space:]]*}"}"; x="${x%"${x##*[![:space:]]}"}"; while [ "${#x}" -gt 1 ] && [ "${x%/}" != "$x" ]; do x="${x%/}"; done; printf '%s' "$x"; }
STEAM_DEFAULT_LIBRARY="$(trim "${STEAM_DEFAULT_LIBRARY:-}")"
for l in "${STEAM_LIBRARIES[@]}"; do
    l="$(trim "$l")"
    [ -n "$l" ] || continue
    [[ "$seen" == *" $l "* ]] && continue
    seen+="$l "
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

STL_BAD="$(t "%1 hỏng — giữ lại ở %2, tạo mới" "{0}" "{1}")" \
STL_ADD="$(t "%1  (thư viện %2)" "{0}" "{1}")" \
STL_DEF_LATER="$(t "★ mặc định: chọn %1 khi cài game đầu tiên (chưa có tài khoản Steam nào trên máy)" "{0}")" \
STL_DEF="$(t "★ mặc định: %1" "{0}")" \
python3 -I - "$STEAM" "${STEAM_DEFAULT_LIBRARY:-}" "${libs[@]}" <<'EOF'
import os, re, sys, glob, random, shutil

def msg(key, *a):
    s = os.environ.get(key, key)
    for i, v in enumerate(a): s = s.replace('{%d}' % i, str(v))
    return s

steam, default, libs = sys.argv[1], sys.argv[2], sys.argv[3:]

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
        if open(p, encoding='utf-8').read() == new: return
        shutil.copy2(p, p + '.bak')
    write_whole(p, new)

def write_whole(p, text):
    tmp = p + '.sell-tmp'
    with open(tmp, 'w', encoding='utf-8') as f: f.write(text)
    if os.path.exists(p): shutil.copymode(p, tmp)
    os.replace(tmp, p)

def marker(lib):
    p = os.path.join(lib, 'libraryfolder.vdf')
    if os.path.exists(p):
        try:
            return load(p)['libraryfolder']['contentid']
        except Exception:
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
shown = set()
steam_cid = str(random.getrandbits(63))
for f in files:
    if not os.path.exists(f): continue
    root = load(f).setdefault('libraryfolders', {}) if os.path.getsize(f) else {}
    data = {'libraryfolders': root}
    paths = {v.get('path'): k for k, v in root.items() if isinstance(v, dict)}
    if '0' not in root:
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

if default and default in index_of:
    accounts = glob.glob(os.path.join(steam, 'userdata', '*', 'config', 'localconfig.vdf'))
    if not accounts:
        print('   ' + msg('STL_DEF_LATER', default))
    for p in accounts:
        txt = open(p, encoding='utf-8').read()
        new, n = re.subn(r'("LastInstallFolderIndex"\s+)"\d+"', rf'\1"{index_of[default]}"', txt)
        if n == 0:
            new = re.sub(r'("UserLocalConfigStore"\s*\{)', rf'\1\n\t"LastInstallFolderIndex"\t\t"{index_of[default]}"', txt, count=1)
        if new != txt:
            shutil.copy2(p, p + '.bak'); write_whole(p, new)
    if accounts: print('   ' + msg('STL_DEF', default))
EOF
t "Thư viện Steam: xong."; echo
