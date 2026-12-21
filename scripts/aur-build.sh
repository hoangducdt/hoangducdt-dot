#!/usr/bin/env bash
set -uo pipefail
DOT="${DOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DOT
# shellcheck source=../lib/common.sh
. "$DOT/lib/common.sh"
rc=0
for p in "$@"; do aur_build "$p" || rc=1; done
exit $rc
