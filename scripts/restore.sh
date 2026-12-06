#!/usr/bin/env bash
# Undo one install run from its manifest (lib/common.sh `manifest`), newest change first:
#   scripts/restore.sh [<run, e.g. 20260101-120000>] [--dry-run]   (default: the latest run)
# Home files moved aside come back, links into the repo go, system files are put back (or removed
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
if [ $dry = 0 ] && grep -qE '^(root|rootdir|rootnewdir|svc|group|shell|ufw|ufwstate|nm|mkdir)'$'\t' "$B/manifest.tsv"; then
    say "Khôi phục cần quyền quản trị (sudo) — nhập mật khẩu một lần:"; sudo -v || exit 1
    trap 'sudo -k 2>/dev/null' EXIT     # (the ticket ends with the restore — R2#12)
fi
fail=0 nm=0
# a path whose own file the run moved aside (a "home" line) and that is back already: what is there
# now is the user's, never "a copy changed since install" (a rerun after a partial restore)
original_back() { grep -qxF "home"$'\t'"$1" "$B/manifest.tsv" && ! [ -e "$B/${1#"$HOME"/}" ] && ! [ -L "$B/${1#"$HOME"/}" ]; }
refuse() { say "Bỏ qua dòng lạ trong danh sách thay đổi: %1 %2" "$1" "$2" >&2; fail=1; }
while IFS=$'\t' read -r kind path how; do
    case "$kind" in
        # a copy from the repo: removed when unchanged; changed since → kept aside (path.da-sua)
        copy) rel="${path#"$HOME"/}"
              if [ -f "$path" ] && ! [ -L "$path" ] && ! original_back "$path"; then
                  if cmp -s "$path" "$DOT/home/$rel"; then do_ rm -f "$path" || fail=1
                  else say "Đã sửa sau khi cài, giữ lại: %1" "$path.da-sua" >&2; do_ mv "$path" "$path.da-sua" || fail=1; fi
              fi
              st="${DOT_STATE:-$HOME/.local/state/hoangducdt-dot}"
              [ $dry = 1 ] || { sed -i "\|^$rel\$|d" "$st/copied.list" 2>/dev/null; rm -f "$st/copied/$rel" "$st/copied/$rel.prev"; } ;;
        # rendered from a template: removed when still as rendered; changed since → kept aside
        render) if [ -f "$path" ] && ! [ -L "$path" ] && ! original_back "$path"; then
                    if cmp -s "$path" <(sed "s|@HOME@|$HOME|g" "$DOT/home/$how" 2>/dev/null); then do_ rm -f "$path" || fail=1
                    else say "Đã sửa sau khi cài, giữ lại: %1" "$path.da-sua" >&2; do_ mv "$path" "$path.da-sua" || fail=1; fi
                fi ;;
        link) if [ -L "$path" ] && [[ "$(readlink "$path")" == "$DOT/home/"* ]]; then do_ rm -f "$path" || fail=1; fi ;;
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
        # (the copies in the backup belong to the user — lib/common.sh: the system's own files are
        # root's again, their mode as it was)
        # only the paths the modules write (lib/rootpaths.sh); the saved copy a plain file, read by this
        # user and written by root — never a link root would follow (audit 4 R2#6)
        root) src="$B/root$path"
              if ! root_path_ok "$path"; then refuse "$kind" "$path"
              elif [ "$how" = saved ]; then
                  if [ -f "$src" ] && ! [ -L "$src" ]; then
                      mode="$(stat -c %a -- "$src")"
                      do_ sudo install -m "$mode" -o root -g root /dev/stdin "$path" < "$src" || fail=1
                  else refuse "$kind" "$path"; fi
              else do_ sudo rm -f -- "$path" || fail=1; fi
              [[ "$path" == /etc/NetworkManager/* ]] && nm=1 ;;
        # the rest is run with sudo: each value checked first (the manifest is a file of this user's)
        svc)  if ! [[ "$path" =~ ^[A-Za-z0-9@._-]+$ ]]; then refuse "$kind" "$path"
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
                 # (packed by this user, unpacked by root in a folder of its own, put in place only
                 # without links — audit 4 R2#6)
                 elif [ "$how" = saved ]; then
                     if [ $dry = 1 ]; then echo "[dry-run] $path ← $B/root$path"
                     elif t="$(sudo mktemp -d)" && tar -C "$B/root$(dirname "$path")" -cf - -- "$(basename "$path")" | sudo tar -C "$t" -xf - --no-same-owner \
                         && [ -z "$(sudo find "$t" -type l -print -quit)" ]; then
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
