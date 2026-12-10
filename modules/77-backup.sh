# shellcheck shell=bash
# title: Sao lưu định kỳ
# desc: Sao lưu thư mục home mỗi ngày (restic) vào thư mục bạn chọn — nên ở ổ khác.
# desc[en]: Backs up your home folder every day (restic) into a folder you choose — best on another drive.
# desc[zh]: 每天将主文件夹备份（restic）到你选择的文件夹——最好在另一个磁盘上。
# detail: restic + timer người dùng (hằng ngày, chạy bù khi máy tắt lúc tới giờ); giữ 7 ngày, 4 tuần, 6 tháng; bỏ cache, Steam, bộ hình nền tải về (~/Pictures/Wallpapers, Live Wallpapers — tải lại được); mật khẩu kho trong ~/.config/hoangducdt-dot/backup.key (0600 — giữ một bản ở nơi khác)
# title[en]: Scheduled backup
# detail[en]: restic + a user timer (daily, caught up when the machine was off); keeps 7 days, 4 weeks, 6 months; caches, Steam and the downloaded wallpaper collection (~/Pictures/Wallpapers, Live Wallpapers — downloadable again) left out; the repository password in ~/.config/hoangducdt-dot/backup.key (0600 — keep a copy elsewhere)
# title[zh]: 定期备份
# detail[zh]: restic + 用户计时器（每天，关机错过时补做）；保留 7 天、4 周、6 个月；跳过缓存、Steam 和下载的壁纸集（~/Pictures/Wallpapers、Live Wallpapers — 可重新下载）；仓库密码在 ~/.config/hoangducdt-dot/backup.key（0600——请在别处保留一份）
# option: BACKUP_REPO | dir | | Thư mục chứa bản sao lưu (nên ở ổ khác)
# label[en]: BACKUP_REPO | Folder for the backups (best on another drive)
# label[zh]: BACKUP_REPO | 存放备份的文件夹（最好在另一个磁盘上）
# hint: BACKUP_REPO | Ổ hỏng thì bản sao lưu trên cùng ổ mất theo: chọn ổ khác hoặc ổ ngoài luôn cắm.
# hint[en]: BACKUP_REPO | A backup on the same drive is lost with it: pick another drive, or an external one kept plugged in.
# hint[zh]: BACKUP_REPO | 与数据在同一磁盘上的备份会一起丢失：请选择另一个磁盘或常插的外接磁盘。
# default: off
# group: Riêng của máy
main() {
    # (5.7 C3)
    local repo="${BACKUP_REPO:-}" key="$HOME/.config/hoangducdt-dot/backup.key" u="$HOME/.config/systemd/user" n=hoangducdt-backup
    [ -n "$repo" ] || { soft_fail "Chưa chọn thư mục chứa bản sao lưu (BACKUP_REPO) — bỏ qua"; return 0; }
    [[ "$repo" == /* ]] && [[ "$repo" != *$'\n'* ]] || { warn "Thư mục không hợp lệ: %1" "$repo"; return 1; }
    case "$repo/" in "$HOME"/*) soft_fail "Kho sao lưu nằm trong home (%1): ổ hỏng thì mất cả bản sao lưu — nên chọn ổ khác" "$repo" ;; esac
    # (libnotify: notify-send, a failed backup said on the desktop)
    pkg_install restic libnotify || return 1
    if dry; then echo "[dry-run] restic init $repo; $u/$n.{service,timer}"; next_step backup-key; return 0; fi
    mkdir -p "$(dirname "$key")" "$u" "$repo" || { warn "Không tạo được %1" "$repo"; return 1; }
    # the backups on, only with a key that opens the repository: a reinstall that kept the folder made
    # a new key, and restic said "wrong password" every day while the module said ok (audit 5 R5#1)
    # (and the failed run the old timer left: --doctor kept saying ✗ for it)
    off() { systemctl --user disable --now "$n.timer"; systemctl --user reset-failed "$n.service"; }
    if [ ! -f "$repo/config" ]; then
        if [ ! -s "$key" ]; then (umask 077; head -c 32 /dev/urandom | base64 > "$key"); fi
        chmod 600 "$key"
        restic -r "$repo" --password-file "$key" init >/dev/null || { warn "restic không tạo được kho ở %1" "$repo"; return 1; }
    elif [ ! -s "$key" ]; then
        off >/dev/null 2>&1
        soft_fail "$(t "%1 đã có kho sao lưu nhưng máy không có khoá của nó (%2) — chưa bật sao lưu: chép khoá cũ vào %2 (hoặc chọn thư mục khác) rồi chạy lại phần này" "$repo" "$key")"
        return 0
    fi
    chmod 600 "$key"
    if ! restic -r "$repo" --password-file "$key" cat config >/dev/null 2>&1; then
        off >/dev/null 2>&1; rm -f -- "$u/$n.timer"
        soft_fail "$(t "Khoá %2 không mở được kho sao lưu ở %1 (kho tạo với mật khẩu khác?) — chưa bật sao lưu: chép khoá cũ vào %2, hoặc chọn thư mục khác, rồi chạy lại phần này" "$repo" "$key")"
        return 0
    fi
    # a backup that fails says so on the desktop (in the language picked; % doubled for systemd)
    local title body
    title="$(t "Sao lưu hằng ngày bị lỗi" | sed 's/%/%%/g; s/"/'"'"'/g')"
    body="$(t "Xem: journalctl --user -u %1" "$n" | sed 's/%/%%/g; s/"/'"'"'/g')"
    printf '[Unit]\nDescription=Báo sao lưu lỗi (hoangducdt-dot)\n\n[Service]\nType=oneshot\nExecStart=/usr/bin/notify-send -u critical -a hoangducdt-backup "%s" "%s"\n' "$title" "$body" > "$u/$n-failed.service"
    printf '[Unit]\nDescription=Sao lưu home (hoangducdt-dot, restic)\nOnFailure=%s-failed.service\n\n[Service]\nType=oneshot\nNice=19\nIOSchedulingClass=idle\nExecStart=/usr/bin/restic -r "%s" --password-file "%s" backup --one-file-system --exclude-caches --exclude "%%h/.cache" --exclude "%%h/.local/share/Steam" --exclude "%%h/.local/share/Trash" --exclude "%%h/Pictures/Wallpapers" --exclude "%%h/Pictures/Live Wallpapers" "%%h"\nExecStartPost=/usr/bin/restic -r "%s" --password-file "%s" forget --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --prune\n' \
        "$n" "$repo" "$key" "$repo" "$key" > "$u/$n.service"
    printf '[Unit]\nDescription=Sao lưu home mỗi ngày (hoangducdt-dot)\n\n[Timer]\nOnCalendar=daily\nPersistent=true\nRandomizedDelaySec=30min\n\n[Install]\nWantedBy=timers.target\n' > "$u/$n.timer"
    systemctl --user daemon-reload && systemctl --user enable --now "$n.timer" || soft_fail "Không bật được %1.timer" "$n"
    # the key lives on the home disk: keeping a copy elsewhere stays in the shell's "left to do" list
    # (Settings → About) until marked done — said once in the log only, before (audit 6 R4 F3)
    next_step backup-key
    info "Sao lưu home mỗi ngày vào %1. Mật khẩu kho: %2 — giữ một bản ở nơi khác (mất nó là không mở được bản sao lưu)." "$repo" "$key"
    info "Xem / khôi phục: restic -r \"%1\" --password-file \"%2\" snapshots | restore latest --target <thư mục>" "$repo" "$key"
    return 0
}
