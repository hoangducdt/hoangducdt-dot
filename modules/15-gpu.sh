# shellcheck shell=bash
# title: Driver GPU
# desc: Cài driver cho card đồ hoạ của máy (tự nhận diện).
# desc[en]: Installs the driver for this computer's graphics card (detected automatically).
# desc[zh]: 为本机显卡安装驱动（自动识别）。
# detail: Tự nhận diện card đồ hoạ NVIDIA / AMD / Intel và cài driver tương ứng (packages/nvidia.txt, amd.txt, intel.txt)
# title[en]: GPU driver
# detail[en]: Detects the NVIDIA / AMD / Intel graphics card and installs its driver (packages/nvidia.txt, amd.txt, intel.txt)
# title[zh]: 显卡驱动
# detail[zh]: 自动识别 NVIDIA / AMD / Intel 显卡并安装相应驱动（packages/nvidia.txt、amd.txt、intel.txt）
# default: on
# group: Hệ thống
# option: GPU | choice:auto,nvidia,amd,intel,none | auto | Card đồ hoạ
# label[en]: GPU | Graphics card
# label[zh]: GPU | 显卡
# hint: GPU | Driver nào được cài. Tự động = theo mọi card máy đang có (laptop: cả card tích hợp lẫn card rời); chỉ chọn tay khi nhận sai.
# hint[en]: GPU | Which drivers get installed. Automatic = for every card in this computer (a laptop: integrated and discrete); pick by hand only on a wrong guess.
# hint[zh]: GPU | 安装哪些驱动。自动 = 按本机所有显卡（笔记本：集显和独显）；仅在识别错误时手动选择。
# NVIDIA: the kernel driver first — nvidia-utils alone blacklists nouveau and leaves no driver at all.
# On CachyOS chwd picks the right one for the card (open modules for Turing+, the 580xx branch for
# older cards). Then the userspace of the branch that is installed (nvidia-580xx-* has its own names).
# Only the NVIDIA card's profile (`chwd -a` would set up every device class chwd has a profile for):
# the highest priority one listed for a display controller (class 03xx) of vendor 10de, not "fallback".
nvidia_chwd_profile() {
    chwd --list 2>/dev/null | awk '
        /^>/ { nv = ($0 ~ /\(03[0-9a-fA-F]*:10de:/) ; next }
        nv && /│/ { gsub(/[│┆]/, " "); if ($2 ~ /^[0-9]+$/ && $1 != "fallback" && (p == "" || $2 + 0 > best)) { best = $2 + 0; p = $1 } }
        END { if (p != "") print p }'
}
nvidia_pkgs() {
    local inst prov b="" prof
    inst="$(pacman -Qq 2>/dev/null)"
    if ! grep -qE '^(linux[a-z0-9-]*-nvidia(-open)?(-[0-9]+xx)?|nvidia(-[0-9]+xx)?(-open)?(-dkms)?)$' <<< "$inst"; then
        if command -v chwd >/dev/null; then
            prof="$(nvidia_chwd_profile)"
            [ -n "$prof" ] || { warn "chwd không có profile driver cho card NVIDIA này (chwd --list) — cài nvidia-open-dkms hoặc nvidia-580xx-dkms rồi chạy lại"; return 1; }
            info "Cài driver NVIDIA hợp với card (chwd: %1)" "$prof" >&2
            as_root chwd -i "$prof" >&2 || { warn "chwd không cài được driver NVIDIA (%1)" "$prof"; return 1; }
        elif dry; then
            echo "[dry-run] cần kernel module NVIDIA (chưa có chwd): nvidia-open-dkms hoặc nvidia-580xx-dkms" >&2
        else
            warn "Chưa có kernel module NVIDIA — cài nvidia-open-dkms (card RTX/GTX 16 trở lên) hoặc nvidia-580xx-dkms (card cũ hơn) rồi chạy lại"
            return 1
        fi
    fi
    prov="$(pacman -Qq nvidia-utils 2>/dev/null | head -n1)"
    [[ "$prov" =~ ^nvidia-(.+)-utils$ ]] && b="-${BASH_REMATCH[1]}"
    pkgs nvidia | sed -E "s/^(lib32-)?nvidia-utils\$/\1nvidia${b}-utils/; s/^(lib32-)?opencl-nvidia\$/\1opencl-nvidia${b}/; s/^nvidia-settings\$/nvidia${b}-settings/"
}

# Wayland compositors on NVIDIA keep a big free-buffer pool (hundreds of MB of VRAM each): the
# driver's own profile to limit it, for niri and the shell.
# Only for what the driver's own profiles don't cover yet (nvidia-utils lists niri itself, with the
# same setting): nvidia_vram_procs <our file> <profile files…> → the process names left.
nvidia_vram_procs() {
    local ours="$1" p f hit; shift
    for p in niri qs quickshell; do
        hit=0
        for f in "$@"; do
            [ "$f" = "$ours" ] && continue
            grep -qsE "\"matches\"[[:space:]]*:[[:space:]]*\"$p\"" "$f" && { hit=1; break; }
        done
        [ $hit = 1 ] || echo "$p"
    done
}
nvidia_vram_profile() {
    local d=/etc/nvidia/nvidia-application-profiles-rc.d
    local f="$d/50-limit-free-buffer-pool-in-wayland-compositors.json"
    local rule='{"pattern":{"feature":"procname","matches":"%s"},"profile":"Limit Free Buffer Pool On Wayland Compositors"}'
    local procs rules
    mapfile -t procs < <(nvidia_vram_procs "$f" "$d"/* /usr/share/nvidia/nvidia-application-profiles-*rc)
    [ ${#procs[@]} -gt 0 ] || return 0
    rules="$(printf "$rule," "${procs[@]}")"
    printf '{"rules":[%s],"profiles":[{"name":"Limit Free Buffer Pool On Wayland Compositors","settings":[{"key":"GLVidHeapReuseRatio","value":0}]}]}\n' "${rules%,}" \
        | root_write "$f" || warn "Không ghi được %1" "$f"
}

# NVIDIA's kernel side, the same on every bootloader (5.6 B5): module options in modprobe.d rather
# than kernel parameters (limine / GRUB / systemd-boot each keep them elsewhere) — the display
# driver on (modeset, its framebuffer for the console), the video memory kept over suspend; and
# the services that save / restore it around suspend and hibernate (without them a resumed
# desktop can come back black or garbled). Recent drivers already default to the first two.
nvidia_boot() {
    printf '# hoangducdt-dot (modules/15-gpu.sh)\noptions nvidia_drm modeset=1 fbdev=1\noptions nvidia NVreg_PreserveVideoMemoryAllocations=1\n' \
        | root_write /etc/modprobe.d/zz-hoangducdt-nvidia.conf || soft_fail "Không ghi được /etc/modprobe.d/zz-hoangducdt-nvidia.conf"
    local u
    for u in nvidia-suspend nvidia-resume nvidia-hibernate; do
        systemctl is-enabled "$u.service" >/dev/null 2>&1 || svc_enable "$u.service" || soft_fail "Không bật được %1" "$u"
    done
}

main() {
    local g="${GPU:-auto}" v list=() vs=() extra
    if [ "$g" = auto ]; then mapfile -t vs < <(gpu_vendors); else vs=("$g"); fi
    local ok=()
    for v in "${vs[@]}"; do case "$v" in nvidia|amd|intel) ok+=("$v") ;; esac; done
    [ ${#ok[@]} -gt 0 ] || { info "Không nhận ra GPU — bỏ qua driver."; return 0; }
    info "GPU: %1" "${ok[*]}"
    for v in "${ok[@]}"; do
        if [ "$v" = nvidia ]; then extra="$(nvidia_pkgs)" || return 1; mapfile -t -O "${#list[@]}" list <<< "$extra"
        else mapfile -t -O "${#list[@]}" list < <(pkgs "$v"); fi
    done
    # integrated + NVIDIA: prime-run to start a program on the discrete card
    [ ${#ok[@]} -gt 1 ] && [[ " ${ok[*]} " == *" nvidia "* ]] && list+=(nvidia-prime)
    mapfile -t list < <(printf '%s\n' "${list[@]}" | awk 'NF && !seen[$0]++')
    pkg_install "${list[@]}" || return 1
    [[ " ${ok[*]} " == *" nvidia "* ]] && { nvidia_vram_profile; nvidia_boot; }
    return 0
}
