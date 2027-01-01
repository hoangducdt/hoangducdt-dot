# shellcheck shell=bash
if [ -n "${NODE_TEST_CONTEXT:-}" ]; then LOGIN_CTL="${LOGIN_CTL:-/usr/lib/hoangducdt/login-ctl}"; else LOGIN_CTL=/usr/lib/hoangducdt/login-ctl; fi
login_status() { "$LOGIN_CTL" status 2>/dev/null | sed -n "s/^$1=//p"; }
login_screen_state() {
    [ -f "$1/scripts/login-setup.sh" ] || return 0
    bash "$1/scripts/login-setup.sh" --check 2>/dev/null
}
login_screen_update() {
    local err
    err="$(mktemp)" || return 1
    bash "$1/scripts/login-setup.sh" --update 2> "$err" || soft_fail "Chưa cập nhật được màn hình đăng nhập, máy vẫn dùng bản đang có: %1 (thử lại: install.sh --repair login)" "$(tail -n 1 "$err")"
    rm -f -- "$err"
}
login_screen() {
    local from="$1" err why pk=() was
    mapfile -t pk < <(bash "$from/scripts/install.sh" --list login 2>/dev/null | grep -E '^[a-z0-9][a-z0-9.+_-]*$')
    pkg_install "${pk[@]}" || soft_fail "Chưa cài đủ gói của màn hình đăng nhập: %1" "${pk[*]}"
    if ! cmp -s "$from/scripts/login-ctl.sh" "$LOGIN_CTL"; then
        as_root install -Dm755 -- "$from/scripts/login-ctl.sh" "$LOGIN_CTL" || { warn "Không ghi được %1" "$LOGIN_CTL"; return 1; }
    fi
    was="$(login_status on)"
    svc_enable getty@tty1.service || soft_fail "Không bật được getty@tty1 (đăng nhập chữ dự phòng)"
    err="$(mktemp)" || return 1
    if ! bash "$from/scripts/login-setup.sh" 2> "$err"; then
        why="$(tail -n 1 "$err")"; rm -f -- "$err"
        warn "Chưa đổi được màn hình đăng nhập: %1 — máy giữ cách đăng nhập đang có. Sửa rồi chạy lại: install.sh --repair login" "${why:-login-setup}"
        return 1
    fi
    rm -f -- "$err"
    [ "$was" = 1 ] || [ "$(login_status on)" != 1 ] || noted login screen new || { ledger_note login new screen && manifest login screen new; }
}
