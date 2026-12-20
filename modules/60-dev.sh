# shellcheck shell=bash
# title: Lập trình
# desc: Công cụ lập trình: trình soạn code, .NET, Node, Docker.
# desc[en]: Programming tools: code editors, .NET, Node, Docker.
# desc[zh]: 编程工具：代码编辑器、.NET、Node、Docker。
# detail: VSCode, Rider, .NET (gói Arch + SDK 9, 10, 11 mới nhất của Microsoft cạnh SDK của Arch, cho project nhắm .NET 9 / 10 / 11, ghim SDK và C# Dev Kit), Node, Docker, Rust, Go, Java, CMake / Ninja / Meson, LLDB, Git LFS, uv… (packages/dev.txt); bật Docker, thêm bạn vào nhóm docker; Rust: toolchain stable + target wasm32
# title[en]: Development
# detail[en]: VSCode, Rider, .NET (Arch's package + Microsoft's newest SDKs 9, 10 and 11 next to Arch's, for projects on .NET 9 / 10 / 11, pinned SDKs and C# Dev Kit), Node, Docker, Rust, Go, Java, CMake / Ninja / Meson, LLDB, Git LFS, uv… (packages/dev.txt); turns Docker on and adds you to the docker group; Rust: stable toolchain + wasm32 target
# title[zh]: 编程开发
# detail[zh]: VSCode、Rider、.NET（Arch 软件包 + 与 Arch SDK 并存的微软最新 9、10、11 SDK，供面向 .NET 9 / 10 / 11 的项目、固定 SDK 的项目和 C# Dev Kit 使用）、Node、Docker、Rust、Go、Java、CMake / Ninja / Meson、LLDB、Git LFS、uv…（packages/dev.txt）；启用 Docker 并将你加入 docker 组；Rust：stable 工具链 + wasm32 目标
# warn: Thêm bạn vào nhóm docker — tương đương quyền root (ai trong nhóm cũng điều khiển được cả máy qua docker).
# warn[en]: Adds you to the docker group — the same as root (anyone in it controls the whole machine through docker).
# warn[zh]: 将你加入 docker 组——等同 root 权限（组内成员可通过 docker 控制整台机器）。
# default: off
# group: Ứng dụng
# option: PKGS_DEV | packages:dev | all | Công cụ lập trình
# label[en]: PKGS_DEV | Development tools
# label[zh]: PKGS_DEV | 开发工具
# hint: PKGS_DEV | Bỏ chọn phần mềm bạn không cần; chọn "Cài tất cả" để cài hết.
# hint[en]: PKGS_DEV | Untick what you don't need; "Install all" installs everything.
# hint[zh]: PKGS_DEV | 取消勾选不需要的软件；选择“全部安装”即全部安装。
# .NET: Arch's dotnet-sdk is built from source — only the 1xx SDKs of the newest major (11). A project
# on another major (net9.0, a global.json pinning 10.0.4xx — C# Dev Kit asks for 10.0.400 or later too)
# found no SDK. For each major in DOTNET_MAJORS, Microsoft's newest SDK (its runtimes come with it) — from
# Microsoft's release list, the same list and sha512 its dotnet-install script uses, checked against that
# sha512 — goes in the system's own folder (/usr/share/dotnet) next to Arch's — the one `dotnet` (Arch's
# host, the newest) sees them all: no DOTNET_ROOT, nothing ahead in PATH, nothing hidden. Only folders not
# there yet go in (sdk/<v>, shared/<fw>/<v>, packs/<pack>/<v>, sdk-manifests/<band>, templates/<v>,
# metadata/workloads/<x>) — never Arch's dotnet or host/, never a file pacman owns; what went in is listed
# in .hoangducdt-dot-sdk<major>, and a newer patch takes the place of the one listed there.
# The archive is checked and unpacked by root in root's own folder: never a file the user can still
# change between the check and the copy. Nothing in ~/.dotnet is run, or written.
DOTNET_MAJORS="${DOTNET_MAJORS:-9 10 11}"
DOTNET_METADATA="${DOTNET_METADATA:-https://builds.dotnet.microsoft.com/dotnet/release-metadata}"
DOTNET_SYSTEM="${DOTNET_SYSTEM:-/usr/share/dotnet}"
DOTNET_STAGE="${DOTNET_STAGE:-/var/tmp}"
# the lowest feature band worth a download (SDK <major>.0.<band>xx): 10 → 4xx (C# Dev Kit, pins seen); others any
dotnet_min_band() { case "$1" in 10) echo 4 ;; *) echo 1 ;; esac; }
# an SDK of major $1, band dotnet_min_band or later, whole, in the system's folder: its version (the newest), or nothing
dotnet_sys_sdk() {
    local m="$1" d v best="" min
    min="$(dotnet_min_band "$m")"
    for d in "$DOTNET_SYSTEM"/sdk/"$m".0.*; do
        v="${d##*/}"
        [[ "$v" =~ ^$m\.0\.([1-9][0-9]*)[0-9]{2}$ && -f "$d/dotnet.dll" ]] || continue
        [ "${BASH_REMATCH[1]}" -ge "$min" ] || continue
        [ -z "$best" ] || [ "${v##*.}" -gt "${best##*.}" ] && best="$v"
    done
    [ -n "$best" ] && echo "$best"
}
# the env files an older version of this module wrote (Microsoft's SDK in ~/.dotnet, first in PATH with
# DOTNET_ROOT): they hid the system's SDKs (audit 10 R3#3) — taken away. ~/.dotnet itself is the user's: left.
dotnet_env_off() {
    local f
    for f in "$HOME/.config/fish/conf.d/dotnet.fish" "$HOME/.config/environment.d/60-dotnet.conf"; do
        grep -qs 'hoangducdt-dot (module 60-dev)' "$f" || continue
        if dry; then echo "[dry-run] rm $f"; else rm -f -- "$f"; fi
    done
    as_root rm -f -- /etc/profile.d/hoangducdt-dotnet.sh || true
}
dotnet_sdks() {
    local m
    dotnet_env_off
    for m in $DOTNET_MAJORS; do
        [[ "$m" =~ ^[1-9][0-9]?$ ]] && dotnet_sdk "$m"
    done
    return 0
}
dotnet_sdk() {
    local m="$1" rid tmp have cache="${XDG_CACHE_HOME:-$HOME/.cache}/hoangducdt-dot"
    local rel="$DOTNET_METADATA/$m.0/releases.json"
    [ -x "$DOTNET_SYSTEM/dotnet" ] || dry || return 0
    case "$(uname -m)" in x86_64) rid=linux-x64 ;; aarch64) rid=linux-arm64 ;; *) return 0 ;; esac
    have="$(dotnet_sys_sdk "$m")"
    if dry; then
        echo "[dry-run] .NET SDK $m.0 ($rid, sha512 from $rel) -> $DOTNET_SYSTEM${have:+ (có $have)}"; return 0
    fi
    # (~230 MB: in the cache, not /tmp — a tmpfs holds it in RAM; one left by a run cut off goes first)
    mkdir -p "$cache" && rm -rf "$cache"/dotnet.?????? && tmp="$(mktemp -d "$cache/dotnet.XXXXXX")" || return 0
    dotnet_fetch "$tmp" "$rid" "$have" "$m" "$rel"; rm -rf "$tmp"
}
# curl for the release list and the SDK: a stalled link fails, not hangs the install (audit 8 R5#F5)
dotnet_curl() { untrusted curl -fsSL --proto =https --tlsv1.2 --connect-timeout 20 --retry 2 --speed-time 60 --speed-limit 1024 "$@"; }
# download into $1 (removed by the caller), then root checks and puts it in
dotnet_fetch() {
    local tmp="$1" rid="$2" have="$3" m="$4" rel="$5" v url hash min
    min="$(dotnet_min_band "$m")"
    dotnet_curl -o "$tmp/releases.json" "$rel" || {
        [ -n "$have" ] && { info ".NET SDK %1 đã có trong %2" "$have" "$DOTNET_SYSTEM"; return 0; }
        soft_fail "Không cài được .NET SDK %1 của Microsoft (cần mạng)" "$m"; return 0; }
    v="$(jq -r '."latest-sdk" // empty' "$tmp/releases.json" 2>/dev/null)"
    if [[ "$v" =~ ^$m\.0\.([1-9][0-9]*)[0-9]{2}$ ]] && [ "${BASH_REMATCH[1]}" -lt "$min" ]; then
        info "Microsoft chưa có .NET SDK %1 trở lên (bản mới nhất: %2) — không tải" "$m.0.${min}00" "$v"; return 0
    fi
    [ "$v" = "$have" ] && { info ".NET SDK %1 đã có trong %2" "$have" "$DOTNET_SYSTEM"; return 0; }
    url="$(jq -r --arg v "$v" --arg rid "$rid" '[.releases[] | ((.sdks // []) + [.sdk])[] | select(. != null and .version == $v)][0].files[]
        | select(.rid == $rid and (.name | endswith(".tar.gz"))) | .url + " " + .hash' "$tmp/releases.json" 2>/dev/null | head -n1)"
    hash="${url#* }"; url="${url%% *}"
    if ! [[ "$v" =~ ^$m\.0\.[0-9]+$ && "$url" == https://builds.dotnet.microsoft.com/* && "$hash" =~ ^[0-9a-f]{128}$ ]]; then
        soft_fail "Danh sách bản .NET của Microsoft không đọc được — không cài SDK %1" "$m.0"; return 0
    fi
    dotnet_curl -o "$tmp/sdk.tar.gz" "$url" || { soft_fail "Không cài được .NET SDK %1 của Microsoft (cần mạng)" "$m"; return 0; }
    if as_root bash -c "$DOTNET_ROOTSH" dotnet-sdk "$tmp/sdk.tar.gz" "$hash" "$v" "$DOTNET_SYSTEM" "$DOTNET_STAGE" ".hoangducdt-dot-sdk$m"; then
        info ".NET SDK %1 của Microsoft đã cài vào %2" "$v" "$DOTNET_SYSTEM"
    else
        soft_fail "Không cài được .NET SDK %1 vào %2" "$v" "$DOTNET_SYSTEM"
    fi
}
# (as root) $1 archive (the user's: copied first, then checked) $2 sha512 $3 version $4 the system's
# folder $5 where root's own scratch folder goes $6 the list of what went in (in $4)
# shellcheck disable=SC2016  # run by bash -c: expanded there
DOTNET_ROOTSH='set -eu
src="$1" hash="$2" v="$3" sys="$4" mark="$4/$6"
st="$(mktemp -d "$5/hoangducdt-dotnet.XXXXXX")"; trap '\''rm -rf -- "$st"'\'' EXIT
cp -- "$src" "$st/sdk.tar.gz"
(cd "$st" && printf "%s  sdk.tar.gz\n" "$hash" | sha512sum -c --quiet >/dev/null 2>&1) || { echo "sha512 sai" >&2; exit 1; }
mkdir "$st/x"; tar -xzf "$st/sdk.tar.gz" -C "$st/x" --no-same-owner --no-same-permissions
[ -f "$st/x/sdk/$v/dotnet.dll" ] || exit 1
old=""; [ -f "$mark" ] && old="$(cat "$mark")"
new=""
for leaf in "$st"/x/sdk/* "$st"/x/sdk-manifests/* "$st"/x/templates/* "$st"/x/shared/*/* "$st"/x/packs/*/* "$st"/x/metadata/workloads/*; do
    [ -d "$leaf" ] || continue
    rel="${leaf#"$st"/x/}"
    if [ ! -e "$sys/$rel" ]; then
        mkdir -p "$sys/$(dirname "$rel")"; cp -R -- "$leaf" "$sys/$rel.hd-new"; mv -T -- "$sys/$rel.hd-new" "$sys/$rel"
        new="$new$rel
"
    elif printf "%s\n" "$old" | grep -qxF -- "$rel"; then
        new="$new$rel
"
    fi
done
printf "%s" "$new" | while IFS= read -r rel; do chmod -R u+rwX,go+rX,go-w -- "$sys/$rel"; done
printf "%s" "$new" > "$mark.new"; mv -T -- "$mark.new" "$mark"
printf "%s\n" "$old" | while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    printf "%s" "$new" | grep -qxF -- "$rel" && continue
    case "$rel" in *..*|/*) continue ;; esac
    rm -rf -- "${sys:?}/$rel"
done'

main() {
    local list
    mapfile -t list < <(picked dev "${PKGS_DEV-all}")
    pkg_install "${list[@]}" || return 1
    # rustup chỉ là trình quản lý: chưa có toolchain mặc định thì cargo/rustc không chạy được.
    # Cài stable + target wasm32 (Rust → WebAssembly, build bằng trunk); toolchain đã đặt thì giữ nguyên.
    if printf '%s\n' "${list[@]}" | grep -qx rustup && command -v rustup >/dev/null; then
        rustup default >/dev/null 2>&1 || run untrusted rustup default stable \
            || soft_fail "Không cài được Rust stable (cần mạng) — chạy: rustup default stable"
        run untrusted rustup target add wasm32-unknown-unknown \
            || soft_fail "Không thêm được target wasm32 — chạy: rustup target add wasm32-unknown-unknown"
    fi
    if printf '%s\n' "${list[@]}" | grep -qx dotnet-sdk; then dotnet_sdks; else dotnet_env_off; fi
    svc_enable --now docker.service || soft_fail "Không bật được docker.service"
    group_add docker || soft_fail "Không thêm được %1 vào nhóm docker" "$USER"
    # first use (audit 6 R4 F4): what each tool still needs, done here or said
    has() { printf '%s\n' "${list[@]}" | grep -qx "$1"; }
    # npm -g as the user went to /usr (EACCES): packages of the user's own in ~/.local (its bin is in PATH)
    # (read from ~/.npmrc: running npm here — dry-run too — made ~/.npm in the home)
    if has npm && [ -z "${NPM_CONFIG_PREFIX:-}" ] && ! grep -qsE '^[[:space:]]*prefix[[:space:]]*=' "$HOME/.npmrc"; then
        run npm config set prefix "$HOME/.local" || soft_fail "Không đặt được thư mục cài gói npm toàn cục"
    fi
    # the docker group counts only in a new login session
    id -nG 2>/dev/null | tr ' ' '\n' | grep -qx docker \
        || info "docker không cần sudo sau khi đăng xuất rồi đăng nhập lại (nhóm docker mới thêm)"
    # (also steps the shell shows, Settings → About, until done — audit 7 R4#F9)
    if has github-cli && ! gh auth status >/dev/null 2>&1; then info "GitHub CLI: đăng nhập bằng gh auth login"; next_step gh-login; fi
    # CodeQL on this machine before a push (scripts/codeql.sh of the shell and of this repo): the gh
    # extension and its CLI (~400 MB, downloaded by its first run) — its CLI's file there = done
    if has github-cli && ! compgen -G "${XDG_DATA_HOME:-$HOME/.local/share}/gh/extensions/gh-codeql/dist/release/*/codeql" >/dev/null; then
        info "CodeQL: cài bằng gh extension install github/gh-codeql rồi gh codeql version (tải CLI)"; next_step gh-codeql
    fi
    if has playwright-cli && ! compgen -G "$HOME/.cache/ms-playwright/chromium*" >/dev/null; then
        info "playwright-cli: tải trình duyệt một lần bằng playwright-cli install-browser"; next_step playwright-browser
    fi
    return 0
}
