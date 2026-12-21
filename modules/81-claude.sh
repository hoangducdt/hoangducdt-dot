# shellcheck shell=bash
# title: Claude Code
# desc: Trợ lý lập trình Claude Code trong terminal; trang Trợ lý AI của shell dùng được nó.
# desc[en]: The Claude Code coding assistant in the terminal; the shell's AI assistant can use it.
# desc[zh]: 终端中的 Claude Code 编程助手；外壳的 AI 助手可以使用它。
# detail: CLI Claude Code bản native (tự cập nhật, ~/.local/bin/claude) — tab AI của shell dùng làm nhà cung cấp
# title[en]: Claude Code
# detail[en]: Native Claude Code CLI (self-updating, ~/.local/bin/claude) — the shell's AI tab uses it as a provider
# title[zh]: Claude Code
# detail[zh]: 原生 Claude Code 命令行（自动更新，~/.local/bin/claude）——外壳的 AI 标签页将其用作提供方
# default: off
# group: AI
main() {
    if [ -x "$HOME/.local/bin/claude" ] && untrusted "$HOME/.local/bin/claude" --version >/dev/null 2>&1; then
        info "Claude Code đã có: %1" "$(untrusted "$HOME/.local/bin/claude" --version)"
        claude_login_step
        return 0
    fi
    if dry; then echo "[dry-run] curl -fsSL https://claude.ai/install.sh | bash"; return 0; fi
    local login; login="$(getent passwd "${USER:-$(id -un)}" | cut -d: -f7)"
    SHELL="${login:-$SHELL}" untrusted bash -c 'set -o pipefail; curl -fsSL https://claude.ai/install.sh | bash' || { warn "Không cài được Claude Code (cần mạng)"; return 1; }
    untrusted "$HOME/.local/bin/claude" --version >/dev/null 2>&1 || { warn "Cài Claude Code xong mà không chạy được ~/.local/bin/claude"; return 1; }
    if command -v npm >/dev/null && npm ls -g @anthropic-ai/claude-code >/dev/null 2>&1; then npm uninstall -g @anthropic-ai/claude-code >/dev/null 2>&1 || true; fi
    claude_login_step
    return 0
}
claude_login_step() {
    [ -s "$HOME/.claude/.credentials.json" ] && return 0
    info "Đăng nhập Claude Code: chạy claude trong terminal rồi làm theo hướng dẫn"
    next_step claude-login
}
