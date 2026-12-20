# shellcheck shell=bash
# title: Lập trình
# desc: Công cụ lập trình: trình soạn code, .NET, Node, Docker.
# desc[en]: Programming tools: code editors, .NET, Node, Docker.
# desc[zh]: 编程工具：代码编辑器、.NET、Node、Docker。
# detail: VSCode, Rider, .NET 11 và 10 (gói Arch), 9 (AUR, bản Microsoft), thêm SDK 10.0.4xx của Microsoft cạnh SDK của Arch (project ghim SDK 10.0.4xx, C# Dev Kit), Node, Docker, Rust, Go, Java, CMake / Ninja / Meson, LLDB, Git LFS, uv… (packages/dev.txt); bật Docker, thêm bạn vào nhóm docker; Rust: toolchain stable + target wasm32
# title[en]: Development
# detail[en]: VSCode, Rider, .NET 11 and 10 (Arch's packages), 9 (AUR, Microsoft's build), plus Microsoft's SDK 10.0.4xx next to Arch's (projects pinning SDK 10.0.4xx, C# Dev Kit), Node, Docker, Rust, Go, Java, CMake / Ninja / Meson, LLDB, Git LFS, uv… (packages/dev.txt); turns Docker on and adds you to the docker group; Rust: stable toolchain + wasm32 target
# title[zh]: 编程开发
# detail[zh]: VSCode、Rider、.NET 11 和 10（Arch 软件包）、9（AUR，微软构建），另加与 Arch SDK 并存的微软 SDK 10.0.4xx（固定 SDK 10.0.4xx 的项目、C# Dev Kit）、Node、Docker、Rust、Go、Java、CMake / Ninja / Meson、LLDB、Git LFS、uv…（packages/dev.txt）；启用 Docker 并将你加入 docker 组；Rust：stable 工具链 + wasm32 目标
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
# .NET: each major's SDK and runtimes come from pacman (packages/dev.txt) — 11: dotnet-sdk (Arch's);
# 10: dotnet-sdk-10.0 + aspnet-runtime-10.0; 9: dotnet-sdk-9.0-bin + aspnet-runtime-9.0-bin (AUR: Microsoft's
# own build; Arch no longer has 9) — files pacman owns, never one another's.
# Arch builds its SDKs from source: the 1xx band only. A global.json pinning 10.0.4xx (C# Dev Kit asks for
# 10.0.400 or later too) needs Microsoft's SDK 10 of a later band: only its sdk/<v> and sdk-manifests/<band>
# go into the system's folder (/usr/share/dotnet); the runtimes, packs and templates it runs on are Arch's
# (audit 11 R3#1: copying Microsoft's made pacman refuse dotnet-runtime-10.0 — "exists in filesystem").
# The SDK picked is the newest whose runtime is not newer than Arch's dotnet-runtime-10.0 installed.
# Root does it all (audit 11 R2#2): Microsoft's release list and the archive downloaded into root's own
# scratch folder from a fixed URL, the archive checked against the sha512 of that list — nothing a process
# of the user wrote reaches root. A copy cut off is done again whole (R1#2). What went in is listed in
# .hoangducdt-dot-sdk10 (root's), a newer patch takes the listed one's place; a folder a package owns is
# never taken away. --plan lists it, --restore / --uninstall take it away (R3#2, "dotnetdir" lines).
# The folders and the list's URL change only under the test runner (audit 11 R2#2).
DOTNET_SYSTEM_DEF=/usr/share/dotnet
DOTNET_RELEASES_DEF=https://builds.dotnet.microsoft.com/dotnet/release-metadata/10.0/releases.json
if [ -n "${NODE_TEST_CONTEXT:-}" ]; then
    DOTNET_SYSTEM="${DOTNET_SYSTEM:-$DOTNET_SYSTEM_DEF}" DOTNET_STAGE="${DOTNET_STAGE:-/var/tmp}"
    DOTNET_RELEASES="${DOTNET_RELEASES:-$DOTNET_RELEASES_DEF}"
else
    DOTNET_SYSTEM=$DOTNET_SYSTEM_DEF DOTNET_STAGE=/var/tmp DOTNET_RELEASES=$DOTNET_RELEASES_DEF
