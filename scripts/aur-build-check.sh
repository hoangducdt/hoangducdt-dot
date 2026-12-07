#!/usr/bin/env bash
# aur-build-check.sh [aur-package] — 4.15 checked for real, on an installed machine, as the user:
#   1. sudo once (the installer's ticket), then a test PKGBUILD whose build() runs `sudo -n true`,
#      built the way aur_build builds (untrusted makepkg): it must be DENIED while the ticket is
#      valid in this shell (checked first, so the test means something);
#   2. AUR_REBUILD=1 aur_build <package> (default nautilus-open-any-terminal, small): fetched, built
#      off the ticket, installed with pacman -U by this shell.
# Run it in a terminal: ~/dotfiles/scripts/aur-build-check.sh   (it asks the sudo password once)
set -uo pipefail
DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib/common.sh
. "$DOT/lib/common.sh"
pkg="${1:-nautilus-open-any-terminal}"
[ "$(id -u)" -ne 0 ] || { echo "as the user, not root" >&2; exit 2; }
sudo -v || exit 1
if sudo -n true 2>/dev/null; then echo "sudo ticket: valid in this shell"; else echo "no sudo ticket" >&2; exit 1; fi

probe="$(mktemp -d)"; trap 'rm -rf "$probe"' EXIT
cat > "$probe/PKGBUILD" <<'P'
pkgname=hoangducdt-sudo-probe
pkgver=1
pkgrel=1
arch=(any)
build() { if sudo -n true 2>/dev/null; then echo GRANTED; else echo DENIED; fi > "$startdir/result"; }
package() { :; }
P
( cd "$probe" && untrusted makepkg --noconfirm --nodeps >/dev/null 2>&1 )
r="$(cat "$probe/result" 2>/dev/null)"
echo "a PKGBUILD's build() asking sudo -n: ${r:-no answer}"
[ "$r" = DENIED ] || { echo "FAIL: the build could use the installer's sudo ticket" >&2; exit 1; }

before="$(pacman -Q "$pkg" 2>/dev/null || echo "not installed")"
AUR_REBUILD=1 aur_build "$pkg" || { echo "FAIL: aur_build $pkg" >&2; exit 1; }
echo "$pkg: $(pacman -Q "$pkg") (before: $before) — $(LC_ALL=C pacman -Qi "$pkg" | sed -n 's/^Install Date *: //p')"
echo OK
