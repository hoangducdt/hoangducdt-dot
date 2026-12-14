#!/usr/bin/env bash
# aur-review.sh — read and approve the AUR packages the install would build (4.20), on a TTY, before
# installing with AUR_REVIEW=yes (the graphical installer: the same steps on its summary page, --gui-* below).
#   install.sh --aur-review [<package>…]
#   (no package: every AUR package the installer's lists name — packages/*.txt, the modules' own,
#    the shell's packages/*.txt when its clone is there — that is not installed yet)
#   aur-review.sh --with-shell      (install.sh, before the first install: the shell not downloaded yet —
#                                    its lists read from a throwaway shallow clone of $SELL_REPO)
# Each package and the AUR packages it needs is fetched (paru -G: git only, nothing of it runs), its
# files listed and shown in $PAGER (PKGBUILD first; changes since the last approval as a diff), then
# asked: y = approved (its files' hash noted in $AUR_APPROVED: the build refuses anything else),
# n = not, q = stop. Nothing here needs or uses sudo.
# The graphical installer reads them on its summary page (4.29) — the same steps, no TTY (--gui-list and
# --gui-fetch say where they are on stderr, for the window: "@step<TAB>shell", "@step<TAB>check<TAB>n<TAB>
# total<TAB>package", "@step<TAB>fetch<TAB>package", "@step<TAB>got<TAB>package<TAB>state"):
#   aur-review.sh --gui-list <id,id…> [--set KEY=VALUE…]   the AUR packages the parts picked would
#                                    build (not installed, not in the repos), one per line
#   aur-review.sh --gui-fetch <base> <package>…   fetched into a new <base>/fetch.XXXXXX (older ones
#                                    removed), the AUR packages they need too: "name<TAB>hash<TAB>
#                                    approved|changed|new|failed<TAB>folder" lines
#   aur-review.sh --gui-show <package> <folder>   what the TTY review shows (files, then the diff
#                                    since the last approval or every file), control bytes visible
#   aur-review.sh --gui-approve <package> <hash> <folder>   approved — only if the folder still
#                                    hashes to what was shown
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

