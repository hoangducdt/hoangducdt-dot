# shellcheck shell=bash
# title: Lập trình
# desc: Công cụ lập trình: trình soạn code, .NET, Node, Docker.
# desc[en]: Programming tools: code editors, .NET, Node, Docker.
# desc[zh]: 编程工具：代码编辑器、.NET、Node、Docker。
# detail: VSCode, Rider, .NET (gói Arch + SDK 10.0 mới nhất của Microsoft trong ~/.dotnet, cho C# Dev Kit), Node, Docker, Rust… (packages/dev.txt); bật Docker, thêm bạn vào nhóm docker; Rust: toolchain stable + target wasm32
# title[en]: Development
# detail[en]: VSCode, Rider, .NET (Arch's package + Microsoft's newest 10.0 SDK in ~/.dotnet, for C# Dev Kit), Node, Docker, Rust… (packages/dev.txt); turns Docker on and adds you to the docker group; Rust: stable toolchain + wasm32 target
# title[zh]: 编程开发
# detail[zh]: VSCode、Rider、.NET（Arch 软件包 + 微软最新的 10.0 SDK，位于 ~/.dotnet，供 C# Dev Kit 使用）、Node、Docker、Rust…（packages/dev.txt）；启用 Docker 并将你加入 docker 组；Rust：stable 工具链 + wasm32 目标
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
DOTNET_RELEASES="${DOTNET_RELEASES:-https://builds.dotnet.microsoft.com/dotnet/release-metadata/10.0/releases.json}"
dotnet_ms_sdk() {
    local dir="$HOME/.dotnet" rid tmp
    case "$(uname -m)" in x86_64) rid=linux-x64 ;; aarch64) rid=linux-arm64 ;; *) return 0 ;; esac
    if [ -x "$dir/dotnet" ] && "$dir/dotnet" --list-sdks 2>/dev/null | grep -qE '^10\.0\.([4-9]|[1-9][0-9])[0-9]{2} '; then
        info ".NET SDK của Microsoft đã có trong %1" "$dir"
    elif dry; then
        echo "[dry-run] .NET SDK 10.0 ($rid, sha512 from $DOTNET_RELEASES) -> $dir"
    else
        tmp="$(mktemp -d)" || return 0
        dotnet_ms_fetch "$tmp" "$rid" "$dir"; rm -rf "$tmp"
    fi
    dotnet_fish_env
}
# download + check + unpack into $3, in the folder $1 (removed by the caller)
dotnet_ms_fetch() {
    local tmp="$1" rid="$2" dir="$3" v url hash
    untrusted curl -fsSL --proto =https --tlsv1.2 -o "$tmp/releases.json" "$DOTNET_RELEASES" \
        || { soft_fail "Không cài được .NET SDK của Microsoft (cần mạng) — C# Dev Kit cần SDK 10.0.400 trở lên"; return 0; }
    v="$(jq -r '."latest-sdk" // empty' "$tmp/releases.json" 2>/dev/null)"
    url="$(jq -r --arg v "$v" --arg rid "$rid" '[.releases[] | ((.sdks // []) + [.sdk])[] | select(. != null and .version == $v)][0].files[]
        | select(.rid == $rid and (.name | endswith(".tar.gz"))) | .url + " " + .hash' "$tmp/releases.json" 2>/dev/null | head -n1)"
    hash="${url#* }"; url="${url%% *}"
    if ! [[ "$v" =~ ^10\.0\.[0-9]+$ && "$url" == https://builds.dotnet.microsoft.com/* && "$hash" =~ ^[0-9a-f]{128}$ ]]; then
        soft_fail "Danh sách bản .NET của Microsoft không đọc được — không cài SDK %1" "10.0"; return 0
    fi
    untrusted curl -fsSL --proto =https --tlsv1.2 -o "$tmp/sdk.tar.gz" "$url" \
        || { soft_fail "Không cài được .NET SDK của Microsoft (cần mạng) — C# Dev Kit cần SDK 10.0.400 trở lên"; return 0; }
    (cd "$tmp" && printf '%s  sdk.tar.gz\n' "$hash" | sha512sum -c --quiet >/dev/null 2>&1) \
        || { soft_fail "Tệp .NET SDK %1 tải về sai mã sha512 — không cài" "$v"; return 0; }
    mkdir -p "$dir" && tar -xzf "$tmp/sdk.tar.gz" -C "$dir" \
        || { soft_fail "Không giải nén được .NET SDK %1 vào %2" "$v" "$dir"; return 0; }
    info ".NET SDK %1 của Microsoft đã cài vào %2" "$v" "$dir"
}
# the environment: fish (the login shell); apps opened from the shell get it from there
dotnet_fish_env() {
    local conf="$HOME/.config/fish/conf.d/dotnet.fish"
    if [ -e "$conf" ] && ! grep -q 'hoangducdt-dot' "$conf"; then
        info "Giữ %1 (không phải tệp của bộ cài)" "$conf"; return 0
    fi
    if dry; then echo "[dry-run] write $conf"; return 0; fi
    mkdir -p "${conf%/*}" && cat > "$conf" <<'FISH'
# hoangducdt-dot (module 60-dev): the .NET SDK from Microsoft in ~/.dotnet comes first —
# Arch's dotnet-sdk has only the 10.0.1xx SDKs, C# Dev Kit needs 10.0.400 or later
if test -x $HOME/.dotnet/dotnet
    set -gx DOTNET_ROOT $HOME/.dotnet
    fish_add_path -g $HOME/.dotnet $HOME/.dotnet/tools
end
FISH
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
