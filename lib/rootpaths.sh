# shellcheck shell=bash
# The system paths the modules write (root_write / root_append / backup_root / root_dir_note) — the
# only ones scripts/restore.sh puts back or removes with sudo: manifest.tsv is a file of the user's,
# a "root" line naming /etc/passwd or a sudoers file must not reach sudo (audit 4 R2#6).
# tests/restore-state.test.js checks every literal path in modules/ is accepted here.
root_path_ok() {
    local p="$1"
    case "$p" in /*) ;; *) return 1 ;; esac
    [[ "$p" =~ (^|/)\.\.?(/|$) || "$p" == *//* ]] && return 1
    case "$p" in
        /boot/grub/grub.cfg | /etc/fstab | /etc/locale.conf | /etc/locale.gen | /etc/localtime | /etc/vconsole.conf \
        | /etc/pacman.conf | /etc/pacman.d/mirrorlist | /etc/pacman.d/cachyos-mirrorlist \
        | /etc/X11/xorg.conf.d/00-keyboard.conf | /etc/systemd/zram-generator.conf | /etc/systemd/network/10-lan.link \
        | /etc/sddm.conf.d/*.conf | /etc/modprobe.d/zz-hoangducdt-* | /etc/modules-load.d/hoangducdt-* | /etc/systemd/logind.conf.d/zz-hoangducdt-* \
        | /etc/systemd/resolved.conf.d/zz-hoangducdt-* | /etc/systemd/system/ollama.service.d/override.conf \
        | /etc/systemd/system/hoangducdt-* | /etc/systemd/system/sddm.service.d/hoangducdt-* \
        | /etc/pacman.d/hooks/hoangducdt-* | /usr/local/lib/hoangducdt-dot/* | /usr/lib/hoangducdt/sddm-install \
        | /etc/NetworkManager/system-connections/* | /etc/NetworkManager/conf.d/zz-hoangducdt-* | /etc/profile.d/hoangducdt-*) return 0 ;;
    esac
    return 1
}

# root's record of the system files a run saved, "sha256<TAB>mode<TAB>path" a line: written by
# lib/common.sh backup_root, checked by scripts/restore.sh before a saved copy (a file of the user's)
# goes back (audit 5 R2#2). $1: the run (default: that of $BACKUP). DOT_ROOT_LEDGER: tests only.
root_ledger() { printf '%s/%s.sums' "${DOT_ROOT_LEDGER:-/var/lib/hoangducdt-dot/backups}" "${1:-${BACKUP##*/}}"; }