# (the shell's lists before it is cloned: a throwaway shallow clone, removed at the end)
SELL_TMP=""
sell_lists() {
    if [ ! -f "$SELL_DIR/packages/required.txt" ] && [ -n "${SELL_REPO:-}" ] && [ -z "$SELL_TMP" ]; then
        SELL_TMP="$(mktemp -d)" && GIT_TERMINAL_PROMPT=0 git clone -q --depth 1 -- "$SELL_REPO" "$SELL_TMP/s" 2>/dev/null && SELL_DIR="$SELL_TMP/s"
    fi
}
trap '[ -z "$SELL_TMP" ] || rm -rf -- "${SELL_TMP:?}"' EXIT
[ "${1:-}" = --with-shell ] && { shift; sell_lists; }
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
valid_name() { [[ "$1" =~ ^[a-zA-Z0-9@_+][a-zA-Z0-9@._+-]*$ ]]; }
# The package names one module would install, read from its file (nothing of it runs): its literal
# pkg_install names; its "packages:<group>" options → the programs picked ($PICK[KEY], else the
# option's default); every other list it names (packages/<group>.txt, pkgs <group>) → all of it
# (a list chosen at run time — gpu's maker — is named in its file: all of them; the repos' drop out after)
declare -A PICK=()
module_pkgs() {
    local f="$1" key kind def g
    local -A own=()
    sed -n 's/.*pkg_install \([a-z0-9@._+ -]*\).*/\1/p' "$f" | tr ' ' '\n' | grep -E '^[a-z0-9@_+][a-z0-9@._+-]*$'
    while IFS='|' read -r key kind def; do
        g="${kind#packages:}"
        [ -f "$DOT/packages/$g.txt" ] || continue
        own[$g]=1
        case "$def" in \$*) def=all ;; esac
        picked "$g" "${PICK[$key]-$def}"
    done < <(sed -n 's/^# option: *\([A-Z0-9_]*\) *| *\(packages:[a-z0-9-]*\) *| *\([^|]*[^| ]\) *|.*/\1|\2|\3/p' "$f")
    while IFS= read -r g; do
        case "$g" in remove|base-reference) continue ;; esac
        [ -f "$DOT/packages/$g.txt" ] && [ -z "${own[$g]+x}" ] && pkgs "$g"
    done < <(grep -oE '(pkgs |packages/)[a-z0-9-]+|\b[a-z0-9-]+\.txt\b' "$f" | sed -E 's/^(pkgs |packages\/)//; s/\.txt$//' | sort -u)
    return 0
}
gui_step() { local IFS=$'\t'; printf '@step\t%s\n' "$*" >&2; }
# --gui-list: the AUR packages the parts picked would build. The shell part: its own lists too (a
# throwaway clone before it is downloaded), quickshell-git when QS_BUILD=git picks it
gui_list() {
    local mods="$1" id f l cand missing n=0
    shift
    while [ $# -gt 0 ]; do
        case "$1" in --set) [ $# -ge 2 ] || break; PICK[${2%%=*}]="${2#*=}"; shift 2 ;; *) shift ;; esac
    done
    # (here, not in the loop's subshell: the exit trap removes the clone)
    [[ ",$mods," == *,sell,* ]] && { gui_step shell; sell_lists; }
    mapfile -t cand < <(for id in ${mods//,/ }; do
        [[ "$id" =~ ^[a-z0-9-]+$ ]] || continue
        for f in "$DOT"/modules/[0-9]*-"$id".sh; do
            [ -f "$f" ] || continue
            module_pkgs "$f"
            [ "$id" = sell ] || continue
            for l in "$SELL_DIR"/packages/required.txt "$SELL_DIR"/packages/optional.txt; do
                [ -f "$l" ] && sed -e 's/#.*//' "$l" | awk 'NF { print $1 }'
            done
            [ "${PICK[QS_BUILD]:-}" = git ] && echo quickshell-git
        done
    done | sort -u | while read -r l; do valid_name "$l" && echo "$l"; done)
    [ ${#cand[@]} -gt 0 ] || return 0
    # (the ones installed dropped in one pacman call: ~1 s, not one call per package)
    mapfile -t missing < <(pacman -T -- "${cand[@]}" 2>/dev/null)
    for l in "${missing[@]}"; do
        n=$((n + 1)); gui_step check "$n" "${#missing[@]}" "$l"
        aur_only "$l" && echo "$l"
    done
    return 0
}
# one package fetched into a new folder under $1 (paru -G: git only, nothing of it runs) → its folder
fetch() {
    local w d
    w="$(mktemp -d "$1/$2.XXXXXX")" || return 1
    ( cd "$w" && untrusted paru -G -- "$2" >/dev/null 2>&1 )
    d="$(find "$w" -mindepth 2 -maxdepth 2 -name .SRCINFO -printf '%h\n' | head -n1)"
    [ -n "$d" ] || { rm -rf -- "${w:?}"; return 1; }
    printf '%s\n' "$d"
}
# the AUR packages a fetched one needs (the repos' come signed)
aur_needs() {
    local dep
    while IFS='|' read -r _ dep; do
        dep="${dep%%[<>=]*}"
        pacman -T -- "$dep" >/dev/null 2>&1 && continue
        pacman -Sp --print-format %n -- "$dep" >/dev/null 2>&1 && continue
        printf '%s\n' "$dep"
    done < <(aur_deps "$1" "$2")
}
# its files, then what to read: the diff since the last approval, else every file (the PKGBUILD
# first; one that is not text too — bash still sources it — with a warning). Raw: show() and
# --gui-show make the control bytes visible
file_list() { (cd "$1" && find . -path ./.git -prune -o -type f -printf '  %P (%s B)\n' | sort); }
review_body() {
    local name="$1" d="$2" f
    # (nothing changed — read again in the window: every file, not an empty diff)
    if [ -d "$REVIEWED/$name" ] && ! diff -rq --exclude=.git "$REVIEWED/$name" "$d" >/dev/null 2>&1; then
        t "Đã đổi từ lần duyệt trước — xem phần khác:"; echo
        # (--text: a file with a NUL byte shown as lines, never "Binary files differ")
        diff -ru --text --exclude=.git "$REVIEWED/$name" "$d"
    else
        printf '==> PKGBUILD\n'; cat -- "$d/PKGBUILD"
        while IFS= read -r -d '' f; do
            printf '\n==> %s\n' "$f"
            if ! grep -Iq . "$d/$f" 2>/dev/null && [ -s "$d/$f" ]; then
                printf '%s\n' "$(t "!!! Không phải tệp chữ (byte điều khiển hiện thành ^@, ^[…) — đọc kỹ; nghi ngờ thì đừng duyệt")"
            fi
            cat -- "$d/$f"
        done < <(cd "$d" && find . -path ./.git -prune -o -type f ! -name PKGBUILD ! -name .SRCINFO -printf '%P\0' | sort -z)
    fi
    return 0
}
# --gui-show's text for the window: UTF-8 kept readable (a contributor's name, not M-C-), but every
# control byte as ^X (ESC → ^[, CR → ^M, NUL → ^@), and the invisible or direction-changing characters
# that could hide a line (C1, zero-width, bidi overrides/isolates, BOM) as <U+XXXX>; bytes that are
# not UTF-8 as U+FFFD (perl: git needs it, so it is there)
gui_visible() {
    perl -MEncode -CO -ne '$_ = decode("UTF-8", $_, Encode::FB_DEFAULT);
        s/([\x00-\x08\x0B-\x1F\x7F])/"^" . chr(ord($1) ^ 64)/ge;
        s/([\x{80}-\x{9F}\x{AD}\x{200B}-\x{200F}\x{2028}-\x{202E}\x{2060}-\x{2069}\x{FEFF}])/sprintf("<U+%04X>", ord $1)/ge;
        print'
}
# approved: the files' hash noted (the build refuses anything else), the files kept for the next diff
approve() {
    local name="$1" h="$2" d="$3"
    mkdir -p "$(dirname "$AUR_APPROVED")"
    { awk -F'\t' -v n="$name" '$1 != n' "$AUR_APPROVED" 2>/dev/null; printf '%s\t%s\n' "$name" "$h"; } > "$AUR_APPROVED.tmp" \
        && mv -f -- "$AUR_APPROVED.tmp" "$AUR_APPROVED"
    rm -rf -- "${REVIEWED:?}/${name:?}"; mkdir -p "$REVIEWED" && cp -R -- "$d" "$REVIEWED/$name" && rm -rf -- "${REVIEWED:?}/${name:?}/.git"
}
# --gui-fetch: each package and the AUR packages it needs, once
declare -A GSEEN=()
gui_fetch_one() {
    local base="$1" name="$2" d h st dep
    [ -n "${GSEEN[$name]+x}" ] && return 0; GSEEN[$name]=1
    valid_name "$name" || return 0
    gui_step fetch "$name"
    d="$(fetch "$base" "$name")" || { gui_step got "$name" failed; printf '%s\t\tfailed\t\n' "$name"; return 0; }
    h="$(aur_hash "$d")"
    if aur_approved "$name" "$h"; then st=approved; elif [ -d "$REVIEWED/$name" ]; then st=changed; else st=new; fi
    gui_step got "$name" "$st"
    printf '%s\t%s\t%s\t%s\n' "$name" "$h" "$st" "$d"
    while IFS= read -r dep; do gui_fetch_one "$base" "$dep"; done < <(aur_needs "$d" "$name")
}
case "${1:-}" in
    --gui-list) shift; gui_list "${1:-}" "${@:2}"; exit 0 ;;
    --gui-fetch)
        base="${2:?}"; shift 2
        command -v paru >/dev/null || { warn "$(t "Cần paru để tải PKGBUILD: sudo pacman -S paru")"; exit 1; }
        mkdir -p -- "$base" && rm -rf -- "${base:?}"/fetch.* && f="$(mktemp -d "$base/fetch.XXXXXX")" || exit 1
        for p in "$@"; do gui_fetch_one "$f" "$p"; done
        exit 0 ;;
    --gui-show)
        valid_name "${2:-}" && [ -f "${3:-}/.SRCINFO" ] || exit 2
        { file_list "$3"; echo; review_body "$2" "$3"; } | gui_visible; exit 0 ;;
    --gui-approve)
        valid_name "${2:-}" && [ -f "${4:-}/.SRCINFO" ] || exit 2
        # (what is approved is what was shown: the folder still hashes to it)
        [ "$(aur_hash "$4")" = "${3:-}" ] || { warn "$(t "AUR: %1 — tệp đã đổi từ lúc hiện, chưa duyệt" "$2")"; exit 1; }
        approve "$2" "$3" "$4"; exit 0 ;;
esac

declare -A SEEN=()
APPROVED=0 REFUSED=0
review() {
    local name="$1" w d h dep ans
    [ -n "${SEEN[$name]+x}" ] && return 0; SEEN[$name]=1
    valid_name "$name" || { warn "AUR: tên gói lạ: %1" "$name"; return 0; }
    command -v paru >/dev/null || { warn "$(t "Cần paru để tải PKGBUILD: sudo pacman -S paru")"; exit 1; }
    w="$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/hoangducdt-aur-review.XXXXXX")" || exit 1
    if ! d="$(fetch "$w" "$name")"; then warn "$(t "AUR: không tải được %1" "$name")"; rm -rf -- "${w:?}"; return 0; fi
    h="$(aur_hash "$d")"
    if aur_approved "$name" "$h"; then
        info "$(t "%1: đã duyệt, không đổi" "$name")"
    else
        echo; info "$(t "Gói AUR: %1 — các tệp:" "$name")"
        file_list "$d"
        review_body "$name" "$d" | show
        while :; do
            t "Duyệt %1? [y]es / [n]o / [v] xem lại / [q] dừng: " "$name"
            read -r ans < "${AUR_REVIEW_TTY:-/dev/tty}" || ans=q
            case "$ans" in
                y|Y|c|C) approve "$name" "$h" "$d"; APPROVED=$((APPROVED + 1)); break ;;
                n|N|k|K) REFUSED=$((REFUSED + 1)); rm -rf -- "${w:?}"; return 0 ;;
                v|V) show < "$d/PKGBUILD" ;;
                q|Q) rm -rf -- "${w:?}"; exit 1 ;;
            esac
        done
    fi
    while IFS= read -r dep; do review "$dep"; done < <(aur_needs "$d" "$name")
    rm -rf -- "${w:?}"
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
