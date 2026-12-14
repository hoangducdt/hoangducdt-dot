#!/usr/bin/env bash
# Rebuild the quickshell package on the Qt installed now (see scripts/quickshell-qt-check.sh): Arch's
# packaging of the version installed (its tag, never HEAD), built with makepkg (never as root), then
# installed with pacman -U. quickshell-git installed (QS_BUILD=git): the AUR package again, by
# scripts/aur-build.sh, as the user only.
#   rebuild-quickshell.sh [--build-only] [--keep <dir>]        as the user (sudo for pacman)
#   rebuild-quickshell.sh --auto                               as root: the service the Qt pacman hook
#       starts (modules/20-sell.sh) — does nothing when quickshell already matches Qt, else builds and
#       installs. Nobody is asked to build after a Qt update. Root uses nothing a login account can
#       change (audit 4 R2#1): git / makepkg run as a uid of its own (else nobody) in a fresh HOME inside a folder only root
#       lists; pacman gets only dependency names checked here (after --), and a package checked
#       before it is installed (quickshell, no scriptlet, only quickshell's own files under usr/ —
#       no hook, unit, polkit rule… — nothing setuid).
#       (--user <name>, from older units, is ignored.)
# Every pacman call waits for pacman's lock (the hook's transaction, the installer, the user); the
# build deps it installed are removed again. The repo's own rebuild replaces it at a later -Syu.
set -euo pipefail
# pkgrel for the rebuild: just above the installed one when that is the same version (1 -> 1.1,
# 1.1 -> 1.2: makepkg takes only integer[.integer]), else the PKGBUILD's
#   pkg_rel_above <installed ver-rel> <PKGBUILD pkgrel>
pkg_rel_above() {
    local inst="$1" own="$2" ver rel
    ver="$(sed -n 's/^pkgver=//p' PKGBUILD 2>/dev/null || true)"
    if [ -n "$inst" ] && [ "${inst%-*}" = "${ver:-${inst%-*}}" ]; then
        rel="${inst##*-}"
        case "$rel" in
            *[!0-9.]* | .* | *. | *.*.*) ;;
            *.*) echo "${rel%.*}.$(( 10#${rel#*.} + 1 ))"; return ;;
            ?*) echo "$rel.1"; return ;;
        esac
    fi
    echo "$own"
}
[ "${1:-}" = --rel-above ] && { pkg_rel_above "$2" "$3"; exit 0; }   # (tests)
# How many compile jobs: ~1 GiB each within 60 % of the RAM (the unit's MemoryHigh), at least one,
# never more than the cores — ninja on every core peaked at 10.1 GB (16 threads), and an 8 GB machine
# went into swap (audit 5 R3#5). $1 MemTotal in kB, $2 cores (default: this machine's)
build_jobs() {
    local kb="${1:-$(awk '/^MemTotal:/ { print $2 }' /proc/meminfo 2>/dev/null)}" n="${2:-$(nproc 2>/dev/null || echo 1)}" j
    j=$(( ${kb:-0} * 6 / 10 / 1048576 ))
    [ "$j" -ge 1 ] || j=1
    [ "$j" -le "$n" ] || j="$n"
    echo "$j"
}
[ "${1:-}" = --jobs ] && { build_jobs "$2" "$3"; exit 0; }   # (tests)
# Upstream's archive server down (HTTP 500 on a clean install, 2026-12-07): the sources from its GitHub
# mirror instead, at the commit pinned here for that version — the PKGBUILD's sha256 is for upstream's
# own archive, so a mirror is only trusted at a commit written down in this repo. A new quickshell
# version: add its line (git ls-remote https://github.com/quickshell-mirror/quickshell.git 'refs/tags/v<ver>^{}')
mirror_commit() {
    case "$1" in
        0.3.2) echo 4f508be500dea6e5732cc3d50382a0048b17e7b1 ;;
    esac
}
[ "${1:-}" = --mirror-commit ] && { mirror_commit "$2"; exit 0; }   # (tests)
# quickshell-git (QS_BUILD=git): built again from the AUR the installer's way (scripts/aur-build.sh:
# AUR_REVIEW honoured) — as the user, never by the root service: an AUR PKGBUILD doesn't run unattended
if [ "$(pacman -Qq quickshell-git 2>/dev/null)" = quickshell-git ]; then
    case " $* " in
        *" --auto "*) echo "quickshell-git: not rebuilt by the service (AUR) — run scripts/rebuild-quickshell.sh as the user"; exit 0 ;;
        *" --build-only "* | *" --keep "*) echo "quickshell-git: --build-only / --keep are for the repo package" >&2; exit 2 ;;
    esac
    [ "$(id -u)" -ne 0 ] || { echo "quickshell-git: run it as the user (makepkg refuses root)" >&2; exit 1; }
    AUR_REBUILD=1 exec bash "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/aur-build.sh" quickshell-git
