# shellcheck shell=bash
# title: Game
# desc: Steam và các công cụ chơi game trên Linux.
# desc[en]: Steam and the tools for gaming on Linux.
# desc[zh]: Steam 及 Linux 游戏工具。
# detail: cachyos-gaming-meta, Steam, Proton-GE, Lutris, Heroic, GameMode… (packages/gaming.txt); FPS trong game: Game HUD của shell
# title[en]: Gaming
# detail[en]: cachyos-gaming-meta, Steam, Proton-GE, Lutris, Heroic, GameMode… (packages/gaming.txt); in-game FPS: the shell's Game HUD
# title[zh]: 游戏
# detail[zh]: cachyos-gaming-meta、Steam、Proton-GE、Lutris、Heroic、GameMode…（packages/gaming.txt）；游戏内 FPS：shell 的 Game HUD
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
    # drivers the gaming meta needs come first — mesa and the card's Vulkan driver (lavapipe when not
    # recognised): else pacman --noconfirm picks the first provider, mesa-git, which conflicts with the
    # mesa installed (audit 5 R3#3; mesa alone provides no vulkan-driver: audit 10 R3#2)
    local vk=()
    [ ${#list[@]} -gt 0 ] && ! gaming_nvidia && { mapfile -t vk < <(vulkan_pkgs lib32); list=(mesa lib32-mesa "${vk[@]}" "${list[@]}"); }
    # Steam's CJK / bitmap fonts (they came with cachyos-gaming-applications), and the headers the
    # shell's Game HUD layer is built with
    [ ${#list[@]} -gt 0 ] && list+=(wqy-zenhei xorg-fonts-misc vulkan-headers)
    pkg_install "${list[@]}" || return 1
    # the Game HUD's Vulkan FPS layer (sell docs/5.72-game-hud.md), built per user from the shell
    local sell="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}"
    if [ ${#list[@]} -gt 0 ] && { dry || [ -x "$sell/scripts/fps-layer-build.sh" ]; }; then
        # the script says why when it fails (missing headers / compiler, the compiler's last lines)
        local out
        if out="$(run "$sell/scripts/fps-layer-build.sh" 2>&1)"; then [ -n "$out" ] && printf '%s\n' "$out"
        else soft_fail "Không build được Vulkan layer đo FPS của Game HUD: %1" "$out"; fi
    fi
    # the Game HUD measures only games given the launch option by default (sell docs/5.72)
    [ ${#list[@]} -gt 0 ] && info "Game HUD (Mod+Shift+F12): đo FPS game nào thì thêm launch option Steam %1, hoặc Cài đặt → Gaming → Game HUD → Đo cho → Mọi game" "SELL_FPS=1 %command%"
    # Steam in the tray at login (when it is installed — cachyos-gaming-meta brings it), once an account
    # signed in on it: before, its "Sign in to Steam" box at every login (audit 10 R4#1)
    if dry || command -v steam >/dev/null; then autostart_add steam "[ -s ~/.local/share/Steam/config/loginusers.vdf ] && exec steam -silent"; fi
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
