#!/usr/bin/env bash
DOT="${DOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
DOT_REPO="${DOT_REPO:-$DOT}"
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
# shellcheck source=i18n.sh
declare -F t >/dev/null || . "$DOT/lib/i18n.sh"
BACKUP="${BACKUP:-$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)}"

info() { printf '==> %s\n' "$(t "$@")"; }
warn() { printf '!!  %s\n' "$(t "$@")" >&2; }
soft_fail() { local m; m="$(t "$@")"; printf '!!  %s\n' "$m" >&2; [ -n "${DOT_WARNFILE:-}" ] && printf '%s\n' "$m" >> "$DOT_WARNFILE"; return 0; }
expand_vars() {
    local s="$1" out="" re='^([^$]*)\$(\{([A-Za-z_][A-Za-z0-9_]*)\}|([A-Za-z_][A-Za-z0-9_]*))(.*)$' n
    while [[ "$s" =~ $re ]]; do
        n="${BASH_REMATCH[3]:-${BASH_REMATCH[4]}}"
        out+="${BASH_REMATCH[1]}${!n-}"; s="${BASH_REMATCH[5]}"
    done
    printf '%s' "$out$s"
}
dry() { [ "${DOT_DRY:-0}" = 1 ]; }
plan() { [ -n "${DOT_PLAN:-}" ] && printf '%s\n' "$(IFS=$'\t'; echo "$*")" >> "$DOT_PLAN"; return 0; }
run() { if dry; then echo "[dry-run] $*"; else "$@"; fi; }
as_root() { if dry; then echo "[dry-run] sudo $*"; elif [ "${1:-}" = pacman ]; then shift; pacman_wait "$@"; else sudo "$@"; fi; }
PACMAN_LOCK="${PACMAN_LOCK:-/var/lib/pacman/db.lck}"
pacman_wait() {
    local n=0 said=0 max="${PACMAN_WAIT_MAX:-300}" rc e
    e="$(mktemp)" || { sudo pacman "$@"; return; }
    while :; do
        while [ -e "$PACMAN_LOCK" ] && [ "$n" -lt "$max" ]; do
            [ $said = 1 ] || { info "$(t "pacman đang bận (một tiến trình khác giữ khoá) — chờ…")"; said=1; }
            sleep "${PACMAN_LOCK_POLL:-2}"; n=$((n + 1))
        done
        sudo pacman "$@" 2> "$e"; rc=$?
        cat -- "$e" >&2
        if [ $rc = 0 ] || [ "$n" -ge "$max" ] || ! { [ -e "$PACMAN_LOCK" ] || grep -qF db.lck "$e"; }; then rm -f -- "$e"; return $rc; fi
        n=$((n + 1)); sleep "${PACMAN_LOCK_POLL:-2}"
    done
}
root_append() {
    backup_root "$1" || { cant_backup "$1"; return 1; }
    if dry; then echo "[dry-run] $1 += $2"; return 0; fi
    local gap=""; [ -z "$(sudo tail -c1 -- "$1" 2>/dev/null)" ] || gap=$'\n'
    printf '%s%s\n' "$gap" "$2" | sudo tee -a "$1" >/dev/null
}
cant_backup() { warn "Không sao lưu được %1 — giữ nguyên, không ghi đè" "$1"; }
progress() { echo "@progress $1 $2 $(t "${*:3}")"; }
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
# shellcheck source=trust.sh
. "$(dirname "${BASH_SOURCE[0]}")/trust.sh"

pkgs() { sed -e 's/#.*//' "$DOT/packages/$1.txt" | awk 'NF {print $1}'; }
picked() {
    local group="$1" sel="${2-all}"
    if [ "$sel" = all ]; then pkgs "$group"; return; fi
    pkgs "$group" | while read -r p; do [[ " $sel " == *" $p "* ]] && echo "$p"; done
}

