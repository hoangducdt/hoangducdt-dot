# shellcheck shell=bash
# title: Lập trình
# desc: Công cụ lập trình: trình soạn code, .NET, Node, Docker.
# desc[en]: Programming tools: code editors, .NET, Node, Docker.
# desc[zh]: 编程工具：代码编辑器、.NET、Node、Docker。
# detail: VSCode, Rider, .NET (gói Arch + SDK 10.0 mới nhất của Microsoft trong ~/.dotnet, cho C# Dev Kit), Node, Docker, Rust, Go, Java, CMake / Ninja / Meson, LLDB, Git LFS, uv… (packages/dev.txt); bật Docker, thêm bạn vào nhóm docker; Rust: toolchain stable + target wasm32
# title[en]: Development
# detail[en]: VSCode, Rider, .NET (Arch's package + Microsoft's newest 10.0 SDK in ~/.dotnet, for C# Dev Kit), Node, Docker, Rust, Go, Java, CMake / Ninja / Meson, LLDB, Git LFS, uv… (packages/dev.txt); turns Docker on and adds you to the docker group; Rust: stable toolchain + wasm32 target
# title[zh]: 编程开发
# detail[zh]: VSCode、Rider、.NET（Arch 软件包 + 微软最新的 10.0 SDK，位于 ~/.dotnet，供 C# Dev Kit 使用）、Node、Docker、Rust、Go、Java、CMake / Ninja / Meson、LLDB、Git LFS、uv…（packages/dev.txt）；启用 Docker 并将你加入 docker 组；Rust：stable 工具链 + wasm32 目标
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
# The .NET SDK from Microsoft in ~/.dotnet, next to Arch's: Arch builds .NET from source, which gives only
# the 10.0.1xx SDKs, and C# Dev Kit (C# Doctor) asks for 10.0.400 or later — a global.json pinning a 4xx
# SDK found none. The newest 10.0 SDK named in Microsoft's release list, checked against the sha512 that
# list gives (dotnet-install.sh checks only the size). Kept when ~/.dotnet already has a 4xx or later.
# Nothing in ~/.dotnet is run here: the user can write it (an AUR build of this module too), and the
# installer's TTY holds the sudo ticket (4.15) — what is there is read from its folders (audit 8 R2#H1).
DOTNET_RELEASES="${DOTNET_RELEASES:-https://builds.dotnet.microsoft.com/dotnet/release-metadata/10.0/releases.json}"
# (left while unpacking: an SDK cut off then is unpacked again, not taken as there — audit 8 R1#M2)
DOTNET_UNPACKING=.hoangducdt-dot-unpacking
# an SDK 10.0.400 or later, whole, in the folder $1
dotnet_has_4xx() {
    local d
    [ -e "$1/$DOTNET_UNPACKING" ] && return 1
    for d in "$1"/sdk/10.0.*; do
        [[ "${d##*/}" =~ ^10\.0\.([4-9]|[1-9][0-9])[0-9]{2}$ && -f "$d/dotnet.dll" ]] && return 0
    done
    return 1
}
# the system's SDKs (Arch's dotnet-sdk) — one 10.0.400 or later (a newer major too) is all C# Dev Kit needs
DOTNET_SYSTEM="${DOTNET_SYSTEM:-/usr/share/dotnet}"
dotnet_sys_ok() {
    local d v
    for d in "$DOTNET_SYSTEM"/sdk/*; do
        v="${d##*/}"
        [ -f "$d/dotnet.dll" ] && [[ "$v" =~ ^([0-9]+)\.[0-9]+\.([0-9]+)$ ]] || continue
        if [ "${BASH_REMATCH[1]}" -gt 10 ] || { [ "${BASH_REMATCH[1]}" -eq 10 ] && [ "${BASH_REMATCH[2]}" -ge 400 ]; }; then return 0; fi
    done
    return 1
}
# the env files this module wrote, taken away: Microsoft's SDK first in PATH with DOTNET_ROOT hid the
# system's newer one (audit 10 R3#3). ~/.dotnet itself is the user's: left.
dotnet_env_off() {
    local f
    for f in "$HOME/.config/fish/conf.d/dotnet.fish" "$HOME/.config/environment.d/60-dotnet.conf"; do
        grep -qs 'hoangducdt-dot (module 60-dev)' "$f" || continue
        if dry; then echo "[dry-run] rm $f"; else rm -f -- "$f"; fi
    done
    as_root rm -f -- /etc/profile.d/hoangducdt-dotnet.sh || true
}
dotnet_ms_sdk() {
    local dir="$HOME/.dotnet" rid tmp cache="${XDG_CACHE_HOME:-$HOME/.cache}/hoangducdt-dot"
    if dotnet_sys_ok; then
        info ".NET SDK của hệ thống đã đủ (10.0.400 trở lên) — không tải SDK của Microsoft"
        dotnet_env_off; return 0
    fi
    case "$(uname -m)" in x86_64) rid=linux-x64 ;; aarch64) rid=linux-arm64 ;; *) return 0 ;; esac
    if dotnet_has_4xx "$dir"; then
        info ".NET SDK của Microsoft đã có trong %1" "$dir"
    elif dry; then
        echo "[dry-run] .NET SDK 10.0 ($rid, sha512 from $DOTNET_RELEASES) -> $dir"
    else
        # (~230 MB: in the cache, not /tmp — a tmpfs holds it in RAM)
        # (one left by a run cut off while downloading goes first — audit 8 R1-L5)
        mkdir -p "$cache" && rm -rf "$cache"/dotnet.?????? && tmp="$(mktemp -d "$cache/dotnet.XXXXXX")" || return 0
        dotnet_ms_fetch "$tmp" "$rid" "$dir"; rm -rf "$tmp"
    fi
    dotnet_env
}
# curl for the release list and the SDK: a stalled link fails, not hangs the install (audit 8 R5#F5)
dotnet_curl() { untrusted curl -fsSL --proto =https --tlsv1.2 --connect-timeout 20 --retry 2 --speed-time 60 --speed-limit 1024 "$@"; }
# download + check + unpack into $3, in the folder $1 (removed by the caller)
dotnet_ms_fetch() {
    local tmp="$1" rid="$2" dir="$3" v url hash
    dotnet_curl -o "$tmp/releases.json" "$DOTNET_RELEASES" \
        || { soft_fail "Không cài được .NET SDK của Microsoft (cần mạng) — C# Dev Kit cần SDK 10.0.400 trở lên"; return 0; }
    v="$(jq -r '."latest-sdk" // empty' "$tmp/releases.json" 2>/dev/null)"
    # (an older band would not count as there: downloaded again on every run — audit 8 R1-L5)
    if [[ "$v" =~ ^10\.0\.[0-9]+$ ]] && ! [[ "$v" =~ ^10\.0\.([4-9]|[1-9][0-9])[0-9]{2}$ ]]; then
        info "Microsoft chưa có .NET SDK 10.0.400 trở lên (bản mới nhất: %1) — không tải" "$v"; return 0
    fi
    url="$(jq -r --arg v "$v" --arg rid "$rid" '[.releases[] | ((.sdks // []) + [.sdk])[] | select(. != null and .version == $v)][0].files[]
        | select(.rid == $rid and (.name | endswith(".tar.gz"))) | .url + " " + .hash' "$tmp/releases.json" 2>/dev/null | head -n1)"
    hash="${url#* }"; url="${url%% *}"
    if ! [[ "$v" =~ ^10\.0\.[0-9]+$ && "$url" == https://builds.dotnet.microsoft.com/* && "$hash" =~ ^[0-9a-f]{128}$ ]]; then
        soft_fail "Danh sách bản .NET của Microsoft không đọc được — không cài SDK %1" "10.0"; return 0
    fi
    dotnet_curl -o "$tmp/sdk.tar.gz" "$url" \
        || { soft_fail "Không cài được .NET SDK của Microsoft (cần mạng) — C# Dev Kit cần SDK 10.0.400 trở lên"; return 0; }
    (cd "$tmp" && printf '%s  sdk.tar.gz\n' "$hash" | sha512sum -c --quiet >/dev/null 2>&1) \
        || { soft_fail "Tệp .NET SDK %1 tải về sai mã sha512 — không cài" "$v"; return 0; }
    # unpacked beside it first and checked; then copied in, marked while copying
    mkdir -p "$tmp/x" && tar -xzf "$tmp/sdk.tar.gz" -C "$tmp/x" && [ -f "$tmp/x/sdk/$v/dotnet.dll" ] \
        && mkdir -p "$dir" && : > "$dir/$DOTNET_UNPACKING" && cp -a "$tmp/x/." "$dir/" && rm -f "$dir/$DOTNET_UNPACKING" \
        || { soft_fail "Không giải nén được .NET SDK %1 vào %2" "$v" "$dir"; return 0; }
    info ".NET SDK %1 của Microsoft đã cài vào %2" "$v" "$dir"
}
# the environment: fish (the login shell, terminals), and the session (systemd --user reads
# environment.d at login: niri, what it starts, apps opened from a file manager or a link — R3#M3)
dotnet_env() {
    # (no whole 4xx SDK in ~/.dotnet — none could be put in, one cut off: nothing points there — audit 9 R5-L4)
    dry || dotnet_has_4xx "$HOME/.dotnet" || return 0
    home_gen "$HOME/.config/fish/conf.d/dotnet.fish" <<'FISH'
# hoangducdt-dot (module 60-dev): the .NET SDK from Microsoft in ~/.dotnet comes first —
# Arch's dotnet-sdk has only the 10.0.1xx SDKs, C# Dev Kit needs 10.0.400 or later
if test -x $HOME/.dotnet/dotnet
    set -gx DOTNET_ROOT $HOME/.dotnet
    set -gx DOTNET_CLI_TELEMETRY_OPTOUT 1
    fish_add_path -g $HOME/.dotnet
    fish_add_path -g -a $HOME/.dotnet/tools
end
FISH
    home_gen "$HOME/.config/environment.d/60-dotnet.conf" <<'ENVD'
# hoangducdt-dot (module 60-dev): the .NET SDK from Microsoft in ~/.dotnet, for the whole session
DOTNET_ROOT=${HOME}/.dotnet
DOTNET_CLI_TELEMETRY_OPTOUT=1
PATH=${HOME}/.dotnet:${PATH}:${HOME}/.dotnet/tools
ENVD
    # a login shell other than fish: niri-session puts its PATH in the session, over environment.d's —
    # /etc/profile.d is read by every POSIX login shell; each user's own ~/.dotnet, when there
    # (audit 9 R3-E1)
    dotnet_profile | root_write /etc/profile.d/hoangducdt-dotnet.sh || soft_fail "Không ghi được %1" /etc/profile.d/hoangducdt-dotnet.sh
    info "PATH mới cho .NET có hiệu lực sau khi đăng xuất rồi đăng nhập lại"
}
# (the SDK first; the tools a user installs into ~/.dotnet/tools after the system's — never ahead of
# /usr/bin, audit 9 R2-M3)
dotnet_profile() {
    cat <<'PROFILE'
# hoangducdt-dot (module 60-dev): Microsoft's .NET SDK in the user's own ~/.dotnet, for POSIX login shells
if [ -n "${HOME:-}" ] && [ -x "$HOME/.dotnet/dotnet" ]; then
    export DOTNET_ROOT="$HOME/.dotnet" DOTNET_CLI_TELEMETRY_OPTOUT=1
    case ":$PATH:" in *":$HOME/.dotnet:"*) ;; *) PATH="$HOME/.dotnet:$PATH:$HOME/.dotnet/tools"; export PATH ;; esac
fi
PROFILE
}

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
    if printf '%s\n' "${list[@]}" | grep -qx dotnet-sdk; then dotnet_ms_sdk; fi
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
    if has playwright-cli && ! compgen -G "$HOME/.cache/ms-playwright/chromium*" >/dev/null; then
        info "playwright-cli: tải trình duyệt một lần bằng playwright-cli install-browser"; next_step playwright-browser
    fi
    return 0
}
