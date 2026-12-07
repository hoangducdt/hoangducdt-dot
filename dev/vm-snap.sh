#!/usr/bin/env bash
# vm-snap.sh <name> — inside the test VM (dev/vm-cachyos.sh): note the system's state into
# ~/snap-<name>/ to compare before / after an install, --restore, --uninstall (4.22):
#   packages, enabled units, the login shell, and a checksum of every file under /etc,
#   /usr/share/sddm, /usr/lib/hoangducdt, /usr/local (pacman's own databases left out).
#   diff -r ~/snap-before ~/snap-after
set -euo pipefail
out="$HOME/snap-${1:?name}"; rm -rf "$out"; mkdir -p "$out"
pacman -Qq > "$out/packages"
systemctl list-unit-files --state=enabled --no-legend | awk '{ print $1 }' | sort > "$out/units"
systemctl --user list-unit-files --state=enabled --no-legend 2>/dev/null | awk '{ print $1 }' | sort > "$out/user-units" || true
getent passwd "$USER" | cut -d: -f7 > "$out/login-shell"
sudo find /etc /usr/share/sddm /usr/lib/hoangducdt /usr/local -xdev \( -type f -o -type l \) \
    ! -path '/etc/pacman.d/gnupg/*' ! -name 'ld.so.cache' ! -path '/etc/ssh/ssh_host_*' \
    -exec sha1sum {} + 2>/dev/null | awk '{ print $2, $1 }' | sort > "$out/files" || true
echo "vm-snap: $out ($(wc -l < "$out/packages") packages, $(wc -l < "$out/files") files)"
