#!/usr/bin/env bash
# Checks before anything is installed (sourced by install.sh).

# The package servers answer? (a Wi-Fi not set up yet is the usual cause: nmtui / iwctl)
net_ok() {
    local h
    for h in ${DOT_NET_HOSTS:-https://geo.mirror.pkgbuild.com https://archlinux.org https://cachyos.org}; do
        curl -fsI --max-time 8 -o /dev/null "$h" 2>/dev/null && return 0
    done
    return 1
}

# A desktop already on this machine (its display manager and/or desktop packages), one line:
# "gdm.service · gnome-shell" — empty when there is none (or SDDM alone, which the install uses).
existing_desktop() {
    local dm de
    dm="$(basename "$(readlink "${DOT_DM_LINK:-/etc/systemd/system/display-manager.service}" 2>/dev/null)" 2>/dev/null)"
    [ "$dm" = sddm.service ] && dm=""
    de="$(pacman -Qq plasma-desktop plasma-workspace gnome-shell xfce4-session cinnamon mate-panel lxqt-session budgie-desktop hyprland 2>/dev/null | tr '\n' ' ')"
    de="${de% }"
    [ -n "$dm$de" ] && printf '%s\n' "${dm}${dm:+${de:+ · }}${de}"
    return 0
}

# A development build of Quickshell already installed (quickshell-git and the like): printed so
# install.sh can say it is kept (QS_BUILD=auto) or swapped for the release one (QS_BUILD=release)
qs_git() {
    pacman -Qq quickshell-git quickshell-git-debug 2>/dev/null | head -n1
    return 0
}

# Read the AUR packages' PKGBUILDs before they are built? (4.27) Asked once, on the TTY before the
# graphical installer opens (it has none to show a PKGBUILD on); the answer is a pick like any other
# (options.env), so never asked again. True when it was answered (or given: AUR_REVIEW set).
aur_review_answered() {
    [ -n "${AUR_REVIEW:-}" ] || grep -qE '^AUR_REVIEW=' "${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/options.env" 2>/dev/null
}

# The question itself (install.sh): the answer exported as AUR_REVIEW (the option's default in the
# front-ends — config.env), "yes" also reads the PKGBUILDs now (scripts/aur-review.sh). Enter = yes.
# DOT_TTY / AUR_REVIEW_CMD: tests.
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

# The machine itself (5.5 A6): one line per finding, "stop<TAB>…" (the install can't go on) or
# "warn<TAB>…"; messages are i18n keys with %1. Free space on / (the packages: the wallpapers check
# their own room, 85-wallpapers) — a stop for a first install only: a machine installed before
# (--repair / --resume / --config of a part or two) is warned (audit 10 R3#8, R4#3) —, memory, a
# laptop on battery, legacy BIOS boot. DOT_PROC / DOT_SYS: tests.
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

# The system the install is written for (CachyOS "No Desktop": kernel linux-cachyos, limine, btrfs +
# snapper, niri >= 26.04 from the repos), said before anything is installed — never an install left
# half-done because of it. One line per finding, like machine_check: "stop" (CachyOS itself, pacman,
# a niri too old in the repos) or "warn" (what only a part of the install needs). DOT_PREFLIGHT=warn
# (install.sh) turns the stops into warnings. DOT_OS_RELEASE: tests.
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
    # niri: the one installed, else the repos' (the package database may be old: -Syu first)
    v="$(pacman -Q niri 2>/dev/null | awk '{ print $2 }')"
    [ -n "$v" ] || v="$(pacman -Si niri 2>/dev/null | awk -F': *' '/^Version/ { print $2; exit }')"
    if [ -z "$v" ]; then printf 'stop\tKhông thấy gói niri trong repo — chạy sudo pacman -Syu rồi chạy lại install.sh.\t\n'
    elif [ "$(vercmp "$v" 26.04)" -lt 0 ] 2>/dev/null; then printf 'stop\tniri %%1 — cần 26.04 trở lên: chạy sudo pacman -Syu rồi chạy lại install.sh.\t%s\n' "$v"
    fi
    return 0
}
