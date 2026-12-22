# shellcheck shell=bash
uninstall_main() {
    local dry="${1:-}" base="$HOME/.dotfiles-backup" sd="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}" r rc=0 added
    if [ -z "$dry" ] && [ -z "${DOT_YES:-}" ] && [ -t 0 ]; then
        local a; t "Gỡ phần của bộ cài và shell, hoàn tác mọi lần cài (gói giữ nguyên)? [y/N] "; read -r a || a=""
        [[ "$a" =~ ^[yYcC] ]] || { say "Đã huỷ — không đổi gì."; return 0; }
    fi
    if [ -f "$sd/scripts/install.sh" ]; then
        say "Gỡ shell (liên kết, include niri, trợ giúp hệ thống)"
        bash "$sd/scripts/install.sh" --uninstall ${dry:+--dry-run} || rc=1
    fi
    if [ -d "$base" ]; then
        local runs=(); for r in "$base"/[0-9]*-[0-9]*/; do r="${r%/}"; r="${r##*/}"; [[ "$r" =~ ^[0-9]{8}-[0-9]{6}$ ]] && runs+=("$r"); done
        for r in $(printf '%s\n' "${runs[@]}" | sort -r); do
            [ -f "$base/$r/manifest.tsv" ] || continue
            say "Hoàn tác lần cài %1" "$r"
            DOT_ROLLBACK=1 bash "$DOT/scripts/restore.sh" "$r" ${dry:+--dry-run} || rc=1
        done
    fi
    added="$(for r in "$base"/*/; do [ -f "$r/packages-before.txt" ] && [ -f "$r/packages-after.txt" ] && comm -13 <(sort "$r/packages-before.txt") <(sort "$r/packages-after.txt"); done 2>/dev/null | sed 's/ (AUR)$//' | sort -u | tr '\n' ' ')"
    if [ -n "${added// /}" ]; then
        say "Gói các lần cài đã thêm (không tự gỡ — gỡ những gói bạn không cần): %1" "$added"
        say "Lệnh gỡ: sudo pacman -Rns <gói…>"
    fi
    if [ -n "$dry" ]; then say "Chạy thử — chưa đổi gì."; return $rc; fi
    if [ $rc != 0 ]; then say "Chưa gỡ xong hết — xem các dòng lỗi ở trên rồi chạy lại."; return $rc; fi
    say "Xong. Khởi động lại để áp dụng (màn đăng nhập, dịch vụ, fstab)."
    return $rc
}
