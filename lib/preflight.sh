#!/usr/bin/env bash

net_ok() {
    local h
    for h in ${DOT_NET_HOSTS:-https://geo.mirror.pkgbuild.com https://archlinux.org https://cachyos.org}; do
        curl -fsI --max-time 8 -o /dev/null "$h" 2>/dev/null && return 0
    done
    return 1
}

existing_desktop() {
    local dm de
    dm="$(basename "$(readlink "${DOT_DM_LINK:-/etc/systemd/system/display-manager.service}" 2>/dev/null)" 2>/dev/null)"
    case "$dm" in
        sell-login.service) dm="" ;;
        sddm.service) [ ! -e "${DOT_SDDM_CONF:-/etc/sddm.conf.d/hoangducdt.conf}" ] || dm="" ;;
    esac
    de="$(pacman -Qq plasma-desktop plasma-workspace gnome-shell xfce4-session cinnamon mate-panel lxqt-session budgie-desktop hyprland 2>/dev/null | tr '\n' ' ')"
    de="${de% }"
    [ -n "$dm$de" ] && printf '%s\n' "${dm}${dm:+${de:+ · }}${de}"
    return 0
}

qs_git() {
    pacman -Qq quickshell-git quickshell-git-debug 2>/dev/null | head -n1
    return 0
}

aur_review_answered() {
    [ -n "${AUR_REVIEW:-}" ] || grep -qE '^AUR_REVIEW=' "${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/options.env" 2>/dev/null
}

aur_review_ask() {
    local tty="${DOT_TTY:-/dev/tty}" ans
    aur_review_answered && return 0
    [ -r "$tty" ] || return 0
    t "Một số phần mềm được build từ AUR — kho do người dùng đóng góp, không ai kiểm duyệt; tệp PKGBUILD của mỗi gói chạy trên máy bạn khi build."; echo
    t "Đọc và duyệt PKGBUILD từng gói trước khi build? (gói chưa duyệt được bỏ qua và báo tên) [Y/n] "
    read -r ans < "$tty" || ans=n
    if [[ "$ans" =~ ^[nNkK] ]]; then export AUR_REVIEW=no; return 0; fi
    export AUR_REVIEW=yes
    if [ -n "${AUR_REVIEW_CMD:-}" ]; then $AUR_REVIEW_CMD
    else
        command -v paru >/dev/null || sudo pacman -S --needed --noconfirm paru
        bash "$DOT/scripts/aur-review.sh" --with-shell
    fi || { t "Duyệt chưa xong — gói chưa duyệt sẽ được bỏ qua; duyệt sau: install.sh --aur-review rồi install.sh --repair <phần>"; echo; }
    return 0
}

machine_check() {
    local proc="${DOT_PROC:-/proc}" sys="${DOT_SYS:-/sys}" free mem b st cap
    free=$(df -Pk / 2>/dev/null | awk 'NR == 2 { print int($4 / 1048576) }')
    if [ -n "$free" ] && [ "$free" -lt 15 ]; then
        if [ -e "${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/last-run" ]; then
            printf 'warn\tCòn %%1 GB trống trên / — phần cài thêm nhiều gói có thể thiếu chỗ (lần cài đầu cần 15 GB).\t%s\n' "$free"
        else
            printf 'stop\tCòn %%1 GB trống trên / — lần cài đầu cần ít nhất 15 GB cho các gói (vẫn cài, tự chịu rủi ro: DOT_PREFLIGHT=warn ./install.sh).\t%s\n' "$free"
        fi
    fi
    mem=$(awk '/^MemTotal:/ { print int($2 / 1048576 + 0.5) }' "$proc/meminfo" 2>/dev/null)
    [ -n "$mem" ] && [ "$mem" -lt 4 ] && printf 'warn\tMáy có %%1 GB RAM — dưới 4 GB shell và trình duyệt sẽ chậm.\t%s\n' "$mem"
    for b in "$sys"/class/power_supply/BAT*; do
        [ -r "$b/status" ] || continue
        st=$(cat "$b/status"); cap=$(cat "$b/capacity" 2>/dev/null || echo 100)
        [ "$st" = Discharging ] && [ "$cap" -lt 50 ] && printf 'warn\tĐang chạy pin (%%1%%) — cắm sạc trước khi cài (mất điện giữa chừng làm hỏng hệ thống).\t%s\n' "$cap"
    done
    [ -d "$sys/firmware/efi" ] || printf 'warn\tMáy khởi động kiểu BIOS (không UEFI): màn khởi động Plymouth và snapshot khi khởi động có thể không dùng được.\t\n'
    return 0
}

system_check() {
    local osr="${DOT_OS_RELEASE:-/etc/os-release}" id q fs v
    command -v pacman >/dev/null || { printf 'stop\tKhông thấy pacman — bộ cài chỉ chạy trên CachyOS.\t\n'; return 0; }
    id="$(sed -n 's/^ID=//p' "$osr" 2>/dev/null | tr -d '"' | head -n1)"
    [ "$id" = cachyos ] || printf 'stop\tHệ điều hành là %%1, không phải CachyOS — bộ cài viết cho CachyOS bản No Desktop (vẫn cài, tự chịu rủi ro: DOT_PREFLIGHT=warn ./install.sh).\t%s\n' "${id:-?}"
    q="$(pacman -Qq 2>/dev/null)"
    grep -qx linux-cachyos <<< "$q" || printf 'warn\tChưa có kernel linux-cachyos — driver đồ hoạ dựng sẵn (nvidia-open…) theo kernel đó.\t\n'
    grep -qx limine <<< "$q" || printf 'warn\tBootloader không phải limine — không có mục snapshot trong menu khởi động.\t\n'
    fs="$(findmnt -no FSTYPE / 2>/dev/null)"
    [ -z "$fs" ] || [ "$fs" = btrfs ] || printf 'warn\tỔ hệ thống là %%1, không phải btrfs — không có snapshot để quay lại nếu cài hỏng.\t%s\n' "$fs"
    [ "$fs" = btrfs ] && ! grep -qx snapper <<< "$q" && printf 'warn\tChưa có snapper — nên tạo snapshot trước khi cài (README: Trước khi cài).\t\n'
    v="$(pacman -Q niri 2>/dev/null | awk '{ print $2 }')"
    [ -n "$v" ] || v="$(pacman -Si niri 2>/dev/null | awk -F': *' '/^Version/ { print $2; exit }')"
    if [ -z "$v" ]; then printf 'stop\tKhông thấy gói niri trong repo — chạy sudo pacman -Syu rồi chạy lại install.sh.\t\n'
    elif [ "$(vercmp "$v" 26.04)" -lt 0 ] 2>/dev/null; then printf 'stop\tniri %%1 — cần 26.04 trở lên: chạy sudo pacman -Syu rồi chạy lại install.sh.\t%s\n' "$v"
    fi
    return 0
}