fi
only=0 keep="" auto=0
while [ $# -gt 0 ]; do case "$1" in
    --build-only) only=1 ;; --keep) keep="${2:?}"; shift ;; --auto) auto=1 ;; --user) shift ;;
    *) echo "?: $1" >&2; exit 2 ;; esac; shift; done
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
url="${QS_PKG_REPO:-https://gitlab.archlinux.org/archlinux/packaging/packages/quickshell.git}"
lock="${QS_PACMAN_LOCK:-/var/lib/pacman/db.lck}" poll="${QS_LOCK_POLL:-2}"
isroot=0; [ "$(id -u)" -ne 0 ] || isroot=1
if [ $isroot = 1 ]; then
    # a uid of its own, not nobody's: other daemons run as nobody and could read the build folder's
    # name in /proc/<pid>/cwd, then swap the package before root copies it (audit 7 R2#L4). Picked in
    # systemd's dynamic range, with no account, no group and no process; nobody only if none is free
    nb_u=""
    for _ in $(seq 1 64); do
        u=$((61184 + RANDOM % 4336))
        getent passwd "$u" >/dev/null || getent group "$u" >/dev/null || pgrep -U "$u" >/dev/null 2>&1 || { nb_u=$u; break; }
    done
    if [ -n "$nb_u" ]; then nb_g=$nb_u
    else nb_u="$(id -u nobody)" nb_g="$(id -g nobody)"; echo "No free uid in 61184-65519: building as nobody" >&2; fi
    as_user() { setpriv --reuid="$nb_u" --regid="$nb_g" --clear-groups -- env -i HOME="$d/home" PATH="$PATH" LANG=C "$@"; }
    priv() { "$@"; }
else
    as_user() { "$@"; }
    priv() { sudo "$@"; }
fi
# pacman once its lock is free (300 polls at most: 10 min), again while someone else holds it
pac() {
    local n=0
    while :; do
        while [ -e "$lock" ] && [ $n -lt 300 ]; do sleep "$poll"; n=$((n + 1)); done
        priv pacman "$@" && return 0
        [ -e "$lock" ] && [ $n -lt 300 ] || return 1
    done
}
if [ $auto = 1 ]; then
    [ $isroot = 1 ] || { echo "--auto: the root service only" >&2; exit 1; }
    # the hook's transaction ends first — the same bound as pac(): a lock left behind by a pacman that
    # was killed would hold the service (and an install waiting on it) forever (audit 5 R1#8)
    n=0; while [ -e "$lock" ] && [ $n -lt 300 ]; do sleep "$poll"; n=$((n + 1)); done
    [ ! -e "$lock" ] || { echo "pacman's lock $lock still there after 300 waits: not rebuilt (a pacman killed? remove the lock once no pacman runs)" >&2; exit 1; }
    [ -n "$(sh "$here/quickshell-qt-check.sh" "${QS_BIN:-}" 2>/dev/null)" ] || { echo "quickshell matches Qt: nothing to do"; exit 0; }
