# shellcheck shell=bash
# title: Cấu hình người dùng
# desc: Cấu hình sẵn cho terminal, dòng lệnh, cửa sổ và giao diện ứng dụng.
# desc[en]: Ready-made settings for the terminal, command line, windows and app look.
# desc[zh]: 终端、命令行、窗口和应用外观的预设配置。
# warn: File cấu hình cũ cùng tên được cất vào ~/.dotfiles-backup.
# warn[en]: Existing config files with the same names are moved to ~/.dotfiles-backup.
# warn[zh]: 同名的旧配置文件会移到 ~/.dotfiles-backup。
# detail: Liên kết mọi file trong home/ vào $HOME (kitty, fish, starship, fastfetch, niri, GTK…); bản cũ vào ~/.dotfiles-backup
# title[en]: User configuration
# detail[en]: Links every file in home/ into $HOME (kitty, fish, starship, fastfetch, niri, GTK…); old copies go to ~/.dotfiles-backup
# title[zh]: 用户配置
# detail[zh]: 将 home/ 中的所有文件链接到 $HOME（kitty、fish、starship、fastfetch、niri、GTK…）；旧文件移至 ~/.dotfiles-backup
# default: on
# group: Hệ thống
# required: yes
main() {
    info "Liên kết cấu hình (bản cũ → %1)" "$BACKUP"
    link_home
    drop_dead_links
    niri_fill_includes
    # the shell's niri fragments: empty until the shell writes them (a missing include breaks niri)
    local f
    for f in sell-colors sell-outputs sell-input sell-layout sell-binds sell-autostart; do
        [ -e "$HOME/.config/niri/$f.kdl" ] && continue
        if dry; then echo "[dry-run] tạo ~/.config/niri/$f.kdl"; else printf '// sell: chưa có\n' > "$HOME/.config/niri/$f.kdl"; fi
    done
    # monitors: niri finds them itself; the shell (Settings → Màn hình) writes sell-outputs.kdl.
    # cfg/display.kdl (included by config.kdl) starts empty on a new machine.
    if [ ! -e "$HOME/.config/niri/cfg/display.kdl" ]; then
        if dry; then echo "[dry-run] tạo ~/.config/niri/cfg/display.kdl"
        else mkdir -p "$HOME/.config/niri/cfg"; printf '// Màn hình: niri tự nhận; chỉnh ở Settings → Màn hình (sell-outputs.kdl)\n' > "$HOME/.config/niri/cfg/display.kdl"; fi
    fi
    claude_settings
    fish_fastfetch_migrate
    firefox_im_units
    return 0
}

