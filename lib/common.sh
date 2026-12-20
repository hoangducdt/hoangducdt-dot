#!/usr/bin/env bash
# Helpers for modules/*.sh (sourced by engine/run.sh). Every side effect goes through these so
# DOT_DRY=1 (--dry-run) prints instead of doing.
DOT="${DOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# the user's checkout: where home/ is linked from (a real run runs DOT from a root-owned copy of it —
# lib/trust.sh dot_seal; links into that copy would die with it)
DOT_REPO="${DOT_REPO:-$DOT}"
# Values picked in the installer (engine/run.sh --set, or the options' defaults) win over config.env.
declare -A __picked=()
if [ -n "${DOT_OPTKEYS:-}" ] && [ -f "$DOT_OPTKEYS" ]; then
    while IFS= read -r __k; do [ -n "$__k" ] && __picked[$__k]="${!__k-}"; done < "$DOT_OPTKEYS"
fi
# shellcheck source=../config.env
[ -f "$DOT/config.env" ] && . "$DOT/config.env"
for __k in "${!__picked[@]}"; do printf -v "$__k" '%s' "${__picked[$__k]}"; export "${__k?}"; done
unset __k
# shellcheck source=rootpaths.sh
. "$DOT/lib/rootpaths.sh"
# shellcheck source=mounts.sh
. "$DOT/lib/mounts.sh"
# shellcheck source=clouddrive.sh
. "$DOT/lib/clouddrive.sh"
# messages through `t` (engine/run.sh has loaded it already; a script sourcing this file alone not)
# shellcheck source=i18n.sh
declare -F t >/dev/null || . "$DOT/lib/i18n.sh"
BACKUP="${BACKUP:-$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)}"

# A message in the chosen language (audit 5 R3#18/R4#3): the Vietnamese text is the key of
# lib/i18n.tsv (kept as it is when it has no row), %1 %2 … the arguments after it — never a value
# written into the text (the path of "Không ghi được %1" is its argument, so the text has its row)
info() { printf '==> %s\n' "$(t "$@")"; }
warn() { printf '!!  %s\n' "$(t "$@")" >&2; }
# Something of the module was left out but the rest is fine: warned, and the module shows "warn".
soft_fail() { local m; m="$(t "$@")"; printf '!!  %s\n' "$m" >&2; [ -n "${DOT_WARNFILE:-}" ] && printf '%s\n' "$m" >> "$DOT_WARNFILE"; return 0; }
# "$NAME" / "${NAME}" in a value replaced by the variable's value (nothing else is interpreted)
expand_vars() {
    local s="$1" out="" re='^([^$]*)\$(\{([A-Za-z_][A-Za-z0-9_]*)\}|([A-Za-z_][A-Za-z0-9_]*))(.*)$' n
    while [[ "$s" =~ $re ]]; do
        n="${BASH_REMATCH[3]:-${BASH_REMATCH[4]}}"
        out+="${BASH_REMATCH[1]}${!n-}"; s="${BASH_REMATCH[5]}"
    done
    printf '%s' "$out$s"
}
dry() { [ "${DOT_DRY:-0}" = 1 ]; }
# What a run will change on the system, noted by a dry run (engine/run.sh --plan, 4.26): one
# "kind<TAB>what…" line per change in $DOT_PLAN — file / dir (a system file or folder written:
# saved first, --restore puts it back), svc <unit> enable|disable, group, shell, ufw, nm, mkdir
plan() { [ -n "${DOT_PLAN:-}" ] && printf '%s\n' "$(IFS=$'\t'; echo "$*")" >> "$DOT_PLAN"; return 0; }
run() { if dry; then echo "[dry-run] $*"; else "$@"; fi; }
as_root() { if dry; then echo "[dry-run] sudo $*"; elif [ "${1:-}" = pacman ]; then shift; pacman_wait "$@"; else sudo "$@"; fi; }
# pacman as root, waiting while another holds its database lock — the root service rebuilding
# Quickshell (started by a pacman hook, --no-block) installs/removes while the installer goes on
# (audit 5 R3#4): before running, and again when it failed on the lock (its message names db.lck:
# a lock taken and let go in between). At most PACMAN_WAIT_MAX polls (~10 min).
PACMAN_LOCK="${PACMAN_LOCK:-/var/lib/pacman/db.lck}"
pacman_wait() {
    local n=0 said=0 max="${PACMAN_WAIT_MAX:-300}" rc e
    e="$(mktemp)" || { sudo pacman "$@"; return; }
    while :; do
        while [ -e "$PACMAN_LOCK" ] && [ "$n" -lt "$max" ]; do
            [ $said = 1 ] || { info "$(t "pacman đang bận (một tiến trình khác giữ khoá) — chờ…")"; said=1; }
            sleep "${PACMAN_LOCK_POLL:-2}"; n=$((n + 1))
        done
        # (its errors shown once it ends: kept to see what it failed on)
        sudo pacman "$@" 2> "$e"; rc=$?
        cat -- "$e" >&2
        if [ $rc = 0 ] || [ "$n" -ge "$max" ] || ! { [ -e "$PACMAN_LOCK" ] || grep -qF db.lck "$e"; }; then rm -f -- "$e"; return $rc; fi
        n=$((n + 1)); sleep "${PACMAN_LOCK_POLL:-2}"
    done
}
# append one line to a root-owned file, saved first (dry: only say it); returns the write's status
root_append() { backup_root "$1"; if dry; then echo "[dry-run] $1 += $2"; else printf '%s\n' "$2" | sudo tee -a "$1" >/dev/null; fi; }
# (the label: in the chosen language — the graphical installer shows it under its bar)
progress() { echo "@progress $1 $2 $(t "${*:3}")"; }
# A child installer's step lines in the chosen language (the shell's scripts/install.sh --progress
# says them in Vietnamese only), on the way to the window; every other line passes as it is
progress_tr() {
    local l a b rest
    while IFS= read -r l || [ -n "$l" ]; do
        case "$l" in
            "@progress "*) read -r _ a b rest <<< "$l"
                case "$rest" in
                    "Cài nhóm "*) echo "@progress $a $b $(t "Cài nhóm %1" "${rest#Cài nhóm }")" ;;
                    *) progress "$a" "$b" "$rest" ;;
                esac ;;
            *) printf '%s\n' "$l" ;;
        esac
    done
}
# untrusted (code fetched from the Internet: off the TTY, nothing left running), ugit (git off the
# TTY, without the user's git config): lib/trust.sh
# shellcheck source=trust.sh
. "$(dirname "${BASH_SOURCE[0]}")/trust.sh"

