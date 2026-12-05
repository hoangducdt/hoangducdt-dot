# shellcheck shell=bash
# title: Giao diện & shell fish
# desc: Giao diện tối cho ứng dụng, con trỏ chuột và phông chữ; dùng fish làm shell mặc định.
# desc[en]: Dark look for apps, mouse cursor and fonts; fish as the default shell.
# desc[zh]: 应用深色外观、鼠标指针与字体；fish 作为默认 shell。
# detail: GTK tối (adw-gtk3-dark), con trỏ capitaine, phông mono; Nautilus mở thư mục + ghim Tải về/Tài liệu/Nhạc/Ảnh/Video; kitty là terminal duy nhất; fish làm shell mặc định (+ fisher)
# title[en]: Look & fish shell
# detail[en]: Dark GTK (adw-gtk3-dark), capitaine cursors, mono font; kitty as the only terminal; fish as the default shell (+ fisher)
# title[zh]: 外观与 fish shell
# detail[zh]: 深色 GTK（adw-gtk3-dark）、capitaine 光标、等宽字体；kitty 为唯一终端；fish 为默认 shell（+ fisher）
# default: on
# group: Hệ thống
main() {
    local gs=(gsettings)
    [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && gs=(dbus-run-session gsettings)
    if command -v gsettings >/dev/null; then
        run "${gs[@]}" set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark'
        run "${gs[@]}" set org.gnome.desktop.interface color-scheme 'prefer-dark'
        run "${gs[@]}" set org.gnome.desktop.interface cursor-theme 'capitaine-cursors'
        run "${gs[@]}" set org.gnome.desktop.interface cursor-size 24
        run "${gs[@]}" set org.gnome.desktop.interface monospace-font-name 'JetBrainsMono Nerd Font 11'
        run "${gs[@]}" set com.github.stunkymonkey.nautilus-open-any-terminal terminal 'kitty' 2>/dev/null || true
    fi
    command -v xdg-user-dirs-update >/dev/null && run xdg-user-dirs-update
    # Downloads / Documents / Music / Pictures / Videos pinned in the Nautilus sidebar
    run bash "$DOT/scripts/gtk-bookmarks.sh" || warn "Không ghim được thư mục trong Nautilus — chạy: $DOT/scripts/gtk-bookmarks.sh"
    local fish
    fish="$(command -v fish || true)"
    if [ -n "$fish" ] && [ "$(getent passwd "$USER" | cut -d: -f7)" != "$fish" ]; then
        info "fish làm shell mặc định"
        login_shell "$fish" || warn "Không đổi được shell — chạy: chsh -s $fish"
    fi
    # fish plugins: fisher at a fixed version, its file checked before it runs; all of it detached
    # from the TTY (no sudo for code from the Internet)
    if [ -n "$fish" ] && [ -s "$HOME/.config/fish/fish_plugins" ] && ! dry; then
        local tag=4.4.8 sha=0fb6c81ae3003e95b5671766fa6c25c3597066e29965b7772f6c1b007387356d f
        f="$(mktemp)"
        if untrusted curl -fsSL "https://raw.githubusercontent.com/jorgebucaran/fisher/$tag/functions/fisher.fish" -o "$f" \
            && echo "$sha  $f" | sha256sum -c --quiet - \
            && untrusted fish -c "type -q fisher; or begin; source $f; and fisher install jorgebucaran/fisher@$tag; end; fisher update" >/dev/null 2>&1; then :
        else warn "Không cài được plugin fish (cần mạng) — chạy lại: fisher update"; fi
        rm -f "$f"
    fi
    return 0
}
