#!/usr/bin/env bash
set -uo pipefail
DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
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
if [ -f "$B/restored" ]; then say "Lần cài %1 đã được khôi phục (%2) — không làm lại." "$run" "$(cat "$B/restored")"; exit 0; fi
say "Khôi phục lần cài %1" "$run"
if [ $dry = 0 ] && grep -qE '^(root|rootdir|rootnewdir|svc|group|shell|ufw|ufwstate|nm|mkdir|dotnetdir|login)'$'\t' "$B/manifest.tsv"; then
    say "Khôi phục cần quyền quản trị (sudo) — nhập mật khẩu một lần:"; sudo -v || exit 1
    trap 'sudo -k 2>/dev/null' EXIT
fi
fail=0 nm=0
gone=()
sddm_back() {
    local pk=() list
    # shellcheck disable=SC2016
    list=$(sudo sh -c '[ ! -e "$1" ] || cat -- "$1"' sh /var/lib/sell-login-gone) || return 1
    mapfile -t pk < <(grep -xE 'sddm|weston' <<< "$list")
    gone=("${pk[@]}")
    [ "${#pk[@]}" = 0 ] || sudo pacman -S --needed --noconfirm -- "${pk[@]}"
}
sddm_front() {
    [[ " ${gone[*]} " == *" sddm "* ]] || return 0
    [ -L /etc/systemd/system/display-manager.service ] || sudo systemctl enable sddm.service || return 1
    sudo rm -f -- /var/lib/sell-login-gone
}
original_back() { grep -qxF "home"$'\t'"$1" "$B/manifest.tsv" && ! [ -e "$B/${1#"$HOME"/}" ] && ! [ -L "$B/${1#"$HOME"/}" ]; }
refuse() { say "Bỏ qua dòng lạ trong danh sách thay đổi: %1 %2" "$1" "$2" >&2; fail=1; }
ledger=""; [[ "$run" =~ ^[A-Za-z0-9._-]+$ && "$run" != . && "$run" != .. ]] && ledger="$(root_ledger "$run")"
root_rec() { [ -n "$ledger" ] && sudo cat -- "$ledger" 2>/dev/null | awk -F'\t' -v k="$1" -v p="$2" '$1 == k && $3 == p { print $2; exit }'; }
kept_dir="$(dirname "${ledger:-/var/lib/hoangducdt-dot/backups/x}")/$run.da-sua"
root_keep() {
    local path="$1" now after before
    [ -n "$ledger" ] && sudo test -f "$path" && ! sudo test -L "$path" || return 0
    now="$(sudo sha256sum -- "$path")" || return 1
    after="$(sudo cat -- "$ledger" 2>/dev/null | awk -F'\t' -v p="$path" '$1 == "after" && $3 == p { v = $2 } END { print v }')"
    [ "${now%% *}" = "$after" ] && return 0
    before="$(sudo cat -- "$ledger" 2>/dev/null | awk -F'\t' -v p="$path" '$3 == p && !seen { seen = 1; print $1 }')"
    [ "${now%% *}" = "$before" ] && return 0
    sudo mkdir -p -m 0700 -- "$(dirname "$kept_dir")" "$kept_dir" && sudo mkdir -p -- "$kept_dir$(dirname "$path")" && sudo cp -p -- "$path" "$kept_dir$path" \
        || { say "Không giữ lại được bản đang dùng của %1 — không khôi phục tệp này" "$path" >&2; return 1; }
    say "Đã sửa sau khi cài: %1 — bản đang dùng giữ ở %2 (đọc bằng sudo)" "$path" "$kept_dir$path" >&2
}
root_put() {
    local src="$1" path="$2" rec sum mode tmp ok=1
    rec="$([ -n "$ledger" ] && sudo cat -- "$ledger" 2>/dev/null | awk -F'\t' -v p="$path" '$3 == p { print $1 "\t" $2; exit }')"
    sum="${rec%%$'\t'*}" mode="${rec#*$'\t'}"
    if ! [[ "$sum" =~ ^[0-9a-f]{64}$ && "$mode" =~ ^[0-7]{3,4}$ ]]; then
        say "Không có dấu kiểm của root cho bản sao — giữ nguyên tệp hiện tại: %1" "$path" >&2; return 1
    fi
    tmp="$(sudo mktemp)" || return 1
    # shellcheck disable=SC2024
    if sudo tee -- "$tmp" < "$src" >/dev/null && [ "$(sudo sha256sum -- "$tmp" | cut -d' ' -f1)" = "$sum" ]; then
        sudo install -m "$(printf '%o' $((8#$mode & 8#755)))" -o root -g root -- "$tmp" "$path" || ok=0
    else say "Bản sao đã bị đổi sau khi sao lưu — giữ nguyên tệp hiện tại: %1" "$path" >&2; ok=0; fi
    sudo rm -f -- "$tmp"
    [ $ok = 1 ]
}
while IFS=$'\t' read -r kind path how; do
    case "$kind" in
        copy) rel="${path#"$HOME"/}"
              if [ -f "$path" ] && ! [ -L "$path" ] && ! original_back "$path"; then
                  if cmp -s "$path" "${DOT_REPO:-$DOT}/home/$rel"; then do_ rm -f "$path" || fail=1
                  else say "Đã sửa sau khi cài, giữ lại: %1" "$path.da-sua" >&2; do_ mv "$path" "$path.da-sua" || fail=1; fi
              fi
              st="${DOT_STATE:-$HOME/.local/state/hoangducdt-dot}"
              [ $dry = 1 ] || { sed -i "\|^$rel\$|d" "$st/copied.list" 2>/dev/null; rm -f "$st/copied/$rel" "$st/copied/$rel.prev"; } ;;
        render) if [ -f "$path" ] && ! [ -L "$path" ] && ! original_back "$path"; then
                    if cmp -s "$path" <(sed "s|@HOME@|$HOME|g" "${DOT_REPO:-$DOT}/home/$how" 2>/dev/null); then do_ rm -f "$path" || fail=1
                    else say "Đã sửa sau khi cài, giữ lại: %1" "$path.da-sua" >&2; do_ mv "$path" "$path.da-sua" || fail=1; fi
                fi ;;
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
        merged) src="$B/${path#"$HOME"/}.merged-from"
                if [[ "$path" == "$HOME"/* ]] && [ -f "$src" ] && ! [ -L "$src" ]; then {
                    if [ -e "$path" ] && ! cmp -s "$path" "$src" && ! cmp -s "$path" "${src%-from}-after"; then
                        say "Đã sửa sau khi cài, giữ lại: %1" "$path.da-sua" >&2; do_ cp -p -- "$path" "$path.da-sua"
                    fi; } && do_ cp -- "$src" "$path" || fail=1
                else refuse "$kind" "$path"; fi ;;
        root) src="$B/root$path" kept=""
              if [[ "$path" == */.hoangducdt-docker ]]; then continue; fi
              if [ "$path" = /etc/systemd/system/var-lib-docker.mount ] && [ "$how" = new ]; then kept="$(sudo sed -n 's|^What=\(.*\)/docker$|\1|p' "$path" 2>/dev/null)"; fi
              if ! root_path_ok "$path"; then refuse "$kind" "$path"
              elif [ "$how" = saved ]; then
                  if ! [ -f "$src" ] || [ -L "$src" ]; then refuse "$kind" "$path"
                  elif [ $dry = 1 ]; then echo "[dry-run] $path ← $src"
                  else root_keep "$path" && root_put "$src" "$path" || fail=1; fi
              elif [ "$how" = link ]; then
                  if [ $dry = 1 ]; then echo "[dry-run] $path → $(readlink -- "$path")"
                  elif ! to="$(root_rec link "$path")" || [ -z "$to" ]; then refuse "$kind" "$path"
                  else sudo ln -sfnT -- "$to" "$path" || fail=1; fi
              elif [ $dry = 0 ] && [ "$(root_rec new "$path")" != - ]; then refuse "$kind" "$path"
              elif [ $dry = 1 ]; then echo "[dry-run] sudo rm -f -- $path"
              else root_keep "$path" && sudo rm -f -- "$path" || fail=1; fi
              if [ -n "$kept" ]; then
                  say "Dữ liệu Docker vẫn còn nguyên ở %1. Docker bật lại sẽ dùng /var/lib/docker trống; muốn dùng tiếp dữ liệu đó thì chọn lại đúng thư mục này ở phần Docker của bộ cài hoặc trong Cài đặt → Docker của shell." "$kept"
              fi
              [[ "$path" == /etc/NetworkManager/* ]] && nm=1 ;;
        svc)  if ! [[ "$path" =~ ^[A-Za-z0-9@._-]+$ ]] || { [ $dry = 0 ] && [ "$(root_rec svc "$path")" != "$how" ]; }; then refuse "$kind" "$path"
              elif [ "$how" = enabled ]; then do_ sudo systemctl enable "$path" || fail=1
              elif [[ "$how" =~ ^(disabled|not-found)$ ]]; then do_ sudo systemctl disable "$path" || fail=1; fi ;;
        login) ctl=/usr/lib/hoangducdt/login-ctl
               if [ "$path$how" != screennew ] || { [ $dry = 0 ] && [ "$(root_rec login "$path")" != new ]; }; then refuse "$kind" "$path"
               elif [ $dry = 1 ]; then echo "[dry-run] sudo $ctl off"
               elif ! sudo test -x "$ctl"; then say "Không còn %1 — màn hình đăng nhập giữ nguyên" "$ctl" >&2; fail=1
               elif ! sddm_back; then say "Chưa cài lại được SDDM — giữ màn hình đăng nhập của shell. Kiểm tra mạng, chạy sudo pacman -Syu rồi chạy lại --restore" >&2; fail=1
               elif [[ $'\n'"$(sudo "$ctl" status)"$'\n' == *$'\non=1\n'* ]] && ! sudo "$ctl" off; then fail=1
               elif ! sddm_front; then fail=1
               elif systemctl -q is-active sell-login.service; then say "Màn hình đăng nhập của shell đã tắt. Khởi động lại rồi gỡ hẳn: %1" "sudo $ctl remove"
               else sudo "$ctl" remove || fail=1; fi ;;
        group) if [[ "$path" =~ ^[a-z_][a-z0-9_-]*$ ]] && ! [[ "$path" =~ ^(wheel|root|sudo|adm)$ ]]; then do_ sudo gpasswd -d "$USER" "$path" || fail=1
               else refuse "$kind" "$path"; fi ;;
        shell) if grep -qxF -- "$path" /etc/shells 2>/dev/null && [ -x "$path" ]; then do_ sudo chsh -s "$path" "$USER" || fail=1
               elif [[ "$path" =~ ^/[A-Za-z0-9/._-]+$ ]]; then say "Shell cũ không còn (%1) — giữ shell hiện tại" "$path" >&2
               else refuse "$kind" "$path"; fi ;;
        ufw)  if [[ "$path" =~ ^[A-Za-z0-9./:\ ]+$ ]]; then
                  # shellcheck disable=SC2086
                  do_ sudo ufw delete allow $path || fail=1
              else refuse "$kind" "$path"; fi ;;
        ufwstate) [ "$path" = inactive ] && { do_ sudo ufw disable || fail=1; } ;;
        rootnewdir) if [[ "$path" =~ ^/(etc|usr|boot)/[A-Za-z0-9._/+@-]+$ ]] && ! [[ "$path" =~ (^|/)\.\.?(/|$) || "$path" == *//* || "$path" == */ ]]; then
                        do_ sudo rmdir --ignore-fail-on-non-empty -- "$path" 2>/dev/null || fail=1
                    else refuse "$kind" "$path"; fi ;;
        dotnetdir) d=/usr/share/dotnet mk=/usr/share/dotnet/.hoangducdt-dot-sdk10
                   if ! [[ "$path" =~ ^/usr/share/dotnet/sdk/10\.0\.[0-9]+$ ]]; then refuse "$kind" "$path"
                   elif [ $dry = 1 ]; then echo "[dry-run] rm -r $path"
                   elif ! sudo grep -qxF -- "${path#"$d"/}" "$mk" 2>/dev/null || pacman -Qqo -- "$path" >/dev/null 2>&1; then refuse "$kind" "$path"
                   else
                       # shellcheck disable=SC2016
                       sudo bash -c 'set -eu; d="$1" mk="$2"
                           while IFS= read -r rel; do
                               [[ "$rel" =~ ^(sdk|sdk-manifests)/10\.0\.[0-9]+$ ]] || continue
                               [ -L "$d/$rel" ] || pacman -Qqo -- "$d/$rel" >/dev/null 2>&1 || rm -rf -- "${d:?}/$rel"
                           done < "$mk"; rm -f -- "$mk"' restore-dotnet "$d" "$mk" || fail=1
                   fi ;;
        mkdir) if [[ "$path" =~ ^/(mnt|media)/[^/]+ ]] && [[ "$path" != */..* ]]; then
                   mountpoint -q "$path" 2>/dev/null || do_ sudo rmdir --ignore-fail-on-non-empty -- "$path" 2>/dev/null
               else refuse "$kind" "$path"; fi ;;
        autostart) f="$HOME/.config/niri/cfg/autostart.local.kdl"
                   if ! [[ "$path" =~ ^[a-z0-9-]+$ ]]; then refuse "$kind" "$path"
                   elif grep -q " // $path\$" "$f" 2>/dev/null; then
                       if [ $dry = 1 ]; then echo "[dry-run] autostart.local.kdl -= $path"
                       else { grep -v " // $path\$" "$f"; } > "$f.new"; mv -- "$f.new" "$f" || fail=1; fi
                   fi ;;
        gset) if ! [[ "$path" =~ ^(org\.gnome\.desktop\.interface|com\.github\.stunkymonkey\.nautilus-open-any-terminal)\ [a-z-]+$ ]]; then refuse "$kind" "$path"
              else
                  gs=(setsid -w); [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] || gs+=(dbus-run-session)
                  if [ "$("${gs[@]}" gsettings get "${path% *}" "${path#* }" 2>/dev/null </dev/null)" = "${how#*$'\t'}" ]; then
                      do_ "${gs[@]}" gsettings set "${path% *}" "${path#* }" "${how%%$'\t'*}" </dev/null || fail=1
                  fi
              fi ;;
        nm)   if [[ "$path" =~ ^[0-9a-fA-F-]{36}$ ]]; then do_ sudo nmcli con delete uuid "$path" || fail=1; nm=1
              else refuse "$kind" "$path"; fi ;;
        rootdir) if ! [[ "$path" =~ ^/usr/share/sddm/themes/[A-Za-z0-9._-]+$ ]] || [[ "$path" == */.. || "$path" == */. ]]; then refuse "$kind" "$path"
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
[ -n "${DOT_ROLLBACK:-}" ] || say "Xong. Chạy: sudo systemctl daemon-reload; khởi động lại để áp dụng fstab/màn hình đăng nhập/mạng. Gói đã cài vẫn giữ nguyên."
exit $fail
