# shellcheck shell=bash
# title: Giao diện & shell fish
# desc: Giao diện tối cho ứng dụng, con trỏ chuột và phông chữ; plugin fish, tuỳ chọn dùng fish làm shell đăng nhập.
# desc[en]: Dark look for apps, mouse cursor and fonts; fish plugins, optionally fish as the login shell.
# desc[zh]: 应用深色外观、鼠标指针与字体；fish 插件，可选将 fish 设为登录 shell。
# detail: GTK tối (adw-gtk3-dark), con trỏ capitaine, phông mono; Nautilus mở thư mục + ghim Tải về/Tài liệu/Nhạc/Ảnh/Video; Nautilus mở terminal bằng kitty; tuỳ chọn: fish làm shell đăng nhập (+ fisher)
# title[en]: Look & fish shell
# detail[en]: Dark GTK (adw-gtk3-dark), capitaine cursors, mono font; Nautilus opens kitty as its terminal; optional: fish as the login shell (+ fisher)
# title[zh]: 外观与 fish shell
# detail[zh]: 深色 GTK（adw-gtk3-dark）、capitaine 光标、等宽字体；Nautilus 使用 kitty 作为终端；可选：fish 为登录 shell（+ fisher）
# option: LOGIN_SHELL | choice:keep,fish | keep | Shell đăng nhập
# label[en]: LOGIN_SHELL | Login shell
# label[zh]: LOGIN_SHELL | 登录 shell
# hint: LOGIN_SHELL | "fish" = đổi shell đăng nhập của tài khoản sang fish (chsh, --restore hoàn tác). "keep" = giữ shell hiện tại; kitty vẫn mở fish theo cấu hình của nó.
# hint[en]: LOGIN_SHELL | "fish" = change the account's login shell to fish (chsh, undone by --restore). "keep" = keep the current shell; kitty still opens fish through its own config.
# hint[zh]: LOGIN_SHELL | "fish" = 将账户的登录 shell 改为 fish（chsh，可用 --restore 撤销）。"keep" = 保留当前 shell；kitty 仍按其配置打开 fish。
# default: on
# group: Hệ thống
gs() {
    if [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then untrusted "$@"; else untrusted dbus-run-session "$@"; fi
}
look_set() {
    local s="$1" k="$2" v="$3" mark="${DOT_STATE:-$HOME/.local/state/hoangducdt-dot}/look-set" old last new
    if dry; then echo "[dry-run] gsettings set $s $k $v"; return 0; fi
    old="$(gs gsettings get "$s" "$k" 2>/dev/null)" && [ -n "$old" ] || return 1
    last="$(awk -F'\t' -v k="$s $k" '$1 == k { print $2 }' "$mark" 2>/dev/null)"
    [ -n "$last" ] || last="$(gs env GSETTINGS_BACKEND=memory gsettings get "$s" "$k" 2>/dev/null)"
    if [ -n "$last" ] && [ "$old" != "$last" ]; then info "Giữ %1 bạn đã chọn: %2" "$k" "$old"; return 0; fi
    gs gsettings set "$s" "$k" "$v" && new="$(gs gsettings get "$s" "$k" 2>/dev/null)" || return 1
    [ "$new" = "$old" ] || manifest gset "$s $k" "$old" "$new"
    mkdir -p "$(dirname "$mark")" && { awk -F'\t' -v k="$s $k" '$1 != k' "$mark" 2>/dev/null; printf '%s %s\t%s\n' "$s" "$k" "$new"; } > "$mark.new" && mv -f -- "$mark.new" "$mark"
}
main() {
    if command -v gsettings >/dev/null; then
        local i=org.gnome.desktop.interface bad=()
        look_set $i gtk-theme adw-gtk3-dark || bad+=(gtk-theme)
        look_set $i color-scheme prefer-dark || bad+=(color-scheme)
        look_set $i cursor-theme capitaine-cursors || bad+=(cursor-theme)
        look_set $i cursor-size 24 || bad+=(cursor-size)
        look_set $i monospace-font-name 'JetBrainsMono Nerd Font 11' || bad+=(monospace-font-name)
        look_set com.github.stunkymonkey.nautilus-open-any-terminal terminal kitty || true
        [ ${#bad[@]} = 0 ] || soft_fail "Không đặt được giao diện ứng dụng: %1" "${bad[*]}"
    fi
    command -v xdg-user-dirs-update >/dev/null && run xdg-user-dirs-update
    run bash "$DOT/scripts/gtk-bookmarks.sh" || warn "Không ghim được thư mục trong Nautilus — chạy: %1/scripts/gtk-bookmarks.sh" "${DOT_REPO:-$DOT}"
    local fish
    fish="$(command -v fish || true)"
    if [ "${LOGIN_SHELL:-keep}" = fish ] && [ -n "$fish" ] && [ "$(getent passwd "$USER" | cut -d: -f7)" != "$fish" ]; then
        info "fish làm shell mặc định"
        login_shell "$fish" || warn "Không đổi được shell — chạy: chsh -s %1" "$fish"
    fi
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
