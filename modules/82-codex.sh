# shellcheck shell=bash
# title: Codex
# desc: Trợ lý lập trình Codex của OpenAI trong terminal; trang Trợ lý AI của shell dùng được nó. Kèm ứng dụng ChatGPT desktop.
# desc[en]: OpenAI's Codex coding assistant in the terminal; the shell's AI assistant can use it. Comes with the ChatGPT desktop app.
# desc[zh]: 终端中的 OpenAI Codex 编程助手；外壳的 AI 助手可以使用它。附带 ChatGPT 桌面应用。
# detail: Ứng dụng ChatGPT desktop (gói chatgpt-desktop, ~1,5 GB) và CLI Codex (gói openai-codex) — tab AI của shell dùng làm nhà cung cấp; đăng nhập bằng `codex login` (tài khoản ChatGPT hoặc API key)
# title[en]: Codex
# detail[en]: The ChatGPT desktop app (chatgpt-desktop package, ~1.5 GB) and the Codex CLI (openai-codex package) — the shell's AI tab uses it as a provider; sign in with `codex login` (a ChatGPT account or an API key)
# title[zh]: Codex
# detail[zh]: ChatGPT 桌面应用（chatgpt-desktop 软件包，约 1.5 GB）和 Codex 命令行（openai-codex 软件包）——外壳的 AI 标签页将其用作提供方；用 `codex login` 登录（ChatGPT 账户或 API key）
# default: off
# group: AI
main() {
    # a codex already there that pacman doesn't own (e.g. linked in ~/.local/bin): kept as is
    local have rc=0; have="$(PATH="$HOME/.local/bin:$PATH" command -v codex 2>/dev/null)"
    # (run detached from the TTY holding the sudo ticket: the user can write it — audit 8 R2#H1)
    if [ -n "$have" ] && ! pacman -Qq openai-codex >/dev/null 2>&1 && untrusted "$have" --version >/dev/null 2>&1; then
        info "Codex đã có: %1" "$(untrusted "$have" --version)"
    else
        pkg_install openai-codex || return 1
        info "Đăng nhập Codex: chạy codex login trong terminal (tài khoản ChatGPT hoặc API key)"
        # (a step the shell shows until codex is signed in — audit 7 R4#F9)
        next_step codex-login
    fi
    # the desktop app (AUR: CachyOS's own repo names it chatgpt-desktop-bin, not used here) — on its own, so its failing leaves the CLI in place
    # (it needs a vulkan-driver: the card's, named first — pacman's first provider is mesa-git: audit 10 R3#2)
    local vk=(); mapfile -t vk < <(vulkan_pkgs)
    pkg_install "${vk[@]}" chatgpt-desktop || rc=1
    return $rc
}
