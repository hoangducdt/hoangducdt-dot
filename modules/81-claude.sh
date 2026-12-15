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
    # (~/.local/bin/claude: the user's, run detached from the TTY holding the sudo ticket — audit 8 R2#H1)
    if [ -x "$HOME/.local/bin/claude" ] && untrusted "$HOME/.local/bin/claude" --version >/dev/null 2>&1; then
        info "Claude Code đã có: %1" "$(untrusted "$HOME/.local/bin/claude" --version)"
        claude_login_step
        return 0
    fi
    if dry; then echo "[dry-run] curl -fsSL https://claude.ai/install.sh | bash"; return 0; fi
    # the official installer, run detached from the TTY (it needs no sudo, and gets none). No hash
    # pinned (unlike fisher): it changes with every release; it checks the binary it downloads
    # against its manifest's checksum itself (5.6 B10)
    # (with the login shell set now: $SHELL is still the first session's — zsh the base module took out —
    # and the installer's notes then said to edit ~/.zshrc, audit 6 R3#BK5-L2)
    local login; login="$(getent passwd "${USER:-$(id -un)}" | cut -d: -f7)"
    # (pipefail: curl failing — no network, 403 — handed bash an empty script and the pipe still said 0;
    # then claude itself must answer: the module said "✓" once with nothing installed — audit 7 R3#H1)
    SHELL="${login:-$SHELL}" untrusted bash -c 'set -o pipefail; curl -fsSL https://claude.ai/install.sh | bash' || { warn "Không cài được Claude Code (cần mạng)"; return 1; }
    untrusted "$HOME/.local/bin/claude" --version >/dev/null 2>&1 || { warn "Cài Claude Code xong mà không chạy được ~/.local/bin/claude"; return 1; }
    # an old npm install would shadow the native one in PATH
    if command -v npm >/dev/null && npm ls -g @anthropic-ai/claude-code >/dev/null 2>&1; then npm uninstall -g @anthropic-ai/claude-code >/dev/null 2>&1 || true; fi
    claude_login_step
    return 0
}
# not signed in yet (its sign-in is kept in ~/.claude/.credentials.json): a step the shell shows,
# Settings → About (audit 7 R4#F9 — it was nowhere)
claude_login_step() {
    [ -s "$HOME/.claude/.credentials.json" ] && return 0
    info "Đăng nhập Claude Code: chạy claude trong terminal rồi làm theo hướng dẫn"
    next_step claude-login
}