fi
DOTNET_MARK=.hoangducdt-dot-sdk10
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
# before pacman: what an older version copied from Microsoft's archive beside the SDK (shared/, packs/,
# templates/…) is taken away, so Arch's runtime packages can go in (audit 11 R3#1)
dotnet_legacy_off() {
    grep -qsvE '^(sdk|sdk-manifests)/' "$DOTNET_SYSTEM/$DOTNET_MARK" || return 0
    if dry; then echo "[dry-run] .NET: bỏ runtime / pack đã chép từ bản Microsoft ($DOTNET_SYSTEM)"; return 0; fi
    as_root bash -c "$DOTNET_ROOTSH" dotnet-sdk clean "$DOTNET_SYSTEM" "$DOTNET_STAGE" "$DOTNET_RELEASES" - "$DOTNET_MARK" - \
        || soft_fail "Không gỡ được runtime .NET cũ trong %1" "$DOTNET_SYSTEM"
}
# Microsoft's SDK 10.0.4xx or later beside Arch's dotnet-sdk-10.0 (installed: its runtime gives the version)
dotnet_sdk10() {
    local rid rt out
    rt="$(pacman -Q dotnet-runtime-10.0 2>/dev/null | awk '{print $2}')"; rt="${rt%%.sdk*}"; rt="${rt%%-*}"
    if dry; then
        echo "[dry-run] .NET SDK 10.0.4xx của Microsoft (sha512 from $DOTNET_RELEASES) -> $DOTNET_SYSTEM/sdk"
        plan file "$DOTNET_SYSTEM/sdk/10.0.4xx"; plan file "$DOTNET_SYSTEM/sdk-manifests/10.0.400"; return 0
    fi
    [[ "$rt" =~ ^10\.0\.[0-9]+$ ]] && [ -x "$DOTNET_SYSTEM/dotnet" ] || return 0
    case "$(uname -m)" in x86_64) rid=linux-x64 ;; aarch64) rid=linux-arm64 ;; *) return 0 ;; esac
    if ! out="$(as_root bash -c "$DOTNET_ROOTSH" dotnet-sdk install "$DOTNET_SYSTEM" "$DOTNET_STAGE" "$DOTNET_RELEASES" "$rid" "$DOTNET_MARK" "$rt")"; then
        soft_fail "Không cài được .NET SDK %1 của Microsoft (cần mạng)" "10.0.4xx"; return 0
    fi
    case "$out" in
        have\ *) info ".NET SDK %1 đã có trong %2" "${out#have }" "$DOTNET_SYSTEM" ;;
        new\ *)  info ".NET SDK %1 của Microsoft đã cài vào %2" "${out#new }" "$DOTNET_SYSTEM"
                 manifest dotnetdir "$DOTNET_SYSTEM/sdk/${out#new }" ;;
        none\ *) info "Microsoft chưa có .NET SDK %1 trở lên (bản mới nhất: %2) — không tải" "10.0.400" "${out#none }" ;;
    esac
    return 0
}
# (as root) $1 clean | install, $2 the system's folder, $3 where root's scratch folder goes, $4 the release
# list's URL, $5 rid, $6 the list of what went in (in $2), $7 the runtime 10 installed. Prints one line:
# "have <v>" | "new <v>" | "none <newest>". Downloads with curl itself (https only, a stall fails).
# shellcheck disable=SC2016  # run by bash -c: expanded there
DOTNET_ROOTSH='set -eu
mode="$1" sys="$2" stage="$3" url="$4" rid="$5" mark="$2/$6" rt="$7"
ok_rel() { [[ "$1" =~ ^(sdk|sdk-manifests|templates|metadata/workloads|shared/[A-Za-z.]+|packs/[A-Za-z.]+)/[0-9][0-9A-Za-z.-]*$ ]]; }
owned() { pacman -Qqo -- "$sys/$1" >/dev/null 2>&1; }
# take away what the list has and $keep has not: never a path of another shape, a link, nor a package'"'"'s
drop_old() {
    local rel
    [ -f "$mark" ] || return 0
    while IFS= read -r rel; do
        [ -n "$rel" ] && ok_rel "$rel" || continue
        printf "%s\n" "$keep" | grep -qxF -- "$rel" && continue
        [ -L "$sys/$rel" ] || owned "$rel" || rm -rf -- "${sys:?}/$rel"
    done < "$mark"
}
# a copy cut off before its rename (*.hd-new) is never left to be copied into
rm -rf -- "$sys"/sdk/*.hd-new "$sys"/sdk-manifests/*.hd-new
if [ "$mode" = clean ]; then
    keep="$(grep -sE "^(sdk|sdk-manifests)/" "$mark" || true)"
    drop_old
    printf "%s" "${keep:+$keep
}" > "$mark.new"; mv -T -- "$mark.new" "$mark"; exit 0
fi
st="$(mktemp -d "$stage/hoangducdt-dotnet.XXXXXX")"; trap '"'"'rm -rf -- "$st"'"'"' EXIT
get() { curl -fsSL --proto =https --tlsv1.2 --connect-timeout 20 --retry 2 --speed-time 60 --speed-limit 1024 -o "$1" "$2"; }
get "$st/releases.json" "$url"
pick="$(jq -r --arg rt "$rt" --arg rid "$rid" '"'"'
    def ver: split(".") | map(tonumber? // 0);
    [ .releases[] | select((.runtime.version // "") | test("^10\\.0\\.[0-9]+$"))
      | select((.runtime.version | ver) <= ($rt | ver))
      | ((.sdks // []) + [.sdk])[] | select(. != null and (.version | test("^10\\.0\\.[0-9]+$")) and (.version | ver)[2] >= 400) ]
    | sort_by(.version | ver) | last // empty
    | .version + " " + ([.files[] | select(.rid == $rid and (.name | endswith(".tar.gz")))][0] | .url + " " + .hash)'"'"' "$st/releases.json")"
v="${pick%% *}"; rest="${pick#* }"; aurl="${rest%% *}"; hash="${rest#* }"
if [ -z "$pick" ]; then echo "none $(jq -r '"'"'."latest-sdk" // "?"'"'"' "$st/releases.json")"; exit 0; fi
[[ "$v" =~ ^10\.0\.[0-9]+$ && "$aurl" == https://builds.dotnet.microsoft.com/* && "$hash" =~ ^[0-9a-f]{128}$ ]] || exit 1
listed() { grep -sqxF -- "$1" "$mark"; }
# whole already (its dotnet.dll): nothing downloaded; one listed but not whole is put in again
if [ -f "$sys/sdk/$v/dotnet.dll" ] && ! [ -L "$sys/sdk/$v" ]; then echo "have $v"; exit 0; fi
get "$st/sdk.tar.gz" "$aurl"
(cd "$st" && printf "%s  sdk.tar.gz\n" "$hash" | sha512sum -c --quiet >/dev/null 2>&1) || { echo "sha512 sai" >&2; exit 1; }
mkdir "$st/x"; tar -xzf "$st/sdk.tar.gz" -C "$st/x" --no-same-owner --no-same-permissions
[ -f "$st/x/sdk/$v/dotnet.dll" ] || exit 1
keep=""
for leaf in "$st/x/sdk/$v" "$st"/x/sdk-manifests/*; do
    [ -d "$leaf" ] && ! [ -L "$leaf" ] || continue
    rel="${leaf#"$st"/x/}"
    if [ -e "$sys/$rel" ] || [ -L "$sys/$rel" ]; then
        listed "$rel" || continue                      # Arch'"'"'s (its 1xx band) or the user'"'"'s: left
        if [ "$rel" != "sdk/$v" ] || owned "$rel"; then keep="$keep$rel
"; continue; fi
        rm -rf -- "${sys:?}/$rel"                      # ours, not whole: put in again
    fi
    mkdir -p "$sys/$(dirname "$rel")"
    rm -rf -- "$sys/$rel.hd-new"
    cp -RT -- "$leaf" "$sys/$rel.hd-new"
    chmod -R u+rwX,go+rX,go-w -- "$sys/$rel.hd-new"
    mv -T -- "$sys/$rel.hd-new" "$sys/$rel"
    keep="$keep$rel
"
done
drop_old
printf "%s" "$keep" > "$mark.new"; mv -T -- "$mark.new" "$mark"
echo "new $v"'

main() {
    local list
    mapfile -t list < <(picked dev "${PKGS_DEV-all}")
    dotnet_legacy_off
    pkg_install "${list[@]}" || return 1
    # rustup chỉ là trình quản lý: chưa có toolchain mặc định thì cargo/rustc không chạy được.
    # Cài stable + target wasm32 (Rust → WebAssembly, build bằng trunk); toolchain đã đặt thì giữ nguyên.
    if printf '%s\n' "${list[@]}" | grep -qx rustup && command -v rustup >/dev/null; then
        rustup default >/dev/null 2>&1 || run untrusted rustup default stable \
            || soft_fail "Không cài được Rust stable (cần mạng) — chạy: rustup default stable"
        run untrusted rustup target add wasm32-unknown-unknown \
            || soft_fail "Không thêm được target wasm32 — chạy: rustup target add wasm32-unknown-unknown"
    fi
    dotnet_env_off
    if printf '%s\n' "${list[@]}" | grep -qx dotnet-sdk-10.0; then dotnet_sdk10; fi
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