pkg_install() {
    [ $# -gt 0 ] || return 0
    if dry; then echo "[dry-run] pkg_install $*"; return 0; fi
    local p repo=() aur=() rc=0
    for p in "$@"; do
        if pacman -Sp --print-format %n -- "$p" >/dev/null 2>&1; then repo+=("$p"); else aur+=("$p"); fi
    done
    repo_install "${repo[@]}" || rc=1
    [ ${#aur[@]} -gt 0 ] || return $rc
    local bad=(); AUR_UNREVIEWED=()
    for p in "${aur[@]}"; do aur_build "$p" || bad+=("$p"); done
    if [ ${#bad[@]} -gt 0 ] && { net_wait; [ $? = 0 ]; }; then
        aur=("${bad[@]}"); bad=()
        for p in "${aur[@]}"; do aur_build "$p" || bad+=("$p"); done
    fi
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
    net_wait; [ $? = 0 ] && { as_root pacman -S --needed --noconfirm -- "$@" && return 0; }
    local p bad=()
    for p in "$@"; do
        pacman -Qq -- "$p" >/dev/null 2>&1 && continue
        as_root pacman -S --needed --noconfirm -- "$p" || bad+=("$p")
    done
    [ ${#bad[@]} -eq 0 ] || { warn "Không cài được: %1" "${bad[*]}"; return 1; }
}
aur_build() {
    local name="$1" asdeps="${2:-}" depth="${AUR_DEPTH:-0}"
    dry && { echo "[dry-run] aur_build $name${AUR_REPLACE:+ (thay ${AUR_REPLACE})}"; return 0; }
    [ "${AUR_REBUILD:-0}" = 1 ] || { pacman -Qq 2>/dev/null | grep -qx -- "$name" && return 0; }
    [[ "$name" =~ ^[a-zA-Z0-9@_+][a-zA-Z0-9@._+-]*$ ]] || { warn "AUR: tên gói lạ: %1" "$name"; return 1; }
    [ "$depth" -lt 4 ] || { warn "AUR: %1 — phụ thuộc AUR lồng quá sâu" "$name"; return 1; }
    command -v paru >/dev/null || as_root pacman -S --needed --noconfirm paru || return 1
    local w rc=1
    mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}" && w="$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/hoangducdt-aur.XXXXXX")" || return 1
    ( cd "$w" && untrusted paru -G -- "$name" >/dev/null ) && _aur_build_in "$w" "$name" "$asdeps" "$depth" && rc=0
    rm -rf -- "$w"
    [ $rc = 0 ] || [[ " ${AUR_UNREVIEWED[*]-} " == *" $name "* ]] || warn "$(t "AUR: không build/cài được %1" "$name")"
    return $rc
}
AUR_APPROVED="${AUR_APPROVED:-${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/aur-approved.tsv}"
aur_hash() { (cd "$1" && find . -path ./.git -prune -o -type f -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum) | sha256sum | cut -d' ' -f1; }
aur_approved() { grep -qxF "$1"$'\t'"$2" "$AUR_APPROVED" 2>/dev/null; }
aur_review_on() {
    [ "${AUR_REVIEW:-no}" = yes ] || grep -qx 'AUR_REVIEW=yes' "${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/options.env" 2>/dev/null
}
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
    while IFS= read -r f; do
        [ -f "$f" ] && [ "$(pacman -Qqp -- "$f" 2>/dev/null)" = "$name" ] && { pkg="$f"; break; }
    done < <(cd "$d" && untrusted makepkg --packagelist 2>/dev/null)
    [ -n "$pkg" ] || { warn "AUR: %1 — không thấy gói đã build" "$name"; _aur_rm_make "${mk[@]}"; return 1; }
    local rp=() r
    if [ "$depth" = 0 ]; then for r in ${AUR_REPLACE:-}; do pacman -Qq -- "$r" >/dev/null 2>&1 && rp+=("$r"); done; fi
    if [ ${#rp[@]} -gt 0 ]; then as_root pacman -Rdd --noconfirm -- "${rp[@]}" || { _aur_rm_make "${mk[@]}"; return 1; }; fi
    if ! as_root pacman -U --noconfirm ${asdeps:+--asdeps} -- "$pkg"; then
        [ ${#rp[@]} -eq 0 ] || as_root pacman -S --noconfirm -- "${rp[@]}" || warn "AUR: %1 không cài được và không cài lại được %2 — cài tay: sudo pacman -S %2" "$name" "${rp[*]}"
        _aur_rm_make "${mk[@]}"; return 1
    fi
    _aur_rm_make "${mk[@]}"
}
_aur_rm_make() { local p; for p in "$@"; do as_root pacman -Rns --noconfirm -- "$p" >/dev/null 2>&1 || :; done; }
net_wait() {
    local i n=$(( ${DOT_NET_WAIT:-30} / 5 + 1 ))
    for ((i = 0; i < n; i++)); do
        curl -fsI --max-time 5 -o /dev/null "${DOT_NET_HOST:-https://archlinux.org}" 2>/dev/null && { [ $i = 0 ] && return 2; return 0; }
        [ $i -lt $((n - 1)) ] && sleep 5
    done
    return 1
}
pkg_remove_present() {
    local present=() p
    local installed; installed="$(pacman -Qq 2>/dev/null)"
    for p in "$@"; do grep -qx -- "$p" <<< "$installed" && present+=("$p"); done
    [ ${#present[@]} -gt 0 ] || return 0
    info "Gỡ: %1" "${present[*]}"
    as_root pacman -Rns --noconfirm "${present[@]}" && return 0
    for p in "${present[@]}"; do as_root pacman -Rns --noconfirm "$p" || warn "Giữ lại %1 (gói khác còn cần)" "$p"; done
    return 0
}

manifest() { dry && return 0; mkdir -p "$BACKUP" && printf '%s\n' "$(IFS=$'\t'; echo "$*")" >> "$BACKUP/manifest.tsv"; }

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

backup() {
    local p="$1"
    if [ -e "$p" ] || [ -L "$p" ]; then
        run mkdir -p "$BACKUP/$(dirname "${p#"$HOME"/}")" && manifest home "$p" \
            && run mv "$p" "$BACKUP/${p#"$HOME"/}" || { soft_fail "Không sao lưu được %1 — giữ nguyên, không ghi đè" "$p"; return 1; }
    fi
}

home_merge() {
    local f="$1" real="$2" tmp="$3" keep="$BACKUP/${1#"$HOME"/}"
    if ! noted merged "$f"; then
        mkdir -p "$(dirname "$keep")" && cp -- "$real" "$keep.merged-from" && manifest merged "$f" \
            || { rm -f -- "$tmp"; soft_fail "Không sao lưu được %1 — giữ nguyên, không ghi đè" "$f"; return 1; }
    fi
    chmod --reference="$real" -- "$tmp" 2>/dev/null
    cp -- "$tmp" "$keep.merged-after" && mv -f -- "$tmp" "$real"
}

system_dir() {
    case "$1" in
        /|/etc|/etc/*|/usr|/usr/*|/bin|/bin/*|/sbin|/sbin/*|/lib|/lib/*|/lib64|/lib64/*|/boot|/boot/*|/efi|/efi/*) return 0 ;;
        /proc|/proc/*|/sys|/sys/*|/dev|/dev/*|/var|/var/*|/root|/root/*|/tmp|/tmp/*|/opt|/opt/*) return 0 ;;
        /run/media/*) return 1 ;;
        /run|/run/*) return 0 ;;
    esac
    return 1
}

backup_root() {
    local f="$1"
    if dry; then echo "[dry-run] $(t "sao lưu %1" "$f")"; plan file "$f"; return 0; fi
    grep -qsF "root	$f	" "$BACKUP/manifest.tsv" && return 0
    if sudo test -e "$f"; then
        local dst="$BACKUP/root$f" mode sum
        mode="$(sudo stat -Lc %a -- "$f")" && sum="$(sudo sha256sum -- "$f")" || return 1
        # shellcheck disable=SC2024
        mkdir -p "$(dirname "$dst")" && rm -f -- "$dst" && (umask 077; sudo cat -- "$f" > "$dst") \
            && chmod "$mode" -- "$dst" && ledger_note "${sum%% *}" "$mode" "$f" \
            && manifest root "$f" saved
    else
        local p miss=()
        p="$(dirname "$f")"
        while [[ "$p" == /*/* ]] && ! sudo test -e "$p"; do miss=("$p" "${miss[@]}"); p="$(dirname "$p")"; done
        for p in "${miss[@]}"; do noted rootnewdir "$p" || manifest rootnewdir "$p"; done
        ledger_note new - "$f" && manifest root "$f" new
    fi
}
backup_root_link() {
    local f="$1" to
    sudo test -L "$f" || { backup_root "$f"; return; }
    if dry; then echo "[dry-run] $(t "sao lưu %1" "$f")"; plan file "$f"; return 0; fi
    grep -qsF "root	$f	" "$BACKUP/manifest.tsv" && return 0
    to="$(sudo readlink -- "$f")" && [ -n "$to" ] && ledger_note link "$to" "$f" && manifest root "$f" link
}
root_after() {
    dry && return 0
    local f sum
    while IFS=$'\t' read -r _ f _; do
        sum="$(sudo sha256sum -- "$f" 2>/dev/null)" || continue
        ledger_note after "${sum%% *}" "$f"
    done < <(grep -s '^root	' "$BACKUP/manifest.tsv")
}
ledger_note() {
    local L; L="$(root_ledger)"
    sudo mkdir -p -m 0700 -- "$(dirname "$L")" && sudo chmod 0700 -- "$(dirname "$L")" \
        && printf '%s\t%s\t%s\n' "$1" "$2" "$3" | sudo tee -a -- "$L" >/dev/null && sudo chmod 0600 -- "$L"
}
root_dir_note() {
    local d="$1"
    if dry; then echo "[dry-run] $(t "sao lưu %1" "$d")"; plan dir "$d"; return 0; fi
    grep -qsF "rootdir	$d	" "$BACKUP/manifest.tsv" && return 0
    if sudo test -d "$d"; then mkdir -p "$BACKUP/root$(dirname "$d")" \
        && sudo tar -C "$(dirname "$d")" -cf - -- "$(basename "$d")" | tar -C "$BACKUP/root$(dirname "$d")" -xf - --no-same-owner \
        && manifest rootdir "$d" saved
    else manifest rootdir "$d" new; fi
}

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
nm_note_change() {
    local f; f="$(nmcli -t -f NAME,FILENAME con show 2>/dev/null | awk -F: -v n="$1" '$1 == n { sub(/^[^:]*:/, ""); print; exit }')"
    [ -z "$f" ] || backup_root "$f" || { cant_backup "$f"; return 1; }
}
nm_note_new() {
    dry && { plan nm "$1"; return 0; }
    local u; u="$(nmcli -g connection.uuid con show "$1" 2>/dev/null)"
    [ -n "$u" ] && manifest nm "$u"
    return 0
}

root_write() {
    local f="$1"
    backup_root "$f" || { cat >/dev/null; cant_backup "$f"; return 1; }
    if dry; then cat >/dev/null; echo "[dry-run] $(t "ghi %1" "$f")"; return 0; fi
    sudo mkdir -p "$(dirname "$f")" && sudo tee "$f" >/dev/null
}

. "$(dirname "${BASH_SOURCE[0]}")/uiscale.sh"

real_parent() {
    local p; p="$(dirname "$1")"
    while [ ! -d "$p" ] && [ "$p" != / ]; do p="$(dirname "$p")"; done
    printf '%s' "$p"
}
data_dir_safe() {
    local d="$1" mp
    case "$d" in
        /|/home|/home/*/|/mnt|/media|/run/media|/run/media/*) return 1 ;;
        /usr|/usr/*|/etc|/etc/*|/bin|/bin/*|/sbin|/sbin/*|/lib|/lib/*|/lib64|/lib64/*|/boot|/boot/*|/efi|/efi/*) return 1 ;;
        /proc|/proc/*|/sys|/sys/*|/dev|/dev/*|/run|/run/*|/var|/var/*|/root|/root/*|/tmp) return 1 ;;
    esac
    [ "$d" = "${HOME%/}" ] && return 1
    [[ "$d" =~ ^/home/[^/]+$ ]] && return 1
    [[ "$d" =~ ^/(mnt|media)/[^/]+$ ]] && return 1
    mp="$(findmnt -n -o TARGET --target "$d" 2>/dev/null)"
    [ -n "$mp" ] && [ "$mp" = "$d" ] && return 1
    return 0
}

next_step() {
    local id="$1" f="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/next-steps"
    [[ "$id" =~ ^[a-z0-9-]+$ ]] || { warn "next_step: id lạ: %1" "$id"; return 1; }
    dry && { echo "[dry-run] next_step $id"; return 0; }
    mkdir -p "$(dirname "$f")" && touch "$f" && { grep -qxF "$id" "$f" || echo "$id" >> "$f"; }
}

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

autostart_add() {
    local id="$1" cmd="$2" f="$HOME/.config/niri/cfg/autostart.local.kdl" line
    line="spawn-sh-at-startup \"for i in \$(seq 60); do busctl --user status org.kde.StatusNotifierWatcher >/dev/null 2>&1 && break; sleep 1; done; $cmd\" // $id"
    if dry; then echo "[dry-run] autostart.local.kdl += $id: $line"; return 0; fi
    mkdir -p "$(dirname "$f")"
    grep -q " // $id\$" "$f" 2>/dev/null || noted autostart "$id" || manifest autostart "$id"
    lines_set "$f" "$id" "$line"
}

niri_fill_includes() {
    local dir="$HOME/.config/niri" inc f
    [ -f "$dir/config.kdl" ] || return 0
    while IFS= read -r inc; do
        f="$dir/${inc#./}"
        [ -e "$f" ] && continue
        if dry; then echo "[dry-run] tạo $f (trống)"; else mkdir -p "$(dirname "$f")" && printf '// (trống — được include bởi config.kdl)\n' > "$f"; fi
    done < <(sed -nE 's/^[[:space:]]*include[[:space:]]+"([^"]+)".*/\1/p' "$dir/config.kdl")
}
drop_dead_links() {
    local l
    while IFS= read -r -d '' l; do
        [ -e "$l" ] && continue
        case "$(readlink "$l")" in "$DOT_REPO/home/"*) run rm -f "$l" ;; esac
    done < <(find "$HOME/.config" "$HOME/.local" -maxdepth 6 -type l -print0 2>/dev/null)
}

link_home() {
    local src rel dst
    while IFS= read -r -d '' src; do
        rel="${src#"$DOT_REPO/home/"}"; dst="$HOME/$rel"
        grep -qxF "$rel" "$DOT_REPO/home.local" 2>/dev/null && continue
        case "$(realpath -m -- "$(dirname "$dst")")/" in "$(realpath -m -- "$DOT_REPO/home")"/*) continue ;; esac
        run mkdir -p "$(dirname "$dst")"
        if grep -qxF "$rel" "$DOT_REPO/home.copy" 2>/dev/null; then
            local state="${DOT_STATE:-$HOME/.local/state/hoangducdt-dot}"
            local copied="$state/copied.list" base="$state/copied/$rel"
            if [ ! -L "$dst" ] && [ -e "$dst" ] && grep -qxF "$rel" "$copied" 2>/dev/null; then
                if [ -f "$base" ] && [ -f "$dst" ] && ! cmp -s "$src" "$base" && cmp -s "$dst" "$base"; then
                    info "$(t "%1: bạn chưa sửa, cập nhật theo bản mới trong repo (bản cũ: %2)" "$dst" "$base.prev")"
                    dry || { cp -- "$src" "$dst.dot-new" && mv -f -- "$dst.dot-new" "$dst" && mv -f "$base" "$base.prev" && cp -- "$src" "$base"; } || soft_fail "$(t "Không chép được") ~/$rel"
                elif ! cmp -s "$src" "${base}" && { [ -f "$base" ] || ! cmp -s "$src" "$dst"; }; then
                    if [ -f "$base" ]; then info "$(t "%1: repo có bản mới (bản của bạn giữ nguyên). Xem thay đổi: %2" "$dst" "diff -u $base.prev $src")"
                    else info "$(t "%1: khác bản trong repo (bản của bạn giữ nguyên). So sánh: %2" "$dst" "diff -u $dst $src")"; fi
                    dry || { mkdir -p "$(dirname "$base")" && { [ ! -f "$base" ] || mv -f "$base" "$base.prev"; } && cp -- "$src" "$base"; }
                elif [ ! -f "$base" ] && ! dry; then mkdir -p "$(dirname "$base")" && cp -- "$src" "$base"
                fi
                continue
            fi
            if [ -L "$dst" ] && [[ "$(readlink "$dst")" == "$DOT_REPO/home/"* ]]; then run rm -f "$dst"; else backup "$dst" || continue; fi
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
                if [ ! -L "$dst" ] && [ -f "$dst" ] && cmp -s <(sed "s|@HOME@|$HOME|g" "$src") "$dst"; then continue; fi
                backup "$dst" || continue
                if dry; then echo "[dry-run] render $rel → ${dst#"$HOME"/}"
                elif rm -f "$dst" && sed "s|@HOME@|$HOME|g" "$src" > "$dst"; then manifest render "$dst" "$rel"
                else soft_fail "$(t "Không tạo được") ~/${dst#"$HOME"/}"; fi ;;
            *)
                [ "$(readlink "$dst" 2>/dev/null)" = "$src" ] && continue
                backup "$dst" || continue
                if run ln -s "$src" "$dst"; then manifest link "$dst"; else soft_fail "$(t "Không liên kết được") ~/$rel"; fi ;;
        esac
    done < <(find "$DOT_REPO/home" -type f -print0)
    return 0
}

gpu_vendors() { bash "$DOT/lib/detect.sh" | awk -F'\t' '$1 == "gpu" { print $2 }'; }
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
