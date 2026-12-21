# shellcheck shell=bash
# A cloud drive of the shell (hoangducdt-sell 6.159 OneDrive, 6.160 Google Drive: one program, a service
# each), for modules 76-onedrive and 78-gdrive: its packages, the build for this user (no root), the folder
# picked, its service on for the next login.
#   cloud_drive <onedrive|gdrive> <name shown> <folder, or "" = the default>   → 0 = installed and on
cloud_drive() {
    local a="$1" name="$2" to="${3%"${3##*[!/]}"}" dir="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}" pk err made=""
    # (a dry run's plan comes before the shell is downloaded: what would be done, nothing asked of it)
    if dry; then
        echo "[dry-run] pkg_install <$dir/scripts/install.sh --list $a>; $dir/scripts/onedrive-build.sh;${to:+ sell-onedrive --account $a folder $to;} systemctl --user enable sell-$a.service"
        return 0
    fi
    if [ ! -f "$dir/scripts/onedrive-build.sh" ]; then
        warn "%1: chưa có shell (mục Sell) — bỏ qua" "$name"; return 1
    fi
    if [ -n "$to" ] && drive_unmounted "$to"; then
        warn "%1: ổ chứa %2 chưa được gắn — bỏ qua" "$name" "$to"; return 1
    fi
    # (the shell's clone is the user's: its list read off the sudo ticket — lib/trust.sh)
    pk="$(untrusted bash "$dir/scripts/install.sh" --list "$a" 2>/dev/null | grep -E '^[a-z0-9][a-z0-9.+_-]*$')" || pk=""
    [ -n "$pk" ] || { warn "%1: bản shell này chưa có — cập nhật shell rồi chạy lại" "$name"; return 1; }
    # shellcheck disable=SC2086  # (package names: one word each)
    pkg_install $pk || return 1
    # (this drive chosen, its folder: Settings' "Reinstall" after a failed build turns on only the drives
    # marked so, each in its folder — sell audit 6.160.8 R1-13; gone once it is on)
    local pend="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt/$a/install-pending"
    mkdir -p -- "$(dirname -- "$pend")" && printf '%s\n' "$to" > "$pend"
    untrusted bash "$dir/scripts/onedrive-build.sh" >/dev/null || { soft_fail "%1: chưa build được — Cài đặt → Ổ mạng & đám mây" "$name"; return 2; }
    # (a drive only root writes to: said now, not at the first login)
    if [ -n "$to" ] && ! [ -d "$to" ]; then
        # (the first folder made: all from it down are this run's, taken back if the folder is refused)
        made="$to"; while [ ! -e "$(dirname -- "$made")" ]; do made="$(dirname -- "$made")"; done
        untrusted mkdir -p -- "$to" || { soft_fail "%1: không tạo được thư mục %2 — chọn thư mục khác rồi bật trong Cài đặt → Ổ mạng & đám mây" "$name" "$to"; return 2; }
    fi
    # the folder picked, kept by the shell's own program in its settings: nothing to set again there. Refused
    # (it holds files…): not turned on in another place the user did not pick
    if [ -n "$to" ] && ! err="$(untrusted "$HOME/.local/bin/sell-onedrive" --account "$a" folder "$to" 2>&1)"; then
        printf '%s\n' "$err" >&2
        # (empty folders left in the other cloud drive would be sent there: those made here go, parents too —
        # sell audit 6.160.8 R1-14)
        if [ -n "$made" ]; then
            local p="$to"
            while untrusted rmdir -- "$p" 2>/dev/null && [ "$p" != "$made" ]; do p="$(dirname -- "$p")"; done
        fi
        rm -f -- "$pend"   # (built: the folder is picked again in Settings)
        soft_fail "%1: không dùng được thư mục %2 (phải trống, không chứa thư mục nhà, không trùng ổ đám mây kia) — chọn thư mục khác rồi bật trong Cài đặt → Ổ mạng & đám mây" "$name" "$to"
        return 2
    fi
    systemctl --user enable "sell-$a.service" 2>/dev/null \
        || { soft_fail "%1: chưa bật được — bật trong Cài đặt → Ổ mạng & đám mây" "$name"; return 2; }
    rm -f -- "$pend"
    # (enabled, not started: the installer runs before the session — sell audit 6.159.10 R3-11)
    # (signing in needs a browser and the person: a step the shell shows until done — audit 11 R4#4)
    info "%1: đã cài, chạy từ lần đăng nhập niri tới. Đăng nhập tài khoản: biểu tượng trên khay, hoặc Cài đặt → Ổ mạng & đám mây" "$name"
}
