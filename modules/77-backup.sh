# shellcheck shell=bash
# title: Sao lưu định kỳ
# desc: Sao lưu thư mục home mỗi ngày (restic) vào thư mục bạn chọn — nên ở ổ khác.
# desc[en]: Backs up your home folder every day (restic) into a folder you choose — best on another drive.
# desc[zh]: 每天将主文件夹备份（restic）到你选择的文件夹——最好在另一个磁盘上。
# detail: restic + timer người dùng (hằng ngày, chạy bù khi máy tắt lúc tới giờ); giữ 7 ngày, 4 tuần, 6 tháng; bỏ cache, Steam; mật khẩu kho trong ~/.config/hoangducdt-dot/backup.key (0600 — giữ một bản ở nơi khác)
# title[en]: Scheduled backup
# detail[en]: restic + a user timer (daily, caught up when the machine was off); keeps 7 days, 4 weeks, 6 months; caches and Steam left out; the repository password in ~/.config/hoangducdt-dot/backup.key (0600 — keep a copy elsewhere)
# title[zh]: 定期备份
# detail[zh]: restic + 用户计时器（每天，关机错过时补做）；保留 7 天、4 周、6 个月；跳过缓存和 Steam；仓库密码在 ~/.config/hoangducdt-dot/backup.key（0600——请在别处保留一份）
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
    [[ "$repo" == /* ]] && [[ "$repo" != *$'\n'* ]] || { warn "Thư mục không hợp lệ: $repo"; return 1; }
    case "$repo/" in "$HOME"/*) soft_fail "Kho sao lưu nằm trong home ($repo): ổ hỏng thì mất cả bản sao lưu — nên chọn ổ khác" ;; esac
    pkg_install restic || return 1
    if dry; then echo "[dry-run] restic init $repo; $u/$n.{service,timer}"; return 0; fi
    mkdir -p "$(dirname "$key")" "$u" "$repo" || { warn "Không tạo được $repo"; return 1; }
    if [ ! -s "$key" ]; then (umask 077; head -c 32 /dev/urandom | base64 > "$key"); fi
    chmod 600 "$key"
    if [ ! -f "$repo/config" ]; then
        restic -r "$repo" --password-file "$key" init >/dev/null || { warn "restic không tạo được kho ở $repo"; return 1; }
    fi
    printf '[Unit]\nDescription=Sao lưu home (hoangducdt-dot, restic)\n\n[Service]\nType=oneshot\nNice=19\nIOSchedulingClass=idle\nExecStart=/usr/bin/restic -r "%s" --password-file "%s" backup --one-file-system --exclude-caches --exclude "%%h/.cache" --exclude "%%h/.local/share/Steam" --exclude "%%h/.local/share/Trash" "%%h"\nExecStartPost=/usr/bin/restic -r "%s" --password-file "%s" forget --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --prune\n' \
        "$repo" "$key" "$repo" "$key" > "$u/$n.service"
    printf '[Unit]\nDescription=Sao lưu home mỗi ngày (hoangducdt-dot)\n\n[Timer]\nOnCalendar=daily\nPersistent=true\nRandomizedDelaySec=30min\n\n[Install]\nWantedBy=timers.target\n' > "$u/$n.timer"
    systemctl --user daemon-reload && systemctl --user enable --now "$n.timer" || soft_fail "Không bật được $n.timer"
    info "Sao lưu home mỗi ngày vào $repo. Mật khẩu kho: $key — giữ một bản ở nơi khác (mất nó là không mở được bản sao lưu)."
    info "Xem / khôi phục: restic -r \"$repo\" --password-file \"$key\" snapshots | restore latest --target <thư mục>"
    return 0
}
