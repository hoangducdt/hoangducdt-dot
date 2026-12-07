# shellcheck shell=bash
# title: Hệ thống lõi
# desc: Nền tảng của hệ thống: cập nhật máy, cài trình quản lý cửa sổ, terminal, phông chữ, âm thanh và mạng.
# desc[en]: The foundation: updates the system and installs the window manager, terminal, fonts, sound and networking.
# desc[zh]: 系统基础：更新系统并安装窗口管理器、终端、字体、声音与网络。
# warn: Chỉ gỡ yay, zsh, terminal khác khi bạn chọn ở phần tuỳ chọn (mặc định giữ nguyên).
# warn[en]: Removes yay, zsh or other terminals only when you pick it in the options (kept by default).
# warn[zh]: 仅当你在选项中选择时才移除 yay、zsh 或其他终端（默认保留）。
# detail: Cập nhật hệ thống, bật kho multilib (gói 32-bit), gói lõi (niri, kitty, fish, phông, âm thanh, mạng…); tuỳ chọn: gỡ yay, zsh, terminal khác
# title[en]: Core system
# detail[en]: Updates the system, turns on the multilib repo (32-bit packages), core packages (niri, kitty, fish, fonts, audio, network…); optional: removes yay, zsh, other terminals
# title[zh]: 核心系统
# detail[zh]: 更新系统，启用 multilib 软件源（32 位软件包），安装核心软件包（niri、kitty、fish、字体、音频、网络…）；可选：移除 yay、zsh 及其他终端
# option: LTS_KERNEL | choice:no,yes | no | Kernel LTS dự phòng
# label[en]: LTS_KERNEL | A fallback LTS kernel
# label[zh]: LTS_KERNEL | 备用 LTS 内核
# hint: LTS_KERNEL | Thêm một kernel bản dài hạn vào menu khởi động: kernel chính lỗi sau một lần cập nhật thì vẫn vào được máy.
# hint[en]: LTS_KERNEL | Adds a long-term kernel to the boot menu: if the main kernel breaks after an update, the machine still starts.
# hint[zh]: LTS_KERNEL | 在启动菜单中添加长期支持内核：主内核在更新后出错时，仍可进入系统。
# option: AUR_REVIEW | choice:no,yes | $AUR_REVIEW | Duyệt PKGBUILD trước khi build gói AUR
# label[en]: AUR_REVIEW | Review PKGBUILDs before building AUR packages
# label[zh]: AUR_REVIEW | 构建 AUR 软件包前审查 PKGBUILD
# hint: AUR_REVIEW | "yes" = chỉ build gói AUR đã đọc và duyệt (giao diện đồ hoạ: đọc và duyệt ở trang Tóm tắt; giao diện chữ: hỏi ở TTY; hoặc install.sh --aur-review); gói chưa duyệt hoặc PKGBUILD đã đổi thì bỏ qua và báo tên.
# hint[en]: AUR_REVIEW | "yes" = build only the AUR packages read and approved (graphical installer: read and approved on its summary page; text installer: asked on the TTY; or install.sh --aur-review); one not approved, or whose PKGBUILD changed, is skipped and named.
# hint[zh]: AUR_REVIEW | "yes" = 只构建已阅读并批准的 AUR 软件包（图形安装程序：在摘要页阅读并批准；文本安装程序：在 TTY 上询问；或使用 install.sh --aur-review）；未批准或 PKGBUILD 已变更的软件包会被跳过并列出。
# option: REMOVE_TERMINALS | choice:keep,remove | keep | Terminal khác (konsole, alacritty, foot…)
# label[en]: REMOVE_TERMINALS | Other terminals (konsole, alacritty, foot…)
# label[zh]: REMOVE_TERMINALS | 其他终端（konsole、alacritty、foot…）
# hint: REMOVE_TERMINALS | "remove" = gỡ các terminal khác, kitty là terminal duy nhất. "keep" = để nguyên (kitty vẫn là terminal của shell).
# hint[en]: REMOVE_TERMINALS | "remove" = uninstall the other terminals, kitty becomes the only one. "keep" = leave them (kitty is still the shell's terminal).
# hint[zh]: REMOVE_TERMINALS | "remove" = 卸载其他终端，kitty 成为唯一终端。"keep" = 保留（kitty 仍是外壳使用的终端）。
# option: REMOVE_ZSH | choice:keep,remove | keep | zsh và cấu hình zsh của CachyOS
# label[en]: REMOVE_ZSH | zsh and CachyOS's zsh config
# label[zh]: REMOVE_ZSH | zsh 及 CachyOS 的 zsh 配置
# hint: REMOVE_ZSH | "remove" = gỡ zsh (shell đăng nhập đang là zsh thì đổi sang fish trước). "keep" = để nguyên.
# hint[en]: REMOVE_ZSH | "remove" = uninstall zsh (a zsh login shell is switched to fish first). "keep" = leave it.
# hint[zh]: REMOVE_ZSH | "remove" = 卸载 zsh（登录 shell 为 zsh 时先切换为 fish）。"keep" = 保留。
# option: REMOVE_YAY | choice:keep,remove | keep | yay (AUR helper khác)
# label[en]: REMOVE_YAY | yay (another AUR helper)
# label[zh]: REMOVE_YAY | yay（另一个 AUR 助手）
# hint: REMOVE_YAY | Bộ cài dùng paru. "remove" = gỡ yay; "keep" = để nguyên.
# hint[en]: REMOVE_YAY | The installer uses paru. "remove" = uninstall yay; "keep" = leave it.
# hint[zh]: REMOVE_YAY | 安装器使用 paru。"remove" = 卸载 yay；"keep" = 保留。
# default: on
# group: Hệ thống
# required: yes
# What this hardware needs that a minimal system may lack (5.5 A8): the CPU's microcode (AMD /
# Intel), and the firmware of Intel's Smart Sound audio (laptops: no sound without it). Nothing for
# hardware that isn't there. DOT_CPUINFO: tests.
hw_pkgs() {
    case "$(awk -F': ' '/^vendor_id/ { print $2; exit }' "${DOT_CPUINFO:-/proc/cpuinfo}" 2>/dev/null)" in
        AuthenticAMD) echo amd-ucode ;;
        GenuineIntel) echo intel-ucode ;;
    esac
    lspci 2>/dev/null | grep -iE 'audio|multimedia' | grep -qiE 'smart sound|cavs|\bsst\b' && echo sof-firmware
    return 0
}

