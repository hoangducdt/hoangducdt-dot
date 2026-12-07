# shellcheck shell=bash
# title: Game
# desc: Steam và các công cụ chơi game trên Linux.
# desc[en]: Steam and the tools for gaming on Linux.
# desc[zh]: Steam 及 Linux 游戏工具。
# detail: cachyos-gaming-meta, Steam, Proton-GE, MangoHud… (packages/gaming.txt)
# title[en]: Gaming
# detail[en]: cachyos-gaming-meta, Steam, Proton-GE, MangoHud… (packages/gaming.txt)
# title[zh]: 游戏
# detail[zh]: cachyos-gaming-meta、Steam、Proton-GE、MangoHud…（packages/gaming.txt）
# default: off
# group: Ứng dụng
# option: PKGS_GAMING | packages:gaming | all | Gói game
# label[en]: PKGS_GAMING | Gaming packages
# label[zh]: PKGS_GAMING | 游戏软件包
# hint: PKGS_GAMING | Bỏ chọn phần mềm bạn không cần; chọn "Cài tất cả" để cài hết.
# hint[en]: PKGS_GAMING | Untick what you don't need; "Install all" installs everything.
# hint[zh]: PKGS_GAMING | 取消勾选不需要的软件；选择“全部安装”即全部安装。
# NVIDIA among the cards: the GPU part's choice (15-gpu), automatic = the cards found
gaming_nvidia() {
    local g="${GPU:-auto}"
    if [ "$g" = auto ]; then gpu_vendors | grep -qx nvidia; else [ "$g" = nvidia ]; fi
}
main() {
    local list
    mapfile -t list < <(picked gaming "${PKGS_GAMING-all}")
    # without NVIDIA (AMD / Intel, or a card 15-gpu doesn't know: GPU=none, a VM's virtio) the
    # drivers the gaming meta needs come from mesa: named first, else pacman --noconfirm picks the
    # first provider — mesa-git, which conflicts with the mesa installed (audit 5 R3#3)
    [ ${#list[@]} -gt 0 ] && ! gaming_nvidia && list=(mesa lib32-mesa "${list[@]}")
    pkg_install "${list[@]}" || return 1
    # Steam in the tray at login (when it is installed — cachyos-gaming-meta brings it)
    if dry || command -v steam >/dev/null; then autostart_add steam "exec steam -silent"; fi
    # the firewall (90-services) would block Steam's LAN ports (Remote Play, local game transfers,
    # client discovery): open them (ufw's own "Steam" app profile) to private networks only
    if command -v ufw >/dev/null; then
        local net
        for net in 192.168.0.0/16 10.0.0.0/8 172.16.0.0/12; do
            ufw_allow from "$net" to any app Steam || soft_fail "ufw: không mở được cổng Steam cho %1" "$net"
        done
    fi
    return 0
}
