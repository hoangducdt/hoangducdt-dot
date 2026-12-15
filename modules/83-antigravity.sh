# shellcheck shell=bash
# title: Antigravity
# desc: Google Antigravity — trình soạn mã có nhiều agent AI cùng làm việc, kèm CLI trong terminal.
# desc[en]: Google Antigravity — a code editor where several AI agents work together, with its terminal CLI.
# desc[zh]: Google Antigravity——多个 AI 智能体协同工作的代码编辑器，附带终端命令行。
# detail: Ứng dụng Google Antigravity (gói antigravity, ~550 MB) và CLI đi kèm (gói antigravity-cli, lệnh agy, ~330 MB); lấy từ AUR (dựng qua paru) — đăng nhập bằng tài khoản Google khi mở lần đầu
# title[en]: Antigravity
# detail[en]: The Google Antigravity app (antigravity package, ~550 MB) and its companion CLI (antigravity-cli package, the agy command, ~330 MB); from the AUR (built with paru) — sign in with a Google account on first launch
# title[zh]: Antigravity
# detail[zh]: Google Antigravity 应用（antigravity 软件包，约 550 MB）及配套命令行（antigravity-cli 软件包，命令 agy，约 330 MB）；来自 AUR（用 paru 构建）——首次打开时用 Google 账户登录
# default: off
# group: AI
main() {
    local rc=0
    # each on its own, so one failing leaves the other in place
    pkg_install antigravity || rc=1
    if pkg_install antigravity-cli; then
        info "Đăng nhập Antigravity CLI: chạy agy trong terminal (tài khoản Google)"
        # (a step the shell shows until agy is signed in — audit 8 R4#M2: it was nowhere)
        next_step antigravity-login
    else rc=1; fi
    return $rc
}