# In a virtual machine (5.7 C5): the guest tools of its hypervisor — clipboard and screen size with
# the host, clean shutdown, time sync — and their services. Nothing on real hardware.
# "<packages>|<services>"
vm_guest() {
    case "$(systemd-detect-virt --vm 2>/dev/null)" in
        kvm|qemu) echo "qemu-guest-agent spice-vdagent|qemu-guest-agent.service" ;;
        oracle) echo "virtualbox-guest-utils|vboxservice.service" ;;
        vmware) echo "open-vm-tools|vmtoolsd.service vmware-vmblock-fuse.service" ;;
        microsoft) echo "hyperv|hv_kvp_daemon.service hv_vss_daemon.service" ;;
    esac
    return 0
}

# The fallback LTS kernel's packages (5.7 C6): CachyOS's or Arch's, its headers (DKMS drivers build
# for it), and the prebuilt NVIDIA module for it when the main kernel uses one
lts_pkgs() {
    local q; q="$(pacman -Qq 2>/dev/null)"
    if grep -q '^linux-cachyos$' <<< "$q"; then
        echo linux-cachyos-lts linux-cachyos-lts-headers
        grep -q '^linux-cachyos-nvidia-open$' <<< "$q" && echo linux-cachyos-lts-nvidia-open
    else echo linux-lts linux-lts-headers; fi
    return 0
}

# The packages to remove: only the "## <group>" sections of packages/remove.txt picked "remove" (all kept by default)
remove_picked() {
    local g k
    for g in yay:REMOVE_YAY zsh:REMOVE_ZSH term:REMOVE_TERMINALS; do
        k="${g#*:}"; [ "${!k:-keep}" = remove ] || continue
        awk -v g="${g%%:*}" '/^## / { in_g = ($2 == g); next } { sub(/#.*/, "") } in_g && NF { print $1 }' "$DOT/packages/remove.txt"
    done
    return 0
}

