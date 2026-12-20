#!/usr/bin/env bash
# Undo one install run from its manifest (lib/common.sh `manifest`), newest change first:
#   scripts/restore.sh [<run, e.g. 20260101-120000>] [--dry-run]   (default: the latest run)
# Home files moved aside come back, links into the repo go, files the installer wrote (gen) go, system files are put back (or removed
# when the run created them). Packages stay installed (remove them with pacman if wanted).
set -uo pipefail
DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# messages in the installer's language (DOT_LANG, set by install.sh --lang; else $LANG)
# shellcheck source=../lib/i18n.sh
. "$DOT/lib/i18n.sh"
# shellcheck source=../lib/rootpaths.sh
. "$DOT/lib/rootpaths.sh"
say() { t "$@"; echo; }
dry=0 run=""
for a in "$@"; do case "$a" in --dry-run|-n) dry=1 ;; *) run="$a" ;; esac; done
base="$HOME/.dotfiles-backup"
if [ -z "$run" ]; then
    for d in "$base"/[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]; do [ -d "$d" ] && run="${d##*/}"; done
fi
B="$base/$run"
[ -n "$run" ] && [ -f "$B/manifest.tsv" ] || { say "Không có bản sao lưu nào có danh sách thay đổi (%1)" "$B" >&2; exit 1; }
do_() { if [ $dry = 1 ]; then echo "[dry-run] $*"; else "$@"; fi; }
# restored in full already (marker below): a second restore would take the user's own files, put
# back the first time, for "changed since install" (audit 3 R1#1)
if [ -f "$B/restored" ]; then say "Lần cài %1 đã được khôi phục (%2) — không làm lại." "$run" "$(cat "$B/restored")"; exit 0; fi
say "Khôi phục lần cài %1" "$run"
# the password asked once, first (not in the middle of the output), when something needs root
if [ $dry = 0 ] && grep -qE '^(root|rootdir|rootnewdir|svc|group|shell|ufw|ufwstate|nm|mkdir|dotnetdir)'$'\t' "$B/manifest.tsv"; then
    say "Khôi phục cần quyền quản trị (sudo) — nhập mật khẩu một lần:"; sudo -v || exit 1
    trap 'sudo -k 2>/dev/null' EXIT     # (the ticket ends with the restore — R2#12)
