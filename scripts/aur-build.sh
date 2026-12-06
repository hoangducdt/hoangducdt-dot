#!/usr/bin/env bash
# aur-build.sh <package>… — build and install AUR packages the installer's way (lib/common.sh
# aur_build: the PKGBUILD never runs beside the sudo ticket — 4.15; AUR_REVIEW honoured — 4.20).
# The shell's own installer uses it under this one (modules/20-sell.sh: SELL_AUR_CMD), so no AUR
# package of the install is built by `paru -S` next to the ticket.
set -uo pipefail
DOT="${DOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DOT
# shellcheck source=../lib/common.sh
. "$DOT/lib/common.sh"
rc=0
for p in "$@"; do aur_build "$p" || rc=1; done
exit $rc
