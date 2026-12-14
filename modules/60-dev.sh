# shellcheck shell=bash
# title: Lập trình
# desc: Công cụ lập trình: trình soạn code, .NET, Node, Docker.
# desc[en]: Programming tools: code editors, .NET, Node, Docker.
# desc[zh]: 编程工具：代码编辑器、.NET、Node、Docker。
# detail: VSCode, Rider, .NET, Node, Docker, Rust… (packages/dev.txt); bật Docker, thêm bạn vào nhóm docker; Rust: toolchain stable + target wasm32
# title[en]: Development
# detail[en]: VSCode, Rider, .NET, Node, Docker, Rust… (packages/dev.txt); turns Docker on and adds you to the docker group; Rust: stable toolchain + wasm32 target
# title[zh]: 编程开发
# detail[zh]: VSCode、Rider、.NET、Node、Docker、Rust…（packages/dev.txt）；启用 Docker 并将你加入 docker 组；Rust：stable 工具链 + wasm32 目标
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