# packages/<group>.txt → names (comments and blanks dropped)
pkgs() { sed -e 's/#.*//' "$DOT/packages/$1.txt" | awk 'NF {print $1}'; }
# The programs picked from a group: "all" (or unset) = the whole list; else the named ones, in the
# list's order (names not in the list are ignored).
picked() {
    local group="$1" sel="${2-all}"
    if [ "$sel" = all ]; then pkgs "$group"; return; fi
    pkgs "$group" | while read -r p; do [[ " $sel " == *" $p "* ]] && echo "$p"; done
}

# Install packages: the repos' (signed) with pacman by our sudo; the AUR's with aur_build — never
# `paru -S`: its build ran beside the installer's sudo ticket, so a bad PKGBUILD could reach root (4.15).
pkg_install() {
    [ $# -gt 0 ] || return 0
    if dry; then echo "[dry-run] pkg_install $*"; return 0; fi
    local p repo=() aur=() rc=0
    # (-Sp: a name the repos provide counts too; nothing runs)
    for p in "$@"; do
        if pacman -Sp --print-format %n -- "$p" >/dev/null 2>&1; then repo+=("$p"); else aur+=("$p"); fi
    done
    repo_install "${repo[@]}" || rc=1
    [ ${#aur[@]} -gt 0 ] || return $rc
    local bad=(); AUR_UNREVIEWED=()
    for p in "${aur[@]}"; do aur_build "$p" || bad+=("$p"); done
    # the network dropped during them: once it answers again, those once more
    if [ ${#bad[@]} -gt 0 ] && { net_wait; [ $? = 0 ]; }; then
        aur=("${bad[@]}"); bad=()
        for p in "${aur[@]}"; do aur_build "$p" || bad+=("$p"); done
    fi
    # an AUR package that doesn't build is only reported (install it later); a repo one is an error
    if [ ${#AUR_UNREVIEWED[@]} -gt 0 ]; then
        soft_fail "$(t "Gói AUR chưa được duyệt — chưa build: %1. Duyệt: install.sh --aur-review, rồi chạy lại phần này (install.sh --repair <phần>)" "$(printf '%s\n' "${AUR_UNREVIEWED[@]}" | sort -u | paste -sd' ')")"
        [ ${#bad[@]} -eq 0 ] || mapfile -t bad < <(printf '%s\n' "${bad[@]}" | grep -vxF -f <(printf '%s\n' "${AUR_UNREVIEWED[@]}"))
    fi
    [ ${#bad[@]} -gt 0 ] && soft_fail "Gói AUR chưa cài được — cài lại sau: paru -S %1" "${bad[*]}"
    return $rc
}
repo_install() {
    [ $# -gt 0 ] || return 0
    as_root pacman -S --needed --noconfirm -- "$@" && return 0
    # the network dropped (Wi-Fi, a mirror timing out): once it answers again, the whole batch once more
    # before going one by one (5.5 A10)
    # (up from the first check: the failure wasn't the network — a conflict… — no retry)
    net_wait; [ $? = 0 ] && { as_root pacman -S --needed --noconfirm -- "$@" && return 0; }
    # the batch failed: one by one, so one broken package doesn't hold back the rest
    local p bad=()
    for p in "$@"; do
        pacman -Qq -- "$p" >/dev/null 2>&1 && continue
        as_root pacman -S --needed --noconfirm -- "$p" || bad+=("$p")
    done
    [ ${#bad[@]} -eq 0 ] || { warn "Không cài được: %1" "${bad[*]}"; return 1; }
}
# Build and install one AUR package without its PKGBUILD ever running beside the sudo ticket (4.15):
# paru -G only fetches it (git, nothing of it runs); its dependencies, read from .SRCINFO (a text
# file — never the PKGBUILD), come from the repos by our sudo, an AUR one built the same way first;
# makepkg runs detached from the TTY (`untrusted`: sudo keeps its ticket per terminal, so the build
# gets no root — no --syncdeps either, which would call sudo); only pacman -U, here, installs the
# package it built — a package is trusted code all the same (its install scriptlet runs as root):
# SECURITY.md. The make/check dependencies it brought are removed after.
#   aur_build <name> [--asdeps]      (AUR_DEPTH: how deep in AUR dependencies, at most 4; AUR_REBUILD=1;
#                                     AUR_REPLACE="pkg…": installed packages it takes the place of)
aur_build() {
    local name="$1" asdeps="${2:-}" depth="${AUR_DEPTH:-0}"
    dry && { echo "[dry-run] aur_build $name${AUR_REPLACE:+ (thay ${AUR_REPLACE})}"; return 0; }
    # (AUR_REBUILD=1: build and install again one already installed — scripts/aur-build-check.sh)
    [ "${AUR_REBUILD:-0}" = 1 ] || { pacman -Qq 2>/dev/null | grep -qx -- "$name" && return 0; }
    [[ "$name" =~ ^[a-zA-Z0-9@_+][a-zA-Z0-9@._+-]*$ ]] || { warn "AUR: tên gói lạ: %1" "$name"; return 1; }
    [ "$depth" -lt 4 ] || { warn "AUR: %1 — phụ thuộc AUR lồng quá sâu" "$name"; return 1; }
    command -v paru >/dev/null || as_root pacman -S --needed --noconfirm paru || return 1
    local w rc=1
    # (on disk, not /tmp: a tmpfs is too small for the big ones — rider…)
    mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}" && w="$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/hoangducdt-aur.XXXXXX")" || return 1
    ( cd "$w" && untrusted paru -G -- "$name" >/dev/null ) && _aur_build_in "$w" "$name" "$asdeps" "$depth" && rc=0
    rm -rf -- "$w"
    # (one skipped for want of a review was not tried: its own line already says so)
    [ $rc = 0 ] || [[ " ${AUR_UNREVIEWED[*]-} " == *" $name "* ]] || warn "$(t "AUR: không build/cài được %1" "$name")"
    return $rc
}
# PKGBUILD review (AUR_REVIEW=yes — 4.20): an AUR package is built only when its files, exactly as
# fetched (PKGBUILD, .install, patches…), were read and approved first — scripts/aur-review.sh
# (install.sh --aur-review), on a TTY, or on the graphical installer's summary page (4.29). The approval is
# the files' hash, so a PKGBUILD changed since then is refused until it is read again.
#   $AUR_APPROVED: "name<TAB>sha256" lines
AUR_APPROVED="${AUR_APPROVED:-${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/aur-approved.tsv}"
aur_hash() { (cd "$1" && find . -path ./.git -prune -o -type f -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum) | sha256sum | cut -d' ' -f1; }
aur_approved() { grep -qxF "$1"$'\t'"$2" "$AUR_APPROVED" 2>/dev/null; }
# on when picked in this run, or picked in an earlier one and not picked "no" since (options.env): an
# update or a repair, which run with the options' defaults, keeps it
aur_review_on() {
    [ "${AUR_REVIEW:-no}" = yes ] || grep -qx 'AUR_REVIEW=yes' "${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/options.env" 2>/dev/null
}
# A fetched PKGBUILD folder's dependencies, "make|<dep>" / "check|<dep>" / "|<dep>", read from
# .SRCINFO (text — the PKGBUILD never runs): only the pkgbase part and package $2's own (a split
# PKGBUILD's other packages — an openrc script needing the name this one provides, fcitx5-lotus-bin —
# are not built here)
aur_deps() {
    awk -v n="$2" '/^pkgbase = /{on=1} /^pkgname = /{on=($3==n)} on' "$1/.SRCINFO" \
        | sed -nE "s/^\s*(make|check)?depends(_$(uname -m))? = (.*)$/\1|\3/p" | sort -u
}
_aur_build_in() {
    local w="$1" name="$2" asdeps="$3" depth="$4" d kind dep n rdeps=() mk=() f pkg=""
    d="$(find "$w" -mindepth 2 -maxdepth 2 -name .SRCINFO -printf '%h\n' | head -n1)"
    [ -n "$d" ] || return 1
    if aur_review_on && ! aur_approved "$name" "$(aur_hash "$d")"; then
        warn "$(t "AUR: %1 — PKGBUILD chưa được duyệt (hoặc đã đổi từ lần duyệt): install.sh --aur-review %1" "$name")"
        AUR_UNREVIEWED+=("$name"); return 1
    fi
    while IFS='|' read -r kind dep; do
        # a name, maybe with a version (foo>=1.2, libfoo.so=1-64) — anything else is not handed on
        [[ "$dep" =~ ^[a-zA-Z0-9@_+][a-zA-Z0-9@._+-]*([<>]?=?[a-zA-Z0-9@._+:-]+)?$ ]] || { warn "AUR: %1 — phụ thuộc lạ: %2" "$name" "$dep"; return 1; }
        pacman -T -- "$dep" >/dev/null 2>&1 && continue
        if n="$(pacman -Sp --print-format %n -- "$dep" 2>/dev/null)" && [ -n "$n" ]; then
            rdeps+=("$dep"); [ -n "$kind" ] && mk+=("$n")
        else
            AUR_DEPTH=$((depth + 1)) aur_build "${dep%%[<>=]*}" --asdeps || return 1
        fi
    done < <(aur_deps "$d" "$name")
    if [ ${#rdeps[@]} -gt 0 ]; then as_root pacman -S --needed --noconfirm --asdeps -- "${rdeps[@]}" || return 1; fi
    ( cd "$d" && untrusted makepkg --noconfirm --cleanbuild --force ) || { _aur_rm_make "${mk[@]}"; return 1; }
    # the package of this name among those built (a split PKGBUILD builds several; never a -debug one)
    while IFS= read -r f; do
        [ -f "$f" ] && [ "$(pacman -Qqp -- "$f" 2>/dev/null)" = "$name" ] && { pkg="$f"; break; }
    done < <(cd "$d" && untrusted makepkg --packagelist 2>/dev/null)
    [ -n "$pkg" ] || { warn "AUR: %1 — không thấy gói đã build" "$name"; _aur_rm_make "${mk[@]}"; return 1; }
    # AUR_REPLACE (the package asked for, not its AUR dependencies): the installed ones it takes the
    # place of — quickshell for quickshell-git: they conflict, and pacman --noconfirm answers "no" to
    # removing one. Removed only now that the new one is built; put back from the repos (the copy in
    # pacman's cache) when the new one doesn't install
    local rp=() r
    if [ "$depth" = 0 ]; then for r in ${AUR_REPLACE:-}; do pacman -Qq -- "$r" >/dev/null 2>&1 && rp+=("$r"); done; fi
    if [ ${#rp[@]} -gt 0 ]; then as_root pacman -Rdd --noconfirm -- "${rp[@]}" || { _aur_rm_make "${mk[@]}"; return 1; }; fi
    if ! as_root pacman -U --noconfirm ${asdeps:+--asdeps} -- "$pkg"; then
        [ ${#rp[@]} -eq 0 ] || as_root pacman -S --noconfirm -- "${rp[@]}" || warn "AUR: %1 không cài được và không cài lại được %2 — cài tay: sudo pacman -S %2" "$name" "${rp[*]}"
        _aur_rm_make "${mk[@]}"; return 1
    fi
    _aur_rm_make "${mk[@]}"
}
# the make/check dependencies a build brought (one still needed by something stays)
_aur_rm_make() { local p; for p in "$@"; do as_root pacman -Rns --noconfirm -- "$p" >/dev/null 2>&1 || :; done; }
# Wait (up to DOT_NET_WAIT s, 30) for the package servers to answer: 0 = they answer after being
# down, 2 = they answered at once (the network was fine), 1 = still down.
net_wait() {
    local i n=$(( ${DOT_NET_WAIT:-30} / 5 + 1 ))
    for ((i = 0; i < n; i++)); do
        curl -fsI --max-time 5 -o /dev/null "${DOT_NET_HOST:-https://archlinux.org}" 2>/dev/null && { [ $i = 0 ] && return 2; return 0; }
        [ $i -lt $((n - 1)) ] && sleep 5
    done
    return 1
}
# Remove those of the given packages that are installed (with what only they needed).
pkg_remove_present() {
    local present=() p
    # exact names only: "pacman -Qq <name>" also answers a package that merely provides <name>
    local installed; installed="$(pacman -Qq 2>/dev/null)"
    for p in "$@"; do grep -qx -- "$p" <<< "$installed" && present+=("$p"); done
    [ ${#present[@]} -gt 0 ] || return 0
    info "Gỡ: %1" "${present[*]}"
    # never forced (-Rdd): something still needing it would break; one by one, so one held package
    # doesn't keep the others
    as_root pacman -Rns --noconfirm "${present[@]}" && return 0
    for p in "${present[@]}"; do as_root pacman -Rns --noconfirm "$p" || warn "Giữ lại %1 (gói khác còn cần)" "$p"; done
    return 0
}

# Every change is listed in $BACKUP/manifest.tsv, so `install.sh --restore` can undo a run:
#   home<TAB>path              a home file moved aside (kept at $BACKUP/<path under $HOME>)
#   link<TAB>path              a link made into the repo
#   copy<TAB>path              a file copied from the repo (home.copy)
#   render<TAB>path<TAB>tmpl   a file rendered from home/<tmpl> (@HOME@ filled in)
#   root<TAB>path<TAB>saved    a system file before its first change of the run ($BACKUP/root/<path>)
#   root<TAB>path<TAB>new      a system file the run created
manifest() { dry && return 0; mkdir -p "$BACKUP" && printf '%s\n' "$(IFS=$'\t'; echo "$*")" >> "$BACKUP/manifest.tsv"; }

# A small home file the installer writes itself (stdin; its text names hoangducdt-dot): kept when it is
# there and is not the installer's; not written into the repo when a folder on the way is a link into
# it (a "folded" layout); recorded (gen<TAB>path, what was written at $BACKUP/gen/<path>) so --restore
# takes it away again unless it was changed since (audit 8 R3-L2, R4-L10).
home_gen() {
    local p="$1" rel="${1#"$HOME"/}" body
    if dry; then echo "[dry-run] write $p"; cat >/dev/null; return 0; fi
    body="$(cat)"
    case "$(realpath -m -- "$(dirname "$p")")/" in "$(realpath -m -- "$DOT_REPO/home")"/*)
        info "Không ghi %1: thư mục này là liên kết vào repo" "$p"; return 0 ;; esac
    if [ -e "$p" ] && ! grep -q 'hoangducdt-dot' "$p"; then info "Giữ %1 (không phải tệp của bộ cài)" "$p"; return 0; fi
    mkdir -p "$(dirname "$p")" && printf '%s\n' "$body" > "$p" || return 1
    mkdir -p "$BACKUP/gen/$(dirname "$rel")" && printf '%s\n' "$body" > "$BACKUP/gen/$rel"
    noted gen "$p" || manifest gen "$p"
}

backup() {   # move an existing file/dir aside into $BACKUP (same relative path)
    local p="$1"
    if [ -e "$p" ] || [ -L "$p" ]; then
        run mkdir -p "$BACKUP/$(dirname "${p#"$HOME"/}")"
        run mv "$p" "$BACKUP/${p#"$HOME"/}" && manifest home "$p"
    fi
}

# A folder of the system (never one root makes and gives to this user): /etc, /usr, /var, /boot…
system_dir() {
    case "$1" in
        /|/etc|/etc/*|/usr|/usr/*|/bin|/bin/*|/sbin|/sbin/*|/lib|/lib/*|/lib64|/lib64/*|/boot|/boot/*|/efi|/efi/*) return 0 ;;
        /proc|/proc/*|/sys|/sys/*|/dev|/dev/*|/var|/var/*|/root|/root/*|/tmp|/tmp/*|/opt|/opt/*) return 0 ;;
        /run/media/*) return 1 ;;
        /run|/run/*) return 0 ;;
    esac
    return 1
}

# Save a system file before the run first changes it (once per run).
backup_root() {
    local f="$1"
    if dry; then echo "[dry-run] $(t "sao lưu %1" "$f")"; plan file "$f"; return 0; fi
    grep -qsF "root	$f	" "$BACKUP/manifest.tsv" && return 0
    if sudo test -e "$f"; then
        # the folders and the copy as this user (a root-owned $BACKUP would stop every later backup
        # and the manifest); root only reads the file — never cp / chown into this user's folder,
        # where a symlink swapped in between would turn root's chown on its target (audit 4 R2#5).
        # Its mode kept; restore.sh makes it root's again (R2#13).
        # The copy is the user's, so root also records its sha256 and mode in a folder of root's
        # (root_ledger, lib/rootpaths.sh): restore.sh puts back only a copy that still matches (audit 5 R2#2)
        local dst="$BACKUP/root$f" mode sum
        mode="$(sudo stat -c %a -- "$f")" && sum="$(sudo sha256sum -- "$f")" || return 1
        # shellcheck disable=SC2024  # (meant: root reads, this user writes the copy)
        mkdir -p "$(dirname "$dst")" && rm -f -- "$dst" && sudo cat -- "$f" > "$dst" \
            && chmod "$mode" -- "$dst" && ledger_note "${sum%% *}" "$mode" "$f" \
            && manifest root "$f" saved
    else
        # a new file: the folders made for it (missing now) noted first, the outermost first — restore
        # reads the manifest backwards: the file goes, then each folder again when it is empty (4.26)
        local p miss=()
        p="$(dirname "$f")"
        while [[ "$p" == /*/* ]] && ! sudo test -e "$p"; do miss=("$p" "${miss[@]}"); p="$(dirname "$p")"; done
        for p in "${miss[@]}"; do noted rootnewdir "$p" || manifest rootnewdir "$p"; done
        # (root records it too: restore.sh removes a "new" system file only when root's ledger has it —
        # the manifest is the user's file, audit 6 R2#M2)
        ledger_note new - "$f" && manifest root "$f" new
    fi
}
# One line in root's ledger for this run (lib/rootpaths.sh root_ledger): "<sha256> <mode> <path>" for a
# saved file, "new - <path>" for a new one, "svc <state> <unit>" for a unit switched. Root's alone:
# folder 0700, file 0600 (it held the sha256 of NetworkManager profiles with passwords — audit 6 R2#L2)
ledger_note() {
    local L; L="$(root_ledger)"
    sudo mkdir -p -m 0700 -- "$(dirname "$L")" && sudo chmod 0700 -- "$(dirname "$L")" \
        && printf '%s\t%s\t%s\n' "$1" "$2" "$3" | sudo tee -a -- "$L" >/dev/null && sudo chmod 0600 -- "$L"
}
# A system folder before the run first changes it: copied whole (saved), or noted as new (restore
# removes it). Only folders restore.sh knows how to put back (the SDDM themes).
root_dir_note() {
    local d="$1"
    if dry; then echo "[dry-run] $(t "sao lưu %1" "$d")"; plan dir "$d"; return 0; fi
    grep -qsF "rootdir	$d	" "$BACKUP/manifest.tsv" && return 0
    # (the copy then given to this user: a root-owned tree in HOME couldn't be cleaned up without
    # sudo — restore.sh gives it back to root — R2#13)
    # (root packs it, this user unpacks: nothing written by root in HOME — audit 4 R2#5)
    if sudo test -d "$d"; then mkdir -p "$BACKUP/root$(dirname "$d")" \
        && sudo tar -C "$(dirname "$d")" -cf - -- "$(basename "$d")" | tar -C "$BACKUP/root$(dirname "$d")" -xf - --no-same-owner \
        && manifest rootdir "$d" saved
    else manifest rootdir "$d" new; fi
}

# Changes that aren't files, noted (once per run, the state before) so --restore can undo them:
#   svc<TAB>unit<TAB>enabled|disabled|…   a unit switched on / off
#   group<TAB>name                        this user added to a group
#   shell<TAB>/old/shell                  the login shell changed
#   ufw<TAB>rule                          a firewall rule added (`ufw allow <rule>`)
#   ufwstate<TAB>inactive                 the firewall switched on
#   nm<TAB>uuid                           a NetworkManager profile made
#   rootdir<TAB>path<TAB>saved|new        a system folder (root_dir_note)
#   rootnewdir<TAB>path                   a system folder made for a new file (backup_root): removed when empty
#   autostart<TAB>id                      a line added to niri's autostart.local.kdl (autostart_add)
noted() { grep -qsxF "$(IFS=$'\t'; echo "$*")" "$BACKUP/manifest.tsv"; }
svc_note() {
    dry && return 0
    grep -qsE "^svc	$1	" "$BACKUP/manifest.tsv" && return 0
    local st; st="$(systemctl is-enabled "$1" 2>/dev/null)"
    ledger_note svc "${st:-not-found}" "$1" && manifest svc "$1" "${st:-not-found}"
}
svc_enable() { local now=(); [ "$1" = --now ] && { now=(--now); shift; }; dry && plan svc "$1" enable; svc_note "$1"; as_root systemctl enable "${now[@]}" "$1"; }
svc_disable() { dry && plan svc "$1" disable; svc_note "$1"; as_root systemctl disable "$1"; }
group_add() {
    id -nG "$USER" 2>/dev/null | tr ' ' '\n' | grep -qx "$1" && return 0
    dry && plan group "$1"
    dry || noted group "$1" || manifest group "$1"
    as_root usermod -aG "$1" "$USER"
}
login_shell() {
    local cur; cur="$(getent passwd "$USER" | cut -d: -f7)"
    [ "$cur" = "$1" ] && return 0
    dry && plan shell "$1"
    dry || grep -qsE '^shell	' "$BACKUP/manifest.tsv" || manifest shell "$cur"
    as_root chsh -s "$1" "$USER"
}
# (a rule already there — "Skipping adding existing rule" — isn't the run's: not noted, restore keeps it)
ufw_allow() {
    if dry; then plan ufw "$*"; as_root ufw allow "$@"; return; fi
    local out rc
    out="$(sudo ufw allow "$@" 2>&1)"; rc=$?
    printf '%s\n' "$out"
    [ $rc = 0 ] && ! grep -q '^Skipping' <<< "$out" && ! noted ufw "$*" && manifest ufw "$*"
    return $rc
}
ufw_on() {
    dry && plan ufw enable
    if ! dry && ! noted ufwstate inactive && ! sudo ufw status 2>/dev/null | grep -q '^Status: active'; then manifest ufwstate inactive; fi
    as_root ufw --force enable
}
# NetworkManager: a profile about to be changed (its keyfile saved), one just made (its uuid)
nm_note_change() {
    local f; f="$(nmcli -t -f NAME,FILENAME con show 2>/dev/null | awk -F: -v n="$1" '$1 == n { sub(/^[^:]*:/, ""); print; exit }')"
    [ -n "$f" ] && backup_root "$f"
    return 0
}
nm_note_new() {
    dry && { plan nm "$1"; return 0; }
    local u; u="$(nmcli -g connection.uuid con show "$1" 2>/dev/null)"
    [ -n "$u" ] && manifest nm "$u"
    return 0
}

# Write stdin to a system file (saved first); returns the write's status.
root_write() {
    local f="$1"
    backup_root "$f"
    if dry; then cat >/dev/null; echo "[dry-run] $(t "ghi %1" "$f")"; return 0; fi
    sudo mkdir -p "$(dirname "$f")" && sudo tee "$f" >/dev/null
}

# Something the install can't do by itself (it needs a browser or the keyboard: a Microsoft
# sign-in…): its id, once, in the state folder — the shell lists it in Settings → About with the
# command to run (hoangducdt-sell lib/nextsteps.js knows each id; an id it doesn't know is skipped).
# ui_scale (installer window / login screen scale from pixel density): lib/uiscale.sh
. "$(dirname "${BASH_SOURCE[0]}")/uiscale.sh"

next_step() {
    local id="$1" f="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/next-steps"
    [[ "$id" =~ ^[a-z0-9-]+$ ]] || { warn "next_step: id lạ: %1" "$id"; return 1; }
    dry && { echo "[dry-run] next_step $id"; return 0; }
    mkdir -p "$(dirname "$f")" && touch "$f" && { grep -qxF "$id" "$f" || echo "$id" >> "$f"; }
}

# A file of the user's rewritten with its lines tagged " // id" dropped, and line (if given) added at the
# end: the file itself is written — through a link, the one it points at (the link kept: it may lead into
# the user's own dotfiles) — whole (a .new beside it, then renamed); as it was before the run's first
# change, a copy kept at $BACKUP/edit/<path> (apart from what backup() moves aside). The last tagged line
# goes too (sell audit 6.159.10 F-R2-15: "grep -v > f.new && mv" left it, with f.new).
lines_set() {
    local f="$1" id="$2" line="${3:-}" t
    t="$(realpath -m -- "$f")" || return 1
    if [ -f "$t" ]; then
        if [ -z "$line" ] && ! grep -q " // $id\$" "$t"; then return 0; fi
        local keep="$BACKUP/edit/${f#"$HOME"/}"
        [ -e "$keep" ] || { mkdir -p "$(dirname "$keep")" && cp -p -- "$t" "$keep"; } || return 1
    elif [ -z "$line" ]; then return 0
    fi
    mkdir -p "$(dirname "$t")" || return 1
    { grep -v " // $id\$" "$t" 2>/dev/null; [ -z "$line" ] || printf '%s\n' "$line"; } > "$t.new"
    mv -f -- "$t.new" "$t"
}

# A program started at login, once the shell's tray is there (an app started minimised without a
# tray can't be reopened): one line per id in ~/.config/niri/cfg/autostart.local.kdl — this
# machine's file, not in the repo (config.kdl includes it). The command (a shell line, usually
# "exec prog …") has no double quote or backslash (it sits in a KDL string).
autostart_add() {
    local id="$1" cmd="$2" f="$HOME/.config/niri/cfg/autostart.local.kdl" line
    line="spawn-sh-at-startup \"for i in \$(seq 60); do busctl --user status org.kde.StatusNotifierWatcher >/dev/null 2>&1 && break; sleep 1; done; $cmd\" // $id"
    if dry; then echo "[dry-run] autostart.local.kdl += $id: $line"; return 0; fi
    mkdir -p "$(dirname "$f")"
    # noted only when this run adds it (one there from before is not the run's: --restore keeps it)
    grep -q " // $id\$" "$f" 2>/dev/null || noted autostart "$id" || manifest autostart "$id"
    lines_set "$f" "$id" "$line"
}

# niri refuses the whole config when one include has no file (a new cfg/*.kdl after a pull, a
# sell-*.kdl the shell hasn't written yet): give each missing one an empty file.
niri_fill_includes() {
    local dir="$HOME/.config/niri" inc f
    [ -f "$dir/config.kdl" ] || return 0
    while IFS= read -r inc; do
        f="$dir/${inc#./}"
        [ -e "$f" ] && continue
        if dry; then echo "[dry-run] tạo $f (trống)"; else mkdir -p "$(dirname "$f")" && printf '// (trống — được include bởi config.kdl)\n' > "$f"; fi
    done < <(sed -nE 's/^[[:space:]]*include[[:space:]]+"([^"]+)".*/\1/p' "$dir/config.kdl")
}
# Links into the repo whose file is gone (renamed or removed upstream).
drop_dead_links() {
    local l
    while IFS= read -r -d '' l; do
        [ -e "$l" ] && continue
        case "$(readlink "$l")" in "$DOT_REPO/home/"*) run rm -f "$l" ;; esac
    done < <(find "$HOME/.config" "$HOME/.local" -maxdepth 6 -type l -print0 2>/dev/null)
}

# Every file of home/ symlinked 1-1 into $HOME (old ones → $BACKUP); *.tmpl copied with @HOME@;
# the files in home.copy copied (see below).
# Paths in home.local (one per line, relative to home/) belong to the original machine only and are
# not linked (e.g. its monitor layout).
link_home() {
    local src rel dst
    while IFS= read -r -d '' src; do
        rel="${src#"$DOT_REPO/home/"}"; dst="$HOME/$rel"
        grep -qxF "$rel" "$DOT_REPO/home.local" 2>/dev/null && continue
        # a folder on the way is already a link into the repo (a "folded" layout): the file is
        # reached already — linking/backing up there would act on the repo's own file
        case "$(realpath -m -- "$(dirname "$dst")")/" in "$(realpath -m -- "$DOT_REPO/home")"/*) continue ;; esac
        run mkdir -p "$(dirname "$dst")"
        # files the shell / the apps change (home.copy): a copy, never a link — their edits stay in $HOME,
        # the repo stays clean. Placed once (listed in $COPIED); after that the copy is the user's.
        # The repo's version as copied is kept ($state/copied/<rel>): when a pull changes it, that is
        # said once, with the diff of what changed (the user's file is never touched).
        if grep -qxF "$rel" "$DOT_REPO/home.copy" 2>/dev/null; then
            local state="${DOT_STATE:-$HOME/.local/state/hoangducdt-dot}"
            local copied="$state/copied.list" base="$state/copied/$rel"
            if [ ! -L "$dst" ] && [ -e "$dst" ] && grep -qxF "$rel" "$copied" 2>/dev/null; then
                # (no base yet — copied by an older version: what the user has is compared instead)
                if ! cmp -s "$src" "${base}" && { [ -f "$base" ] || ! cmp -s "$src" "$dst"; }; then
                    if [ -f "$base" ]; then info "$(t "%1: repo có bản mới (bản của bạn giữ nguyên). Xem thay đổi: %2" "$dst" "diff -u $base.prev $src")"
                    else info "$(t "%1: khác bản trong repo (bản của bạn giữ nguyên). So sánh: %2" "$dst" "diff -u $dst $src")"; fi
                    dry || { mkdir -p "$(dirname "$base")" && { [ ! -f "$base" ] || mv -f "$base" "$base.prev"; } && cp -- "$src" "$base"; }
                elif [ ! -f "$base" ] && ! dry; then mkdir -p "$(dirname "$base")" && cp -- "$src" "$base"
                fi
                continue
            fi
            if [ -L "$dst" ] && [[ "$(readlink "$dst")" == "$DOT_REPO/home/"* ]]; then run rm -f "$dst"; else backup "$dst"; fi
            if dry; then echo "[dry-run] chép $rel"
            elif cp -- "$src" "$dst"; then
                manifest copy "$dst"; mkdir -p "$(dirname "$copied")" && { grep -qxF "$rel" "$copied" 2>/dev/null || echo "$rel" >> "$copied"; }
                mkdir -p "$(dirname "$base")" && cp -- "$src" "$base"
            else soft_fail "$(t "Không chép được") ~/$rel"; fi
            continue
        fi
        [ "$(realpath -m -- "$dst")" = "$(realpath -m -- "$src")" ] && continue
        case "$src" in
            *.tmpl)
                dst="${dst%.tmpl}"
                # already as rendered: left alone (a "render" line for it would make --restore of
                # this run remove the file, with nothing to bring back)
                if [ ! -L "$dst" ] && [ -f "$dst" ] && cmp -s <(sed "s|@HOME@|$HOME|g" "$src") "$dst"; then continue; fi
                backup "$dst"
                if dry; then echo "[dry-run] render $rel → ${dst#"$HOME"/}"
                elif rm -f "$dst" && sed "s|@HOME@|$HOME|g" "$src" > "$dst"; then manifest render "$dst" "$rel"
                else soft_fail "$(t "Không tạo được") ~/${dst#"$HOME"/}"; fi ;;
            *)
                [ "$(readlink "$dst" 2>/dev/null)" = "$src" ] && continue
                backup "$dst"
                if run ln -s "$src" "$dst"; then manifest link "$dst"; else soft_fail "$(t "Không liên kết được") ~/$rel"; fi ;;
        esac
    done < <(find "$DOT_REPO/home" -type f -print0)
    return 0
}

# the graphics card's maker: nvidia | amd | intel | none (lib/detect.sh)
# every GPU maker (a laptop: integrated + discrete), and the main one (the discrete: nvidia > amd > intel)
gpu_vendors() { bash "$DOT/lib/detect.sh" | awk -F'\t' '$1 == "gpu" { print $2 }'; }
# The Vulkan driver of this card, for what needs a vulkan-driver (the gaming meta, chatgpt-desktop):
# radeon / intel, nothing with NVIDIA (nvidia-utils is one), lavapipe (vulkan-swrast) on a card not
# recognised (GPU=none, a VM's virtio) — else pacman --noconfirm picks the first provider, mesa-git, which
# conflicts with mesa (audit 5 R3#3, audit 10 R3#2). "lib32": its 32-bit one too.
vulkan_pkgs() {
    local g="${GPU:-auto}" vs=() p
    if [ "$g" = auto ]; then mapfile -t vs < <(gpu_vendors); else vs=("$g"); fi
    case " ${vs[*]} " in
        *" nvidia "*) return 0 ;;
        *" amd "*) p=vulkan-radeon ;;
        *" intel "*) p=vulkan-intel ;;
        *) p=vulkan-swrast ;;
    esac
    echo "$p"
    [ "${1:-}" != lib32 ] || echo "lib32-$p"
}
gpu_vendor() { gpu_vendors | head -n1; }
has_nvidia() { [ "$(gpu_vendor)" = nvidia ]; }