main() {
    grep -q '^ID=cachyos' /etc/os-release 2>/dev/null || warn "Không phải CachyOS: các gói cachyos-* có thể không có."
    progress 1 4 "Cập nhật hệ thống"
    # lib32-* packages (32-bit Vulkan, Steam…) live in multilib: on unless pacman.conf already has it
    local conf="${PACMAN_CONF:-/etc/pacman.conf}"
    if ! grep -q '^\[multilib\]' "$conf" 2>/dev/null; then
        info "Bật repo multilib (gói 32-bit: Steam, Vulkan 32-bit) trong %1" "$conf"
        root_append "$conf" $'\n[multilib]\nInclude = /etc/pacman.d/mirrorlist' || { warn "Không ghi được %1" "$conf"; return 1; }
    fi
    # the fastest mirrors when the list is two weeks old or more (a fresh install's often is): CachyOS'
    # own ranking (its repos and Arch's), else reflector; the lists saved for --restore (5.5 A10)
    local ml=/etc/pacman.d/mirrorlist
    if [ -z "$(find "$ml" -mtime -14 2>/dev/null)" ]; then
        if command -v cachyos-rate-mirrors >/dev/null; then
            info "Xếp lại mirror theo tốc độ (cachyos-rate-mirrors)"
            backup_root "$ml"; backup_root /etc/pacman.d/cachyos-mirrorlist
            as_root cachyos-rate-mirrors >/dev/null 2>&1 || soft_fail "Không xếp lại được mirror — dùng danh sách cũ"
        elif command -v reflector >/dev/null; then
            info "Xếp lại mirror theo tốc độ (reflector)"
            backup_root "$ml"
            as_root reflector --latest 20 --protocol https --sort rate --save "$ml" >/dev/null 2>&1 || soft_fail "Không xếp lại được mirror — dùng danh sách cũ"
        fi
    fi
    as_root pacman -Syu --noconfirm || return 1
    local vm vmp vms; vm="$(vm_guest)"
    if [ -n "$vm" ]; then
        vmp="${vm%%|*}"; vms="${vm#*|}"
        info "Máy ảo: cài công cụ khách (%1)" "$vmp"
        # shellcheck disable=SC2086  # (lists of names)
        if as_root pacman -S --needed --noconfirm $vmp; then for u in $vms; do svc_enable "$u" || soft_fail "Không bật được %1" "$u"; done
        else soft_fail "Không cài được công cụ máy ảo: %1" "$vmp"; fi
    fi
    if [ "${LTS_KERNEL:-no}" = yes ]; then
        local lts; mapfile -t lts < <(lts_pkgs | tr ' ' '\n')
        info "Kernel LTS dự phòng: %1" "${lts[*]}"
        if as_root pacman -S --needed --noconfirm "${lts[@]}"; then
            # (limine: its pacman hooks add the entry; GRUB: the menu written again)
            if [ -f /boot/grub/grub.cfg ] && command -v grub-mkconfig >/dev/null; then backup_root /boot/grub/grub.cfg; as_root grub-mkconfig -o /boot/grub/grub.cfg || soft_fail "grub-mkconfig lỗi"; fi
        else soft_fail "Không cài được kernel LTS"; fi
    fi
    local hw; mapfile -t hw < <(hw_pkgs)
    if [ ${#hw[@]} -gt 0 ]; then as_root pacman -S --needed --noconfirm "${hw[@]}" || soft_fail "Không cài được: %1" "${hw[*]}"; fi
    progress 2 4 "paru (AUR helper)"
    command -v paru >/dev/null || as_root pacman -S --needed --noconfirm paru || return 1
    # Lotus: the source-built AUR package conflicts with fcitx5-lotus-bin (--noconfirm would refuse to swap)
    # (exact names: "pacman -Qq fcitx5-lotus" also answers fcitx5-lotus-bin, which provides that name)
    local old; old="$(pacman -Qq 2>/dev/null | grep -xE 'fcitx5-lotus(-openrc|-runit)?' || true)"
    # shellcheck disable=SC2086
    [ -n "$old" ] && as_root pacman -Rdd --noconfirm $old
    progress 3 4 "Gói lõi"
    local list unwanted
    mapfile -t list < <(pkgs core)
    pkg_install "${list[@]}" || return 1
    progress 4 4 "Gỡ gói thừa (yay, zsh, terminal khác)"
    mapfile -t unwanted < <(remove_picked)
    [ ${#unwanted[@]} -gt 0 ] || { info "Giữ nguyên yay, zsh và các terminal khác (không chọn gỡ)"; return 0; }
    # the user's login shell goes only after the login shell is fish (else the account can't log in
    # on a TTY): switch now (fish is in the core list); if that fails, keep that shell installed
    local cur; cur="$(getent passwd "$USER" | cut -d: -f7)"
    if [ -n "$cur" ] && printf '%s\n' "${unwanted[@]}" | grep -qx "$(basename "$cur")"; then
        if login_shell /usr/bin/fish; then info "Shell đăng nhập: fish (thay %1)" "$(basename "$cur")"
        else warn "Không đổi được shell đăng nhập — giữ lại %1" "$(basename "$cur")"; mapfile -t unwanted < <(printf '%s\n' "${unwanted[@]}" | grep -vx "$(basename "$cur")"); fi
    fi
    pkg_remove_present "${unwanted[@]}"
    # CachyOS's ~/.zshrc only sources cachyos-zsh-config, removed just above: moved aside (backup,
    # undone by --restore) so nothing points at a missing file; a .zshrc with anything else stays
    if printf '%s\n' "${unwanted[@]}" | grep -qx cachyos-zsh-config && [ -f "$HOME/.zshrc" ] \
        && ! grep -vE '^[[:space:]]*(#|$)' "$HOME/.zshrc" | grep -qv 'cachyos-zsh-config'; then
        backup "$HOME/.zshrc"
    fi
    return 0
}
