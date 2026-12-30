# shellcheck shell=bash
cloud_folder() {
    local f="${XDG_CONFIG_HOME:-$HOME/.config}/hoangducdt/$1.json"
    [ -f "$f" ] && python3 -I -c 'import json, sys
try: v = json.load(open(sys.argv[1])).get("mountDir")
except Exception: v = None
print(v if isinstance(v, str) else "")' "$f" 2>/dev/null
    return 0
}
cloud_drive() {
    local a="$1" name="$2" to="${3%"${3##*[!/]}"}" dir="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}" pk err
    # shellcheck disable=SC2088
    case "$to" in "~") to="$HOME" ;; "~/"*) to="$HOME/${to#"~/"}" ;; esac
    local now key="${a^^}_DIR"
    now="$(cloud_folder "$a")"
    if [ -n "$to" ] && [ -n "$now" ] && [ "$now" != "$to" ] && [[ " ${OPT_EXPLICIT:-} " != *" $key "* ]]; then
        info "%1: giữ thư mục đang dùng %2 (đã đổi trong Cài đặt)" "$name" "$now"
        to=""
    fi
    if dry; then
        echo "[dry-run] pkg_install <$dir/scripts/install.sh --list $a>; $dir/scripts/onedrive-build.sh;${to:+ sell-drive --account $a folder $to;} systemctl --user enable sell-$a.service"
        return 0
    fi
    if [ ! -f "$dir/scripts/onedrive-build.sh" ]; then
        warn "%1: chưa có shell (mục Sell) — bỏ qua" "$name"; return 1
    fi
    if [ -n "$to" ] && drive_unmounted "$to"; then
        warn "%1: ổ chứa %2 chưa được gắn — bỏ qua" "$name" "$to"; return 1
    fi
    local sealed=1 from
    sell_seal "$dir" || sealed=0
    from="${SELL_SEALED:-$dir}"
    pk="$(untrusted bash "$from/scripts/install.sh" --list "$a" 2>/dev/null | grep -E '^[a-z0-9][a-z0-9.+_-]*$')" || pk=""
    sell_unseal
    [ -n "$pk" ] || { warn "%1: bản shell này chưa có — cập nhật shell rồi chạy lại" "$name"; return 1; }
    # shellcheck disable=SC2086
    if [ $sealed = 1 ]; then pkg_install $pk || return 1
    elif ! pacman -T $pk >/dev/null 2>&1; then
        warn "%1: còn thiếu gói, mà không lấy được danh sách từ %2 (cần mạng; bản shell đang có phải nằm trong một nhánh hoặc thẻ ở đó) — bỏ qua" "$name" "$SELL_REPO"; return 1
    fi
    local pend="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt/$a/install-pending"
    mkdir -p -- "$(dirname -- "$pend")" && printf '%s\n' "$to" > "$pend"
    untrusted bash "$dir/scripts/onedrive-build.sh" >/dev/null || { soft_fail "%1: chưa build được — Cài đặt → Ổ mạng & đám mây" "$name"; return 2; }
    local drive="$HOME/.local/bin/sell-drive"
    [ -x "$drive" ] || drive="$HOME/.local/bin/sell-onedrive"
    if [ -n "$to" ] && ! err="$(untrusted "$drive" --account "$a" folder "$to" 2>&1)"; then
        printf '%s\n' "$err" >&2
        rm -f -- "$pend"
        soft_fail "%1: không dùng được thư mục %2 (phải trống, không chứa thư mục nhà, không trùng ổ đám mây kia) — chọn thư mục khác rồi bật trong Cài đặt → Ổ mạng & đám mây" "$name" "$to"
        return 2
    fi
    if [ -n "$to" ] && ! [ -d "$to" ]; then
        untrusted mkdir -p -- "$to" || { soft_fail "%1: không tạo được thư mục %2 — chọn thư mục khác rồi bật trong Cài đặt → Ổ mạng & đám mây" "$name" "$to"; return 2; }
    fi
    systemctl --user enable "sell-$a.service" 2>/dev/null \
        || { soft_fail "%1: chưa bật được — bật trong Cài đặt → Ổ mạng & đám mây" "$name"; return 2; }
    rm -f -- "$pend"
    info "%1: đã cài, chạy từ lần đăng nhập niri tới. Đăng nhập tài khoản: biểu tượng trên khay, hoặc Cài đặt → Ổ mạng & đám mây" "$name"
}