fi
fail=0 nm=0
# a path whose own file the run moved aside (a "home" line) and that is back already: what is there
# now is the user's, never "a copy changed since install" (a rerun after a partial restore)
original_back() { grep -qxF "home"$'\t'"$1" "$B/manifest.tsv" && ! [ -e "$B/${1#"$HOME"/}" ] && ! [ -L "$B/${1#"$HOME"/}" ]; }
refuse() { say "Bỏ qua dòng lạ trong danh sách thay đổi: %1 %2" "$1" "$2" >&2; fail=1; }
# A saved system file put back only as root recorded it when saving (backup_root: sha256 + mode in
# a folder of root's, lib/rootpaths.sh root_ledger). The copy in ~ is the user's: a program under
# this account could swap in a setuid program or a pacman hook root then runs (audit 5 R2#2). Root
# reads it into a file of its own, checks that and installs that; never an s/t bit, never written
# by group/others.
ledger=""; [[ "$run" =~ ^[A-Za-z0-9._-]+$ && "$run" != . && "$run" != .. ]] && ledger="$(root_ledger "$run")"
# what root recorded for a line (its ledger): "svc <unit>" → the state before, "new <path>" → "-";
# nothing → the manifest line is the user's alone and is refused (audit 6 R2#M2)
root_rec() { [ -n "$ledger" ] && sudo cat -- "$ledger" 2>/dev/null | awk -F'\t' -v k="$1" -v p="$2" '$1 == k && $3 == p { print $2; exit }'; }
root_put() {
    local src="$1" path="$2" rec sum mode tmp ok=1
    rec="$([ -n "$ledger" ] && sudo cat -- "$ledger" 2>/dev/null | awk -F'\t' -v p="$path" '$3 == p { print $1 "\t" $2; exit }')"
    sum="${rec%%$'\t'*}" mode="${rec#*$'\t'}"
    if ! [[ "$sum" =~ ^[0-9a-f]{64}$ && "$mode" =~ ^[0-7]{3,4}$ ]]; then
        say "Không có dấu kiểm của root cho bản sao — giữ nguyên tệp hiện tại: %1" "$path" >&2; return 1
    fi
    tmp="$(sudo mktemp)" || return 1
    # shellcheck disable=SC2024  # (meant: this user reads its copy, root writes its own file)
    if sudo tee -- "$tmp" < "$src" >/dev/null && [ "$(sudo sha256sum -- "$tmp" | cut -d' ' -f1)" = "$sum" ]; then
        sudo install -m "$(printf '%o' $((8#$mode & 8#755)))" -o root -g root -- "$tmp" "$path" || ok=0
    else say "Bản sao đã bị đổi sau khi sao lưu — giữ nguyên tệp hiện tại: %1" "$path" >&2; ok=0; fi
    sudo rm -f -- "$tmp"
    [ $ok = 1 ]
}
while IFS=$'\t' read -r kind path how; do
    case "$kind" in
        # a copy from the repo: removed when unchanged; changed since → kept aside (path.da-sua)
        copy) rel="${path#"$HOME"/}"
              if [ -f "$path" ] && ! [ -L "$path" ] && ! original_back "$path"; then
                  if cmp -s "$path" "${DOT_REPO:-$DOT}/home/$rel"; then do_ rm -f "$path" || fail=1
                  else say "Đã sửa sau khi cài, giữ lại: %1" "$path.da-sua" >&2; do_ mv "$path" "$path.da-sua" || fail=1; fi
              fi
              st="${DOT_STATE:-$HOME/.local/state/hoangducdt-dot}"
              [ $dry = 1 ] || { sed -i "\|^$rel\$|d" "$st/copied.list" 2>/dev/null; rm -f "$st/copied/$rel" "$st/copied/$rel.prev"; } ;;
        # rendered from a template: removed when still as rendered; changed since → kept aside
        render) if [ -f "$path" ] && ! [ -L "$path" ] && ! original_back "$path"; then
                    if cmp -s "$path" <(sed "s|@HOME@|$HOME|g" "${DOT_REPO:-$DOT}/home/$how" 2>/dev/null); then do_ rm -f "$path" || fail=1
                    else say "Đã sửa sau khi cài, giữ lại: %1" "$path.da-sua" >&2; do_ mv "$path" "$path.da-sua" || fail=1; fi
                fi ;;
        # a small file the installer wrote itself (lib/common.sh home_gen): removed when still as written
        gen) if [[ "$path" == "$HOME"/* ]] && [ -f "$path" ] && ! [ -L "$path" ]; then
                 if cmp -s "$path" "$B/gen/${path#"$HOME"/}"; then do_ rm -f "$path" || fail=1
                 else say "Đã sửa sau khi cài, giữ lại: %1" "$path.da-sua" >&2; do_ mv "$path" "$path.da-sua" || fail=1; fi
             fi ;;
        link) if [ -L "$path" ] && [[ "$(readlink "$path")" == "${DOT_REPO:-$DOT}/home/"* ]]; then do_ rm -f "$path" || fail=1; fi ;;
        home) src="$B/${path#"$HOME"/}"
              if [ -e "$src" ] || [ -L "$src" ]; then
                  if [ -e "$path" ] || [ -L "$path" ]; then say "Bỏ qua (đã có file khác): %1" "$path" >&2
                  else do_ mkdir -p "$(dirname "$path")" && do_ mv "$src" "$path" || fail=1; fi
              fi ;;
        # a file of the user's merged with ours (Claude Code settings): the one from before, written
        # through a symlink (audit 4 R1#M5)
        merged) src="$B/${path#"$HOME"/}.merged-from"
                if [[ "$path" == "$HOME"/* ]] && [ -f "$src" ] && ! [ -L "$src" ]; then do_ cp -- "$src" "$path" || fail=1
                else refuse "$kind" "$path"; fi ;;
        # (the copies in the backup belong to the user — the system's own files are root's again,
        # their content and mode as root recorded them: root_put)
        # only the paths the modules write (lib/rootpaths.sh); the saved copy a plain file, read by this
        # user and written by root — never a link root would follow (audit 4 R2#6)
        root) src="$B/root$path"
              if ! root_path_ok "$path"; then refuse "$kind" "$path"
              elif [ "$how" = saved ]; then
                  if ! [ -f "$src" ] || [ -L "$src" ]; then refuse "$kind" "$path"
                  elif [ $dry = 1 ]; then echo "[dry-run] $path ← $src"
                  else root_put "$src" "$path" || fail=1; fi
              # (root's ledger is read with sudo: not in a dry run, as for the saved files above)
              elif [ $dry = 0 ] && [ "$(root_rec new "$path")" != - ]; then refuse "$kind" "$path"
              else do_ sudo rm -f -- "$path" || fail=1; fi
              [[ "$path" == /etc/NetworkManager/* ]] && nm=1 ;;
        # the rest is run with sudo: each value checked first (the manifest is a file of this user's)
        svc)  if ! [[ "$path" =~ ^[A-Za-z0-9@._-]+$ ]] || { [ $dry = 0 ] && [ "$(root_rec svc "$path")" != "$how" ]; }; then refuse "$kind" "$path"
              elif [ "$how" = enabled ]; then do_ sudo systemctl enable "$path" || fail=1
              elif [[ "$how" =~ ^(disabled|not-found)$ ]]; then do_ sudo systemctl disable "$path" || fail=1; fi ;;
        group) if [[ "$path" =~ ^[a-z_][a-z0-9_-]*$ ]] && ! [[ "$path" =~ ^(wheel|root|sudo|adm)$ ]]; then do_ sudo gpasswd -d "$USER" "$path" || fail=1
               else refuse "$kind" "$path"; fi ;;
        shell) if grep -qxF -- "$path" /etc/shells 2>/dev/null && [ -x "$path" ]; then do_ sudo chsh -s "$path" "$USER" || fail=1
               elif [[ "$path" =~ ^/[A-Za-z0-9/._-]+$ ]]; then say "Shell cũ không còn (%1) — giữ shell hiện tại" "$path" >&2
               else refuse "$kind" "$path"; fi ;;
        ufw)  if [[ "$path" =~ ^[A-Za-z0-9./:\ ]+$ ]]; then
                  # shellcheck disable=SC2086  # (the rule's words, checked above)
                  do_ sudo ufw delete allow $path || fail=1
              else refuse "$kind" "$path"; fi ;;
        ufwstate) [ "$path" = inactive ] && { do_ sudo ufw disable || fail=1; } ;;
        # a system folder made for a new file (lib/common.sh backup_root): removed when empty again —
        # rmdir only (never a folder with something in it), under the system's own folders only
        rootnewdir) if [[ "$path" =~ ^/(etc|usr|boot)/[A-Za-z0-9._/+@-]+$ ]] && ! [[ "$path" =~ (^|/)\.\.?(/|$) || "$path" == *//* || "$path" == */ ]]; then
                        do_ sudo rmdir --ignore-fail-on-non-empty -- "$path" 2>/dev/null || fail=1
                    else refuse "$kind" "$path"; fi ;;
        # Microsoft's SDK 10.0.4xx the dev module put beside Arch's (60-dev.sh): only when root's own list
        # names it, never a folder a package owns; its sdk-manifests band goes with it (audit 11 R3#2)
        dotnetdir) d=/usr/share/dotnet mk=/usr/share/dotnet/.hoangducdt-dot-sdk10
                   if ! [[ "$path" =~ ^/usr/share/dotnet/sdk/10\.0\.[0-9]+$ ]]; then refuse "$kind" "$path"
                   elif [ $dry = 1 ]; then echo "[dry-run] rm -r $path"
                   elif ! sudo grep -qxF -- "${path#"$d"/}" "$mk" 2>/dev/null || pacman -Qqo -- "$path" >/dev/null 2>&1; then refuse "$kind" "$path"
                   else
                       # shellcheck disable=SC2016  # run by bash -c: expanded there
                       sudo bash -c 'set -eu; d="$1" mk="$2"
                           while IFS= read -r rel; do
                               [[ "$rel" =~ ^(sdk|sdk-manifests)/10\.0\.[0-9]+$ ]] || continue
                               [ -L "$d/$rel" ] || pacman -Qqo -- "$d/$rel" >/dev/null 2>&1 || rm -rf -- "${d:?}/$rel"
                           done < "$mk"; rm -f -- "$mk"' restore-dotnet "$d" "$mk" || fail=1
                   fi ;;
        # a mount point the install made: removed when still empty (a drive mounted / files in it: kept)
        mkdir) if [[ "$path" =~ ^/(mnt|media)/[^/]+ ]] && [[ "$path" != */..* ]]; then
                   mountpoint -q "$path" 2>/dev/null || do_ sudo rmdir --ignore-fail-on-non-empty -- "$path" 2>/dev/null
               else refuse "$kind" "$path"; fi ;;
        # a program started at login (autostart_add): its line taken out of this user's niri file
        autostart) f="$HOME/.config/niri/cfg/autostart.local.kdl"
                   if ! [[ "$path" =~ ^[a-z0-9-]+$ ]]; then refuse "$kind" "$path"
                   elif grep -q " // $path\$" "$f" 2>/dev/null; then
                       if [ $dry = 1 ]; then echo "[dry-run] autostart.local.kdl -= $path"
                       else { grep -v " // $path\$" "$f"; } > "$f.new"; mv -- "$f.new" "$f" || fail=1; fi
                   fi ;;
        nm)   if [[ "$path" =~ ^[0-9a-fA-F-]{36}$ ]]; then do_ sudo nmcli con delete uuid "$path" || fail=1; nm=1
              else refuse "$kind" "$path"; fi ;;
        rootdir) if ! [[ "$path" =~ ^/usr/share/sddm/themes/[A-Za-z0-9._-]+$ ]] || [[ "$path" == */.. || "$path" == */. ]]; then refuse "$kind" "$path"
                 # (packed by this user, unpacked by root in a folder of its own without the saved
                 # permissions, put in place only with nothing but files and folders — no link, FIFO,
                 # device — and no s bit or write for group/others: audit 4 R2#6, audit 5 R2#2)
                 elif [ "$how" = saved ]; then
                     if [ $dry = 1 ]; then echo "[dry-run] $path ← $B/root$path"
                     elif t="$(sudo mktemp -d)" && tar -C "$B/root$(dirname "$path")" -cf - -- "$(basename "$path")" | sudo tar -C "$t" -xf - --no-same-owner --no-same-permissions \
                         && [ -z "$(sudo find "$t" ! -type f ! -type d -print -quit)" ] && sudo chmod -R u-s,g-s,o-t,go-w -- "$t"; then
                         sudo rm -rf -- "$path" && sudo mv -- "$t/$(basename "$path")" "$path" && sudo chown -R root:root -- "$path" || fail=1
                         sudo rm -rf -- "$t"
                     else refuse "$kind" "$path"; [ -n "${t:-}" ] && sudo rm -rf -- "$t"; fi
                 else do_ sudo rm -rf "$path" || fail=1; fi ;;
    esac
done < <(tac "$B/manifest.tsv")
[ $nm = 1 ] && { do_ sudo nmcli con reload || fail=1; }
[ $dry = 1 ] || [ $fail != 0 ] || date '+%F %T' > "$B/restored"
# (undoing an --update, lib/update.sh: only the shell and home links — nothing to reboot for)
[ -n "${DOT_ROLLBACK:-}" ] || say "Xong. Chạy: sudo systemctl daemon-reload; khởi động lại để áp dụng fstab/SDDM/mạng. Gói đã cài vẫn giữ nguyên."
exit $fail
