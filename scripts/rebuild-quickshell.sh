#!/usr/bin/env bash
set -euo pipefail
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
[ "${1:-}" = --rel-above ] && { pkg_rel_above "$2" "$3"; exit 0; }
build_jobs() {
    local kb="${1:-$(awk '/^MemTotal:/ { print $2 }' /proc/meminfo 2>/dev/null)}" n="${2:-$(nproc 2>/dev/null || echo 1)}" j
    j=$(( ${kb:-0} * 6 / 10 / 1048576 ))
    [ "$j" -ge 1 ] || j=1
    [ "$j" -le "$n" ] || j="$n"
    echo "$j"
}
[ "${1:-}" = --jobs ] && { build_jobs "$2" "$3"; exit 0; }
mirror_commit() {
    case "$1" in
        0.3.2) echo 4f508be500dea6e5732cc3d50382a0048b17e7b1 ;;
    esac
}
[ "${1:-}" = --mirror-commit ] && { mirror_commit "$2"; exit 0; }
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
    base="$(mktemp -d -p "${TMPDIR:-/var/tmp}")"; chmod 711 "$base"
    d="$(mktemp -d "$base/b.XXXXXXXXXX")"; chown "$nb_u:$nb_g" "$d"
    as_user mkdir -p "$d/home"
elif [ -n "$keep" ]; then d="$keep"; mkdir -p "$d"
else base="$(mktemp -d -p "${TMPDIR:-/var/tmp}")"; d="$base"
fi
inst="$(pacman -Q quickshell 2>/dev/null | awk '{ print $2 }')" tag=""
if [ -n "$inst" ]; then
    ver="${inst%-*}"
    tag="$(as_user git ls-remote --tags --refs "$url" | sed -n 's|.*refs/tags/||p' \
        | awk -v v="$ver" 'index($0, v "-") == 1 && substr($0, length(v) + 2) ~ /^[0-9]+$/' | sort -t- -k2,2n | tail -n1)"
    [ -n "$tag" ] || { echo "No packaging of quickshell $ver at $url — not building another version." >&2; exit 1; }
fi
as_user git clone -q --depth 1 ${tag:+--branch "$tag"} "$url" "$d/quickshell"
cd "$d/quickshell"
rel="$(pkg_rel_above "$inst" "$(sed -n 's/^pkgrel=//p' PKGBUILD)")"
as_user sed -i "s/^pkgrel=.*/pkgrel=$rel/" PKGBUILD
deps=() build=()
while IFS='|' read -r kind dep; do
    [[ "$dep" =~ ^[A-Za-z0-9@_+][A-Za-z0-9@._+-]*([\<\>=]{1,2}[A-Za-z0-9._:+~-]+)?$ ]] || { echo "Odd dependency in the PKGBUILD: $dep" >&2; exit 1; }
    deps+=("$dep"); [ -z "$kind" ] || build+=("$dep")
done < <(as_user makepkg --printsrcinfo | sed -nE 's/^\s*(make|check)?depends(_[a-z0-9_]+)? = (.*)$/\1|\3/p')
if [ ${#deps[@]} -gt 0 ]; then
    mapfile -t missing < <(pacman -T -- "${build[@]}" 2>/dev/null || true)
    pac -S --needed --asdeps --noconfirm -- "${deps[@]}"
    for m in "${missing[@]}"; do [ -n "$m" ] && rmdeps+=("${m%%[<>=]*}"); done
fi
if ! as_user makepkg --verifysource --noconfirm; then
    ver="$(sed -n 's/^pkgver=//p' PKGBUILD)"; commit="$(mirror_commit "$ver")"
    [ -n "$commit" ] || { echo "quickshell $ver: upstream's sources unreachable and no mirror commit pinned for it (mirror_commit in $0) — try again later" >&2; exit 1; }
    echo "quickshell $ver: upstream's sources unreachable — from its GitHub mirror at $commit"
    printf '%s\n' "source=(\"quickshell::git+https://github.com/quickshell-mirror/quickshell.git#commit=$commit\")" 'sha256sums=(SKIP)' | as_user tee -a PKGBUILD >/dev/null
    as_user makepkg --verifysource --noconfirm
fi
jobs="$(build_jobs)"
as_user env MAKEFLAGS="-j$jobs" CMAKE_BUILD_PARALLEL_LEVEL="$jobs" makepkg --noconfirm --cleanbuild --force
pkg="$(as_user makepkg --packagelist | grep -v -- '-debug-' | head -n1)"
case "$pkg" in "$d"/quickshell/*.pkg.tar.*) ;; *) echo "No package built ($pkg)" >&2; exit 1 ;; esac
[ -f "$pkg" ] && [ ! -L "$pkg" ] || { echo "No package built ($pkg)" >&2; exit 1; }
[ $only = 1 ] && { echo "$pkg"; exit 0; }
if [ $isroot = 1 ]; then cp -- "$pkg" "$base/${pkg##*/}"; pkg="$base/${pkg##*/}"; fi
name="$(bsdtar -xOf "$pkg" .PKGINFO | sed -n 's/^pkgname = //p')"
[ "$name" = quickshell ] || { echo "Not a quickshell package ($name)" >&2; exit 1; }
ok_path='^(\.PKGINFO|\.BUILDINFO|\.MTREE|usr/?|usr/(bin|lib|lib/qt6|lib/qt6/qml|share|share/licenses|share/doc)/?|usr/bin/[^/]+|usr/lib/qt6/qml/Quickshell(/.*)?|usr/share/(applications|icons|man)(/.*)?|usr/share/(licenses|doc)/quickshell(/.*)?)$'
bad="$(bsdtar -tf "$pkg" | OK="$ok_path" awk '$0 !~ ENVIRON["OK"] || $0 ~ /(^|\/)\.\.(\/|$)/')"
[ -z "$bad" ] || { echo "Package holds files it should not: $bad" >&2; exit 1; }
! grep -q '^...[sS]\|^......[sS]' < <(bsdtar -tvf "$pkg" | awk '{ print $1 }') || { echo "Package holds a setuid/setgid file" >&2; exit 1; }
pac -U --noconfirm "$pkg"
echo "quickshell rebuilt on Qt $(pacman -Q qt6-base | awk '{ print $2 }') — the shell uses it from its next start."
