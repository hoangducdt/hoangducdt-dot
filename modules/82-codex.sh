# shellcheck shell=bash
# title: Codex
# desc: Trợ lý lập trình Codex của OpenAI trong terminal; trang Trợ lý AI của shell dùng được nó.
# desc[en]: OpenAI's Codex coding assistant in the terminal; the shell's AI assistant can use it.
# desc[zh]: 终端中的 OpenAI Codex 编程助手；外壳的 AI 助手可以使用它。
# detail: CLI Codex (gói openai-codex) — tab AI của shell dùng làm nhà cung cấp; đăng nhập bằng `codex login` (tài khoản ChatGPT hoặc API key)
# title[en]: Codex
# detail[en]: The Codex CLI (openai-codex package) — the shell's AI tab uses it as a provider; sign in with `codex login` (a ChatGPT account or an API key)
# title[zh]: Codex
# detail[zh]: Codex 命令行（openai-codex 软件包）——外壳的 AI 标签页将其用作提供方；用 `codex login` 登录（ChatGPT 账户或 API key）
# default: off
# group: AI
main() {
    # one already there (e.g. the ChatGPT desktop app's own, linked in ~/.local/bin): kept as is
    local have; have="$(PATH="$HOME/.local/bin:$PATH" command -v codex 2>/dev/null)"
    if [ -n "$have" ] && ! pacman -Qq openai-codex >/dev/null 2>&1 && "$have" --version >/dev/null 2>&1; then
        info "Codex đã có: %1" "$("$have" --version)"
        return 0
    fi
    pkg_install openai-codex || return 1
    info "Đăng nhập Codex: chạy codex login trong terminal (tài khoản ChatGPT hoặc API key)"
    # (a step the shell shows until codex is signed in — audit 7 R4#F9)
    next_step codex-login
    return 0
}