fi
rmdeps=()
cleanup() {
    [ ${#rmdeps[@]} -eq 0 ] || pac -Rns --noconfirm -- "${rmdeps[@]}" || echo "Build deps left installed: ${rmdeps[*]}" >&2
    [ -z "${base:-}" ] || rm -rf "$base"
}
trap cleanup EXIT
base=""
if [ $isroot = 1 ]; then
    # root's folder (no one else lists it) → a build folder for that uid with an unguessable name
    base="$(mktemp -d)"; chmod 711 "$base"
    d="$(mktemp -d "$base/b.XXXXXXXXXX")"; chown "$nb_u:$nb_g" "$d"
    as_user mkdir -p "$d/home"
elif [ -n "$keep" ]; then d="$keep"; mkdir -p "$d"
else base="$(mktemp -d)"; d="$base"
fi
# the packaging of the version installed (tag <pkgver>-<n>, the highest n): HEAD may be a newer
# quickshell than the shell is written for (R3#M2)
inst="$(pacman -Q quickshell 2>/dev/null | awk '{ print $2 }')" tag=""
if [ -n "$inst" ]; then
    ver="${inst%-*}"
    tag="$(as_user git ls-remote --tags --refs "$url" | sed -n 's|.*refs/tags/||p' \
        | awk -v v="$ver" 'index($0, v "-") == 1 && substr($0, length(v) + 2) ~ /^[0-9]+$/' | sort -t- -k2,2n | tail -n1)"
    [ -n "$tag" ] || { echo "No packaging of quickshell $ver at $url — not building another version." >&2; exit 1; }
fi
as_user git clone -q --depth 1 ${tag:+--branch "$tag"} "$url" "$d/quickshell"
cd "$d/quickshell"
# above the release installed (the repo's own build, e.g. CachyOS 0.3.2-1.1): Arch's pkgrel alone
# (0.3.2-1) would be a downgrade, and the next pacman -Syu would put the old-Qt build back
rel="$(pkg_rel_above "$inst" "$(sed -n 's/^pkgrel=//p' PKGBUILD)")"
as_user sed -i "s/^pkgrel=.*/pkgrel=$rel/" PKGBUILD
# dependencies from the repos by our own sudo, never makepkg --syncdeps: makepkg runs `sudo -k pacman`,
# which drops the ticket the installer holds and asks the password again — nobody types it there, it
# times out and the rebuild fails on a clean install. Each one a package name (with a version), given
# after -- : never a pacman option
deps=() build=()
while IFS='|' read -r kind dep; do
    [[ "$dep" =~ ^[A-Za-z0-9@_+][A-Za-z0-9@._+-]*([\<\>=]{1,2}[A-Za-z0-9._:+~-]+)?$ ]] || { echo "Odd dependency in the PKGBUILD: $dep" >&2; exit 1; }
    deps+=("$dep"); [ -z "$kind" ] || build+=("$dep")
done < <(as_user makepkg --printsrcinfo | sed -nE 's/^\s*(make|check)?depends(_[a-z0-9_]+)? = (.*)$/\1|\3/p')
if [ ${#deps[@]} -gt 0 ]; then
    # the make/check deps not installed yet: removed again after the build (R3#M4)
    mapfile -t missing < <(pacman -T -- "${build[@]}" 2>/dev/null || true)
    pac -S --needed --asdeps --noconfirm -- "${deps[@]}"
    for m in "${missing[@]}"; do [ -n "$m" ] && rmdeps+=("${m%%[<>=]*}"); done
fi
# the sources first (makepkg's curl retries 3 times); upstream unreachable → the mirror (above)
if ! as_user makepkg --verifysource --noconfirm; then
    ver="$(sed -n 's/^pkgver=//p' PKGBUILD)"; commit="$(mirror_commit "$ver")"
    [ -n "$commit" ] || { echo "quickshell $ver: upstream's sources unreachable and no mirror commit pinned for it (mirror_commit in $0) — try again later" >&2; exit 1; }
    echo "quickshell $ver: upstream's sources unreachable — from its GitHub mirror at $commit"
    # later assignments win: the git checkout is named quickshell, the folder build() enters
    printf '%s\n' "source=(\"quickshell::git+https://github.com/quickshell-mirror/quickshell.git#commit=$commit\")" 'sha256sums=(SKIP)' | as_user tee -a PKGBUILD >/dev/null
    as_user makepkg --verifysource --noconfirm
fi
# (makepkg.conf's MAKEFLAGS is read after the environment's: CMAKE_BUILD_PARALLEL_LEVEL is what
# `cmake --build` — the packaging's ninja — follows)
jobs="$(build_jobs)"
as_user env MAKEFLAGS="-j$jobs" CMAKE_BUILD_PARALLEL_LEVEL="$jobs" makepkg --noconfirm --cleanbuild --force
pkg="$(as_user makepkg --packagelist | grep -v -- '-debug-' | head -n1)"
case "$pkg" in "$d"/quickshell/*.pkg.tar.*) ;; *) echo "No package built ($pkg)" >&2; exit 1 ;; esac
[ -f "$pkg" ] && [ ! -L "$pkg" ] || { echo "No package built ($pkg)" >&2; exit 1; }
[ $only = 1 ] && { echo "$pkg"; exit 0; }
# root installs its own copy (nobody can't change it after the check)
if [ $isroot = 1 ]; then cp -- "$pkg" "$base/${pkg##*/}"; pkg="$base/${pkg##*/}"; fi
name="$(bsdtar -xOf "$pkg" .PKGINFO | sed -n 's/^pkgname = //p')"
[ "$name" = quickshell ] || { echo "Not a quickshell package ($name)" >&2; exit 1; }
# only what a quickshell package holds (the binary, its QML modules, desktop file, icon, licence,
# manual): not a pacman hook, unit, polkit rule, sysusers/tmpfiles/udev file or library elsewhere
# under usr/ — root runs those later (audit 5 R2#11)
ok_path='^(\.PKGINFO|\.BUILDINFO|\.MTREE|usr/?|usr/(bin|lib|lib/qt6|lib/qt6/qml|share|share/licenses|share/doc)/?|usr/bin/[^/]+|usr/lib/qt6/qml/Quickshell(/.*)?|usr/share/(applications|icons|man)(/.*)?|usr/share/(licenses|doc)/quickshell(/.*)?)$'
# (through the environment: awk -v would read "\." as an escape and match any character)
bad="$(bsdtar -tf "$pkg" | OK="$ok_path" awk '$0 !~ ENVIRON["OK"] || $0 ~ /(^|\/)\.\.(\/|$)/')"
[ -z "$bad" ] || { echo "Package holds files it should not: $bad" >&2; exit 1; }
! grep -q '^...[sS]\|^......[sS]' < <(bsdtar -tvf "$pkg" | awk '{ print $1 }') || { echo "Package holds a setuid/setgid file" >&2; exit 1; }
pac -U --noconfirm "$pkg"
echo "quickshell rebuilt on Qt $(pacman -Q qt6-base | awk '{ print $2 }') — the shell uses it from its next start."
