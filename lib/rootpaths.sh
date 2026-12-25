# shellcheck shell=bash
root_path_ok() {
    local p="$1"
    case "$p" in /*) ;; *) return 1 ;; esac
    [[ "$p" =~ (^|/)\.\.?(/|$) || "$p" == *//* ]] && return 1
    case "$p" in
        /boot/grub/grub.cfg | /etc/fstab | /etc/updatedb.conf | /etc/locale.conf | /etc/locale.gen | /etc/localtime | /etc/vconsole.conf \
        | /etc/pacman.conf | /etc/pacman.d/mirrorlist | /etc/pacman.d/cachyos-mirrorlist \
        | /etc/X11/xorg.conf.d/00-keyboard.conf | /etc/systemd/zram-generator.conf | /etc/systemd/network/10-lan.link \
        | /etc/sddm.conf.d/*.conf | /etc/modprobe.d/zz-hoangducdt-* | /etc/modules-load.d/hoangducdt-* | /etc/systemd/logind.conf.d/zz-hoangducdt-* \
        | /etc/systemd/resolved.conf.d/zz-hoangducdt-* | /etc/systemd/system/ollama.service.d/override.conf \
        | /etc/systemd/system/var-lib-docker.mount | /etc/systemd/system/var-lib-containerd.mount \
        | /etc/systemd/system/docker.service.d/zz-hoangducdt-data.conf | /etc/systemd/system/containerd.service.d/zz-hoangducdt-data.conf \
        | /etc/systemd/system/hoangducdt-* | /etc/systemd/system/sddm.service.d/hoangducdt-* \
        | /etc/nvidia/nvidia-application-profiles-rc.d/50-limit-free-buffer-pool-in-wayland-compositors.json \
        | /etc/pacman.d/hooks/hoangducdt-* | /usr/local/lib/hoangducdt-dot/* | /usr/lib/hoangducdt/sddm-install \
        | /etc/NetworkManager/system-connections/* | /etc/NetworkManager/conf.d/zz-hoangducdt-* | /etc/profile.d/hoangducdt-*) return 0 ;;
    esac
    return 1
}

root_ledger() { printf '%s/%s.sums' "${DOT_ROOT_LEDGER:-/var/lib/hoangducdt-dot/backups}" "${1:-${BACKUP##*/}}"; }
