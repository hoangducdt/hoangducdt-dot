#!/usr/bin/env bash
# aur-review.sh — read and approve the AUR packages the install would build (4.20), on a TTY, before
# installing with AUR_REVIEW=yes (the graphical installer has no TTY to ask on).
#   install.sh --aur-review [<package>…]
#   (no package: every AUR package the installer's lists name — packages/*.txt, the modules' own,
#    the shell's packages/*.txt when its clone is there — that is not installed yet)
#   aur-review.sh --with-shell      (install.sh, before the first install: the shell not downloaded yet —
#                                    its lists read from a throwaway shallow clone of $SELL_REPO)
# Each package and the AUR packages it needs is fetched (paru -G: git only, nothing of it runs), its
# files listed and shown in $PAGER (PKGBUILD first; changes since the last approval as a diff), then
# asked: y = approved (its files' hash noted in $AUR_APPROVED: the build refuses anything else),
# n = not, q = stop. Nothing here needs or uses sudo.
set -uo pipefail
DOT="${DOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DOT
# shellcheck source=../lib/common.sh
. "$DOT/lib/common.sh"
REVIEWED="$(dirname "$AUR_APPROVED")/aur-reviewed"      # the approved files, for the next diff
SELL_DIR="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}"
read -r -a PAGER_CMD <<< "${PAGER:-less}"     # (the pager and its flags)
# What reaches the pager: control bytes made visible (ESC → ^[, NUL → ^@, CR → ^M, bytes past ASCII
# as M-…) — colours set by the file could hide a line (black on black), a CR could write over one,
# whatever pager and LESS=-R the user has (audit 5 R2#6)
show() { cat -v | "${PAGER_CMD[@]}"; }

WITH_SHELL=0
[ "${1:-}" = --with-shell ] && { WITH_SHELL=1; shift; }
# (the shell's lists before it is cloned: a throwaway shallow clone, removed at the end)
SELL_TMP=""
if [ $WITH_SHELL = 1 ] && [ ! -f "$SELL_DIR/packages/required.txt" ] && [ -n "${SELL_REPO:-}" ]; then
    SELL_TMP="$(mktemp -d)" && GIT_TERMINAL_PROMPT=0 git clone -q --depth 1 -- "$SELL_REPO" "$SELL_TMP/s" 2>/dev/null && SELL_DIR="$SELL_TMP/s"
fi
trap '[ -z "$SELL_TMP" ] || rm -rf -- "$SELL_TMP"' EXIT
# Every package name the installer's lists hold (the AUR ones are found below)
listed() {
    local f
    for f in "$DOT"/packages/*.txt; do
        case "$(basename "$f")" in remove.txt|base-reference.txt) continue ;; esac
        sed -e 's/#.*//' "$f" | awk 'NF { print $1 }'
    done
    # the modules' own (pkg_install name name…; a "$var" is not a name)
    sed -n 's/.*pkg_install \([a-z0-9@._+ -]*\).*/\1/p' "$DOT"/modules/*.sh | tr ' ' '\n' | grep -E '^[a-z0-9@_+][a-z0-9@._+-]*$'
    for f in "$SELL_DIR"/packages/required.txt "$SELL_DIR"/packages/optional.txt; do
        [ -f "$f" ] && sed -e 's/#.*//' "$f" | awk 'NF { print $1 }'
    done
    return 0
}
# not installed, not in the repos: built from the AUR
aur_only() { ! pacman -Qq -- "$1" >/dev/null 2>&1 && ! pacman -Sp --print-format %n -- "$1" >/dev/null 2>&1; }

