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

# A development build of Quickshell already installed (quickshell-git and the like): the shell is
# written for the release build, and pacman --noconfirm refuses the swap (it conflicts) — printed
# so install.sh can say what to remove before anything is installed
qs_git() {
    pacman -Qq quickshell-git quickshell-git-debug 2>/dev/null | head -n1
    return 0
}

# The machine itself (5.5 A6): one line per finding, "stop<TAB>…" (the install can't go on) or
# "warn<TAB>…"; messages are i18n keys with %1. Free space on / (the packages, the wallpapers),
# memory, a laptop on battery, legacy BIOS boot. DOT_PROC / DOT_SYS: tests.
machine_check() {
    local proc="${DOT_PROC:-/proc}" sys="${DOT_SYS:-/sys}" free mem b st cap
    free=$(df -Pk / 2>/dev/null | awk 'NR == 2 { print int($4 / 1048576) }')
    [ -n "$free" ] && [ "$free" -lt 15 ] && printf 'stop\tCòn %%1 GB trống trên / — cần ít nhất 15 GB (gói, hình nền).\t%s\n' "$free"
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