# fastfetch's logo picker lives in functions/fastfetch.fish (a link: it follows the repo). A config.fish
# copied by an older version defines the function itself, which fish would use instead: that block is
# taken out, the rest of the file left as it is (the file as it was kept, "merged": --restore puts it back).
fish_fastfetch_migrate() {
    local f="$HOME/.config/fish/config.fish" real tmp
    [ -f "$f" ] && grep -qx 'function fastfetch --wraps=fastfetch' "$f" || return 0
    if dry; then echo "[dry-run] gỡ hàm fastfetch cũ khỏi ~/.config/fish/config.fish"; return 0; fi
    real="$(readlink -f -- "$f")"
    tmp="$(mktemp "$(dirname "$real")/.config.fish.XXXXXX")" || return 0
    # the block: from its first line to the first "end" back at the start of a line
    awk '/^function fastfetch --wraps=fastfetch$/ { skip = 1; next } skip && /^end$/ { skip = 0; next } !skip' "$real" > "$tmp" || { rm -f -- "$tmp"; return 0; }
    if ! grep -qsF "merged"$'\t'"$f" "$BACKUP/manifest.tsv"; then
        mkdir -p "$BACKUP/$(dirname "${f#"$HOME"/}")" && cp -- "$real" "$BACKUP/${f#"$HOME"/}.merged-from" && manifest merged "$f"
    fi
    chmod --reference="$real" -- "$tmp" 2>/dev/null
    mv -f -- "$tmp" "$real"
    # shellcheck disable=SC2088  # (the path as the user reads it, not one to open)
    info "$(t "Hàm fastfetch chuyển sang %1" "~/.config/fish/functions/fastfetch.fish")"
}

# Claude Code settings: merged (Claude Code writes this file itself), existing values kept. The file as
# it was is kept in the backup and noted ("merged"): --restore puts it back. Written whole (a temp file
# beside the real one, then moved), a symlinked settings file stays a symlink (audit 4 R1#M5).
claude_settings() {
    local dst="$HOME/.claude/settings.json" seed="$DOT/seed/claude-settings.json" real tmp
    [ -s "$seed" ] && ! dry || return 0
    # (jq: a core package — before audit 7 R3#M2 it was in no list and the merge skipped itself silently)
    command -v jq >/dev/null || { soft_fail "Không có jq: chưa gộp cài đặt Claude Code (%1) — cài jq rồi chạy lại: install.sh --repair home" "$dst"; return 0; }
    mkdir -p "$(dirname "$dst")"
    [ -s "$dst" ] || echo '{}' > "$dst"
    real="$(readlink -f -- "$dst")"
    tmp="$(mktemp "$(dirname "$real")/.settings.json.XXXXXX")" || return 0
    if ! jq -s '.[0] * .[1]' "$seed" "$real" > "$tmp"; then rm -f -- "$tmp"; warn "%1 không phải JSON hợp lệ — bỏ qua" "$dst"; return 0; fi
    if cmp -s "$tmp" "$real"; then rm -f -- "$tmp"; return 0; fi
    if ! grep -qsF "merged"$'\t'"$dst" "$BACKUP/manifest.tsv"; then
        mkdir -p "$BACKUP/$(dirname "${dst#"$HOME"/}")" && cp -- "$real" "$BACKUP/${dst#"$HOME"/}.merged-from" && manifest merged "$dst"
    fi
    chmod --reference="$real" -- "$tmp" 2>/dev/null
    mv -f -- "$tmp" "$real"
}

# Firefox: GTK_IM_MODULE=wayland (Lotus) via a user .desktop copy of the system one — made again by a
# path unit whenever Firefox's own changes (an update), removed when Firefox goes (no dead entry).
firefox_im_units() {
    local u="$HOME/.config/systemd/user" n=hoangducdt-firefox-im sh="$HOME/.local/share/hoangducdt-dot/firefox-im.sh"
    if dry; then echo "[dry-run] $u/$n.path + .service, $sh"; else
        mkdir -p "$u" "$(dirname "$sh")" || { soft_fail "Không tạo được %1" "$u"; return 0; }
        # (the copy written beside, then moved: never half a file)
        cat > "$sh" <<'S'
#!/bin/sh
# Made by hoangducdt-dot (modules/30-home.sh): Firefox's .desktop with GTK_IM_MODULE=wayland (Lotus)
s=/usr/share/applications/firefox.desktop f="$HOME/.local/share/applications/firefox.desktop"
if [ -f "$s" ]; then
    mkdir -p "$(dirname "$f")" && sed -E 's|^Exec=|Exec=env GTK_IM_MODULE=wayland |' "$s" > "$f.tmp" && mv -f "$f.tmp" "$f"
else
    rm -f "$f"
fi
S
        printf '[Unit]\nDescription=Firefox .desktop with GTK_IM_MODULE=wayland (follows the system one)\n\n[Path]\nPathChanged=/usr/share/applications/firefox.desktop\n\n[Install]\nWantedBy=default.target\n' > "$u/$n.path"
        printf '[Unit]\nDescription=Firefox .desktop with GTK_IM_MODULE=wayland\n\n[Service]\nType=oneshot\nExecStart=/bin/sh %%h/.local/share/hoangducdt-dot/firefox-im.sh\n' > "$u/$n.service"
        sh "$sh"                     # made now (PathChanged only reacts to later changes)
    fi
    run systemctl --user daemon-reload 2>/dev/null
    run systemctl --user enable --now "$n.path" 2>/dev/null || true
}