declare -A SEEN=()
APPROVED=0 REFUSED=0
review() {
    local name="$1" w d h dep ans f
    [ -n "${SEEN[$name]+x}" ] && return 0; SEEN[$name]=1
    [[ "$name" =~ ^[a-zA-Z0-9@_+][a-zA-Z0-9@._+-]*$ ]] || { warn "AUR: tên gói lạ: %1" "$name"; return 0; }
    command -v paru >/dev/null || { warn "$(t "Cần paru để tải PKGBUILD: sudo pacman -S paru")"; exit 1; }
    w="$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/hoangducdt-aur-review.XXXXXX")" || exit 1
    ( cd "$w" && untrusted paru -G -- "$name" >/dev/null 2>&1 )
    d="$(find "$w" -mindepth 2 -maxdepth 2 -name .SRCINFO -printf '%h\n' | head -n1)"
    if [ -z "$d" ]; then warn "$(t "AUR: không tải được %1" "$name")"; rm -rf -- "$w"; return 0; fi
    h="$(aur_hash "$d")"
    if aur_approved "$name" "$h"; then
        info "$(t "%1: đã duyệt, không đổi" "$name")"
    else
        echo; info "$(t "Gói AUR: %1 — các tệp:" "$name")"
        (cd "$d" && find . -path ./.git -prune -o -type f -printf '  %P (%s B)\n' | sort)
        if [ -d "$REVIEWED/$name" ]; then
            t "Đã đổi từ lần duyệt trước — xem phần khác:"; echo
            # (--text: a file with a NUL byte shown as lines, never "Binary files differ")
            diff -ru --text --exclude=.git "$REVIEWED/$name" "$d" | show
        else
            # the PKGBUILD first, then every other file (.install scriptlets run as root) — one that
            # is not text too (a NUL byte: bash still sources it), with a warning
            { printf '==> PKGBUILD\n'; cat -- "$d/PKGBUILD"
              while IFS= read -r -d '' f; do
                  printf '\n==> %s\n' "$f"
                  if ! grep -Iq . "$d/$f" 2>/dev/null && [ -s "$d/$f" ]; then
                      printf '%s\n' "$(t "!!! Không phải tệp chữ (byte điều khiển hiện thành ^@, ^[…) — đọc kỹ; nghi ngờ thì đừng duyệt")"
                  fi
                  cat -- "$d/$f"
              done < <(cd "$d" && find . -path ./.git -prune -o -type f ! -name PKGBUILD ! -name .SRCINFO -printf '%P\0' | sort -z)
            } | show
        fi
        while :; do
            t "Duyệt %1? [y]es / [n]o / [v] xem lại / [q] dừng: " "$name"
            read -r ans < "${AUR_REVIEW_TTY:-/dev/tty}" || ans=q
            case "$ans" in
                y|Y|c|C)
                    mkdir -p "$(dirname "$AUR_APPROVED")"
                    { awk -F'\t' -v n="$name" '$1 != n' "$AUR_APPROVED" 2>/dev/null; printf '%s\t%s\n' "$name" "$h"; } > "$AUR_APPROVED.tmp" \
                        && mv -f -- "$AUR_APPROVED.tmp" "$AUR_APPROVED"
                    rm -rf -- "${REVIEWED:?}/$name"; mkdir -p "$REVIEWED" && cp -r -- "$d" "$REVIEWED/$name" && rm -rf -- "$REVIEWED/$name/.git"
                    APPROVED=$((APPROVED + 1)); break ;;
                n|N|k|K) REFUSED=$((REFUSED + 1)); rm -rf -- "$w"; return 0 ;;
                v|V) show < "$d/PKGBUILD" ;;
                q|Q) rm -rf -- "$w"; exit 1 ;;
            esac
        done
    fi
    # the AUR packages it needs: reviewed the same way (the repos' come signed)
    while IFS='|' read -r _ dep; do
        dep="${dep%%[<>=]*}"
        pacman -T -- "$dep" >/dev/null 2>&1 && continue
        pacman -Sp --print-format %n -- "$dep" >/dev/null 2>&1 && continue
        review "$dep"
    done < <(aur_deps "$d" "$name")
    rm -rf -- "$w"
}

[ -r "${AUR_REVIEW_TTY:-/dev/tty}" ] || { warn "$(t "Cần một terminal (TTY) để đọc và duyệt PKGBUILD.")"; exit 2; }
mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}"
if [ $# -gt 0 ]; then pkgs=("$@")
else
    mapfile -t pkgs < <(listed | sort -u | while read -r p; do aur_only "$p" && echo "$p"; done)
    [ ${#pkgs[@]} -gt 0 ] || { info "$(t "Không còn gói AUR nào cần build.")"; exit 0; }
    info "$(t "Gói AUR bộ cài sẽ build: %1" "${pkgs[*]}")"
fi
for p in "${pkgs[@]}"; do review "$p"; done
echo
info "$(t "Đã duyệt %1, không duyệt %2. Cài với AUR_REVIEW=yes (tuỳ chọn của phần Hệ thống lõi): gói chưa duyệt sẽ không được build." "$APPROVED" "$REFUSED")"
