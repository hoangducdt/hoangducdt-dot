#!/usr/bin/env bash
set -uo pipefail
umask 022
DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/paths.sh
. "$DOT/lib/paths.sh"
# shellcheck source=lib/trust.sh
. "$DOT/lib/trust.sh"
export DOT
[ "${DOT_SEALED:-}" = "$DOT" ] && trap dot_unseal EXIT
args=("$@"); skip=""
for i in "${!args[@]}"; do
    case "${args[$i]}" in
        --lang) export DOT_LANG="${args[$((i + 1))]-}"; skip+=" $((i + 1)) " ;;
        --lang=*) export DOT_LANG="${args[$i]#--lang=}" ;;
    esac
done
if [ -n "${DOT_LANG+x}" ] && [[ ! "$DOT_LANG" =~ ^(vi|en|zh)$ ]]; then
    echo "--lang: vi, en, zh (got: '$DOT_LANG')" >&2; exit 2
fi
# shellcheck source=lib/i18n.sh
. "$DOT/lib/i18n.sh"
say() { t "$@"; echo; }
MODE=auto DRY=""
for a in "${args[@]}"; do case "$a" in --dry-run|-n) DRY=--dry-run ;; esac; done
__root_no() { say "Đừng chạy bằng root; bộ cài tự gọi sudo khi cần." >&2; exit 1; }
if [ "$(id -u)" -eq 0 ]; then
    [ ${#args[@]} -gt 0 ] || __root_no
    for i in "${!args[@]}"; do
        [[ "$skip" == *" $i "* ]] && continue
        case "${args[$i]}" in -h|--help|-V|--version|--list|--lang|--lang=*|--dry-run|-n) ;; *) __root_no ;; esac
    done
fi
[ -n "$DRY" ] || { PATH="$(trusted_path "$PATH" "$(test_bin)")"; export PATH; }
LOGPFX=install GUILOG=installer-gui-latest.log
[ -z "$DRY" ] || LOGPFX=dry-run GUILOG=dry-run-gui-latest.log
__lock=1; for a in "${args[@]}"; do case "$a" in -h|--help|--list|--doctor|--report|--aur-review|--plan|--version|-V) __lock=0 ;; esac; done
if [ -z "$DRY" ] && [ $__lock = 1 ] && [ -z "${DOT_LOCKED:-}" ] && command -v flock >/dev/null; then
    __ld="${XDG_RUNTIME_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot}"
    __lf="$__ld/hoangducdt-dot.lock"
    if ! { mkdir -p "$__ld" && : >> "$__lf"; } 2>/dev/null; then say "Không tạo được tệp khoá: %1" "$__lf" >&2; exit 2; fi
    if ! flock -n "$__lf" true 2>/dev/null; then say "Bộ cài đang chạy ở nơi khác (chờ nó xong rồi chạy lại)." >&2; exit 3; fi
    DOT_LOCKED=1 exec flock -n -o -E 3 "$__lf" bash "$0" "${args[@]}"
fi
usage() {
    local o=(
        ""            "$(t "giao diện đồ hoạ (cage + Quickshell); không mở được thì giao diện chữ")"
        "--tui"       "$(t "giao diện chữ")"
        "--all"       "$(t "không hỏi: cài mọi module bật sẵn (mặc định), hiện tiến trình dạng chữ")"
        "--dry-run"   "$(t "chỉ in ra những gì sẽ làm (dùng được cùng các tuỳ chọn trên)")"
        "--list"      "$(t "liệt kê module")"
        "--update"    "$(t "kéo bản mới của repo và shell, liên kết lại home/, kiểm tra config niri")"
        "--rollback"  "$(t "quay lại bản trước lần --update gần nhất (repo, shell, liên kết home)")"
        "--resume"    "$(t "chạy tiếp các phần chưa xong của lần cài gần nhất (lỗi / bị ngắt)")"
        "--config F"  "$(t "cài không hỏi gì theo tệp F (MODULES=… và các dòng TÊN=giá trị; tuỳ chọn không ghi: lựa chọn đã lưu từ lần cài trước, chưa có thì mặc định)")"
        "--repair ID" "$(t "chạy lại một phần (vd login, home) với lựa chọn đã lưu")"
        "--repair ID --set K=V" "$(t "đổi một tuỳ chọn đã lưu rồi chạy lại phần đó (vd --repair onedrive --set ONEDRIVE_DIR=~/Cloud)")"
        "--uninstall" "$(t "gỡ phần của bộ cài và shell, hoàn tác mọi lần cài (gói chỉ được liệt kê)")"
        "--aur-review" "$(t "đọc và duyệt PKGBUILD các gói AUR sẽ build (dùng với tuỳ chọn AUR_REVIEW=yes)")"
        "--plan [ids]" "$(t "liệt kê tệp hệ thống, dịch vụ… sẽ bị đổi, không cài gì (mặc định: các phần bật sẵn)")"
        "--report"    "$(t "tạo tệp báo cáo để gửi khi báo lỗi (đã che thông tin riêng)")"
        "--version"   "$(t "phiên bản của bộ cài và của shell đã cài")"
        "--doctor"    "$(t "kiểm tra nhanh (niri, shell, Qt) và gom cảnh báo trong log shell")"
        "--restore [<run>]" "$(t "hoàn tác một lần cài (mặc định: lần gần nhất) — xem scripts/restore.sh")"
        "--lang en"   "$(t "ngôn ngữ: vi | en | zh (mặc định theo \$LANG)")"
    ) n
    echo "hoangducdt-dot — $(t "cài hệ thống hoàn chỉnh (niri + shell Hoàng Đức Sell) trên CachyOS No Desktop")"
    echo "  git clone https://github.com/hoangducdt/hoangducdt-dot ~/dotfiles && ~/dotfiles/install.sh"
    echo
    for ((n = 0; n < ${#o[@]}; n += 2)); do printf '  %-30s %s\n' "install.sh ${o[n]}" "${o[n + 1]}"; done
    echo; t "Log: %1 (đọc được cả từ USB live nếu máy không vào được)" "$DOT_LOGS/install-latest.log"; echo
}
sets=()
for ai in "${!args[@]}"; do
    a="${args[$ai]}"
    [[ "$skip" == *" $ai "* ]] && continue
    case "$a" in
        --lang|--lang=*) ;;
        --tui) MODE=tui ;;
        --gui) MODE=gui ;;
        --all|--yes) MODE=all ;;
        --resume) MODE=resume ;;
        --repair) MODE=repair; REPAIR="${args[$((ai + 1))]-}"; skip+=" $((ai + 1)) " ;;
        --set) sets+=(--set "${args[$((ai + 1))]-}"); skip+=" $((ai + 1)) " ;;
        --config) MODE=config; CFGFILE="${args[$((ai + 1))]-}"; skip+=" $((ai + 1)) " ;;
        --dry-run|-n) DRY=--dry-run ;;
        --list) exec bash "$DOT/engine/run.sh" --list ;;
        --plan) ids="${args[$((ai + 1))]-}"
                [[ "$ids" =~ ^[a-z0-9-]+(,[a-z0-9-]+)*$ ]] || ids="$(bash "$DOT/engine/run.sh" --list | awk -F'\t' '$4=="on" {printf "%s%s", (n++ ? "," : ""), $1}')"
                known="$(bash "$DOT/engine/run.sh" --list | cut -f1)"
                for x in ${ids//,/ }; do grep -qx -- "$x" <<< "$known" || { say "Không có phần: %1 (danh sách: install.sh --list)" "$x" >&2; exit 2; }; done
                exec bash "$DOT/lib/plan.sh" "$ids" ;;
        --restore) rest=(); for ((k = ai + 1; k < ${#args[@]}; k++)); do
                       case "${args[$k]}" in --lang) k=$((k + 1)) ;; --lang=*|--dry-run|-n) ;; *) rest+=("${args[$k]}") ;; esac
                   done
                   exec bash "$DOT/scripts/restore.sh" "${rest[@]}" $DRY ;;
        --update) # shellcheck source=lib/update.sh
                  . "$DOT/lib/update.sh"; update_main $DRY; exit $? ;;
        --doctor) # shellcheck source=lib/doctor.sh
                  . "$DOT/lib/doctor.sh"; doctor_main; exit $? ;;
        --aur-review) rest=(); for ((k = ai + 1; k < ${#args[@]}; k++)); do
                          case "${args[$k]}" in --lang) k=$((k + 1)) ;; --lang=*|--dry-run|-n) ;; *) rest+=("${args[$k]}") ;; esac
                      done
                      exec bash "$DOT/scripts/aur-review.sh" "${rest[@]}" ;;
        --report) # shellcheck source=lib/report.sh
                  . "$DOT/lib/report.sh"; f="$(report_main)"; say "Báo cáo: %1 (đã che tên máy, người dùng, IP, mật khẩu — xem lại trước khi gửi)" "$f"; exit 0 ;;
        --uninstall) # shellcheck source=lib/uninstall.sh
                     . "$DOT/lib/uninstall.sh"; uninstall_main $DRY; exit $? ;;
        --rollback) # shellcheck source=lib/update.sh
                    . "$DOT/lib/update.sh"; update_rollback; exit $? ;;
        -V|--version) printf 'hoangducdt-dot %s (%s)\n' "$(git -C "$DOT" describe --tags --always 2>/dev/null || echo ?)" "$(git -C "$DOT" log -1 --format=%cs 2>/dev/null)"
                      sd="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}"
                      [ -d "$sd/.git" ] && printf 'hoangducdt-sell %s (%s)\n' "$(git -C "$sd" describe --tags --always 2>/dev/null)" "$(git -C "$sd" log -1 --format=%cs 2>/dev/null)"
                      exit 0 ;;
        -h|--help) usage; exit 0 ;;
        *) t "Tuỳ chọn lạ: %1" "$a" >&2; echo >&2; exit 2 ;;
    esac
done

opts="$(sed -n 's/^# option: \([A-Z][A-Z0-9_]*\) |.*/\1/p' "${DOT_MODULES:-$DOT/modules}"/*.sh 2>/dev/null)"
opts+=$'\n'"$(sed -n 's/^\([A-Z][A-Z0-9_]*\)=.*/\1/p' "$DOT/config.env" 2>/dev/null)"$'\n'
has_opt() { [[ "$1" =~ ^[A-Z][A-Z0-9_]*$ && $'\n'"$opts" == *$'\n'"$1"$'\n'* ]]; }
if [ ${#sets[@]} -gt 0 ]; then
    [ "$MODE" = repair ] || { say "--set chỉ đi cùng --repair" >&2; exit 2; }
    for ((k = 1; k < ${#sets[@]}; k += 2)); do
        [[ "${sets[k]}" == *=* ]] && has_opt "${sets[k]%%=*}" || { say "Tuỳ chọn lạ: %1" "${sets[k]}" >&2; exit 2; }
    done
fi
case "$MODE" in
    config) [ -r "${CFGFILE:-}" ] || { say "Không đọc được tệp cấu hình: %1" "${CFGFILE:-}" >&2; exit 2; }
            mods=""
            while IFS= read -r l || [ -n "$l" ]; do
                l="${l%%$'\r'}"; [[ "$l" =~ ^[[:space:]]*(#|$) ]] && continue
                [[ "$l" =~ ^[A-Z][A-Z0-9_]*=-$ ]] && l="${l%-}"
                case "$l" in
                    MODULES=*) mods="${l#MODULES=}" ;;
                    [A-Z]*=*) k="${l%%=*}"
                        case "$k" in ONEDRIVE_*) has_opt "$k" \
                            || { say "Bỏ qua %1 trong %2: tuỳ chọn không còn dùng" "$k" "$CFGFILE" >&2; continue; } ;; esac
                        has_opt "$k" \
                            || { say "Tuỳ chọn lạ %1 trong %2" "$k" "$CFGFILE" >&2; exit 2; }
                        sets+=(--set "$l") ;;
                    *) say "Dòng lạ trong %1: %2" "$CFGFILE" "$l" >&2; exit 2 ;;
                esac
            done < "$CFGFILE"
            [ -n "$mods" ] || { say "Tệp cấu hình cần dòng MODULES=…" >&2; exit 2; } ;;
    repair) [[ "${REPAIR:-}" =~ ^[a-z0-9-]+(,[a-z0-9-]+)*$ ]] || { say "Cần tên phần: install.sh --repair <id>[,<id>…] (danh sách: install.sh --list)" >&2; exit 2; }
            for x in ${REPAIR//,/ }; do grep -qx "$x" < <(bash "$DOT/engine/run.sh" --list | cut -f1) || { say "Không có phần: %1 (danh sách: install.sh --list)" "$x" >&2; exit 2; }; done ;;
    resume) left="$(bash "$DOT/engine/run.sh" --resume-list)" || { say "Chưa có lần cài nào để tiếp tục." >&2; exit 1; }
            [ -n "$left" ] || { say "Lần cài gần nhất đã xong hết — không còn phần nào để tiếp tục."; exit 0; } ;;
esac

main_pid=$$ keepalive=""
stop_sudo() {
    [ -n "$keepalive" ] && kill "$keepalive" 2>/dev/null
    [ "${DOT_SEALED:-}" = "$DOT" ] && dot_unseal
    [ -z "$DRY" ] && sudo -k 2>/dev/null; return 0
}
if [ -z "$DRY" ]; then
    if [ "${DOT_SEALED:-}" != "$DOT" ]; then
        say "Bộ cài cần quyền quản trị (sudo) — nhập mật khẩu một lần:"
        sudo -v || exit 1
        dot_seal "$DOT" || { say "Không tạo được bản sao chỉ root ghi được của bộ cài (trong %1) — chưa cài gì." "$DOT_SEAL_BASE" >&2; sudo -k; exit 1; }
        DOT_REPO="$DOT" exec bash "$DOT_SEALED/install.sh" "${args[@]}"
    fi
    sudo -n true 2>/dev/null || sudo -v || exit 1
    ( while sleep 50; do kill -0 "$main_pid" 2>/dev/null || exit; sudo -n true 2>/dev/null || exit; done ) &
    keepalive=$!
fi
trap stop_sudo EXIT

# shellcheck source=lib/preflight.sh
. "$DOT/lib/preflight.sh"
if [ -z "$DRY" ]; then
    net_ok || { say "Chưa có mạng (không tới được máy chủ gói). Wi-Fi: chạy nmtui (hoặc iwctl), rồi chạy lại install.sh." >&2; exit 1; }
    stops=0
    while IFS=$'\t' read -r kind msg arg; do
        [ -n "$kind" ] || continue
        if [ "$kind" = stop ] && [ "${DOT_PREFLIGHT:-}" != warn ]; then say "✗ $(t "$msg" "$arg")" >&2; stops=1; continue; fi
        say "⚠ $(t "$msg" "$arg")" >&2
    done < <(machine_check; system_check)
    [ $stops = 0 ] || { say "Máy chưa đủ điều kiện (các dòng ✗ ở trên) — chưa cài gì." >&2; exit 1; }
    qsdev="$(qs_git)"
    [ -z "$qsdev" ] || say "Máy đang có %1 — được giữ nguyên (phần Shell, tuỳ chọn Bản Quickshell: auto); chọn release để về gói quickshell của repo." "$qsdev"
    have="$(existing_desktop)"
    if [ -n "$have" ]; then
        say "Máy này đã có giao diện khác: %1" "$have"
        say "Cài tiếp sẽ thay màn hình đăng nhập bằng màn của shell Hoàng Đức Sell (terminal và shell khác được giữ, trừ khi bạn chọn gỡ). Bộ cài dành cho CachyOS bản No Desktop."
        if [ -r /dev/tty ]; then
            t "Vẫn cài? [y/N] "; read -r ans </dev/tty || ans=""
            [[ "$ans" =~ ^[yYcC] ]] || { say "Đã huỷ."; exit 0; }
        fi
    fi
fi

defaults() { bash "$DOT/engine/run.sh" --list | awk -F'\t' '$4=="on" {printf "%s%s", (n++ ? "," : ""), $1}'; }
tui() {
    [ -n "$DRY" ] || case "$MODE" in auto|gui|tui) export DOT_AUR_ASK=1 ;; esac
    bash "$DOT/lib/tui.sh" "$@" $DRY; exit $?
}

case "$MODE" in
    all) DOT_TUI_DEFAULTS=1 tui --run "$(defaults)" ;;
    config) DOT_TUI_DEFAULTS=1 tui --run "$mods" "${sets[@]}" ;;
    repair) say "Chạy lại: %1" "$REPAIR"
            DOT_TUI_DEFAULTS=1 tui --run "$REPAIR" --only "${sets[@]}" ;;
    resume) say "Tiếp tục lần cài gần nhất: %1" "$left"
            DOT_TUI_DEFAULTS=1 tui --run "$left" --only ;;
    tui) tui ;;
esac

need=()
command -v cage >/dev/null || need+=(cage)
command -v grim >/dev/null || need+=(grim)
command -v paru >/dev/null || need+=(paru)
command -v qs >/dev/null || need+=(quickshell qt6-svg qt6-5compat)
fonts="$(fc-list 2>/dev/null)"
grep -qi "JetBrainsMono Nerd" <<< "$fonts" || need+=(ttf-jetbrains-mono-nerd)
grep -qi "Material Symbols" <<< "$fonts" || need+=(ttf-material-symbols-variable)
[ -n "$(fc-list :lang=zh family 2>/dev/null)" ] || need+=(noto-fonts-cjk)
[ ${#need[@]} -gt 0 ] && say "Cài phần cho giao diện cài đặt: %1" "${need[*]}"
if [ -n "$DRY" ]; then
    echo "[dry-run] sudo pacman -Syu --needed ${need[*]}"
    if ! command -v qs >/dev/null || { [ -z "${WAYLAND_DISPLAY:-}" ] && ! command -v cage >/dev/null; }; then
        say "Giao diện đồ hoạ cần các gói trên (chạy thử không cài gì) — dùng giao diện chữ."; tui
    fi
elif ! sudo pacman -Syu --needed --noconfirm "${need[@]}"; then
    say "Không cài được gói cho giao diện (xem lỗi pacman ở trên) — dùng giao diện chữ."; tui
fi

RUN="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/hoangducdt-dot.XXXXXX")" || exit 1
mkfifo "$RUN/select" "$RUN/events"
: > "$RUN/drives.list"
if [ -z "$DRY" ]; then
    while IFS=$'\x1f' read -r kind uuid _ _ _ _ mp; do
        [ "$kind" = drive ] && [ -z "$mp" ] || continue
        d="$RUN/drives/$uuid"; mkdir -p "$d"
        sudo mount -o ro,nosuid,nodev,noexec "UUID=$uuid" "$d" 2>/dev/null && printf '%s\t%s\n' "$uuid" "$d" >> "$RUN/drives.list"
    done < <(bash "$DOT/lib/detect.sh" | tr '\t' '\037')
fi
unbrowse() {
    [ -f "$RUN/drives.list" ] || return 0
    local left=0 d
    while IFS=$'\t' read -r _ d; do
        sudo umount "$d" 2>/dev/null || sudo umount -l "$d" 2>/dev/null || { left=1; continue; }
        rmdir "$d" 2>/dev/null
    done < "$RUN/drives.list"
    [ $left = 0 ] && { rmdir "$RUN/drives" 2>/dev/null; rm -f "$RUN/drives.list"; }
}
stop_engine() {
    [ -n "${eng:-}" ] && kill -0 "$eng" 2>/dev/null || return 0
    say "Đang dừng cài đặt…" >&2
    pkill -TERM -P "$eng" 2>/dev/null; kill -TERM "$eng" 2>/dev/null
    wait "$eng" 2>/dev/null
}
cleanup() {
    stop_engine
    [ -n "${gui:-}" ] && kill "$gui" 2>/dev/null
    unbrowse
    [ -n "${tailer:-}" ] && kill "$tailer" 2>/dev/null
    [ -f "$RUN/gui.log" ] && mkdir -p "$DOT_LOGS" && chmod 700 "$DOT_LOGS" && cp "$RUN/gui.log" "$DOT_LOGS/$GUILOG" 2>/dev/null
    rm -rf --one-file-system "$RUN"
    stop_sudo
}
trap cleanup EXIT
trap 'exit 130' INT TERM HUP
export DOT_INSTALLER_RUN="$RUN" DOT_INSTALLER_DRY="$DRY"
if [ -n "${WAYLAND_DISPLAY:-}" ]; then
    qs -p "$DOT/installer" >"$RUN/gui.log" 2>&1 &
else
    . "$DOT/lib/uiscale.sh"
    DOT_INSTALLER_CAGE=1 QT_SCALE_FACTOR="$(ui_scale)" QT_WAYLAND_DISABLE_WINDOWDECORATION=1 cage -s -m extend -- qs -p "$DOT/installer" >"$RUN/gui.log" 2>&1 &
fi
gui=$!
for _ in $(seq 1 30); do [ -e "$RUN/ready" ] && break; kill -0 "$gui" 2>/dev/null || break; sleep 0.5; done
if [ ! -e "$RUN/ready" ]; then
    kill "$gui" 2>/dev/null
    say "Giao diện đồ hoạ không mở được (xem %1) — dùng giao diện chữ." "$DOT_LOGS/$GUILOG"
    unbrowse; tui
fi

read_choice() {
    lines=()
    exec 3<>"$RUN/select"
    while :; do
        if IFS= read -r -t 1 -u 3 l; then [ "$l" = "@end" ] && break; lines+=("$l"); continue; fi
        kill -0 "$gui" 2>/dev/null && continue
        while IFS= read -r -t 0.2 -u 3 l; do [ "$l" = "@end" ] && break; lines+=("$l"); done
        [ ${#lines[@]} -gt 0 ] && break
        exec 3<&-; return 1
    done
    exec 3<&-
}
read_choice || { say "Giao diện đã đóng trước khi chọn — không cài gì (log giao diện: %1)." "$DOT_LOGS/$GUILOG"; exit 1; }
unbrowse
logs="$DOT_LOGS"
round=0 rc=0
while :; do
    round=$((round + 1))
    sel="${lines[0]:-}"
    sets=()
    for l in "${lines[@]:1}"; do
        case "$l" in
            "@lang "*) export DOT_LANG="${l#@lang }"; i18n_load ;;
            [A-Z_]*=*) sets+=(--set "$l") ;;
        esac
    done
    if [ -z "$sel" ]; then
        kill "$gui" 2>/dev/null; wait "$gui" 2>/dev/null
        say "Giao diện không gửi phần nào để cài — không cài gì (log giao diện: %1)." "$DOT_LOGS/$GUILOG"; exit 1
    fi
    if [ "$sel" = cancel ]; then
        [ $round = 1 ] && { wait "$gui"; say "Đã huỷ."; exit 0; }
        break
    fi

    engout="$RUN/engine.out"; : > "$engout"
    bash "$DOT/engine/run.sh" --run "$sel" "${sets[@]}" $DRY > "$engout" 2>&1 &
    eng=$!
    ( trap '' PIPE; exec tail -n +1 -F --pid="$eng" "$engout" 1<>"$RUN/events" 2>/dev/null ) &
    tailer=$!
    wait "$eng"; rc=$?
    for _ in $(seq 1 30); do kill -0 "$tailer" 2>/dev/null || break; sleep 0.1; done
    kill "$tailer" 2>/dev/null; tailer=""
    cp "$engout" "$logs/$LOGPFX-events-latest.log" 2>/dev/null
    # shellcheck source=lib/redact.sh
    . "$DOT/lib/redact.sh"; redact_file "$logs/$LOGPFX-events-latest.log"
    w="$(sed -n 's/^@module \([^ ]*\) warn.*/\1/p' "$engout" | tr '\n' ' ')"
    if [ $rc = 0 ] && [ -n "$DRY" ]; then say "Chạy thử xong — không cài gì."
    elif [ $rc = 0 ] && [ -n "$w" ]; then say "Cài xong, có phần bỏ qua (xem log): %1" "$w"
    elif [ $rc = 0 ]; then say "Cài xong."; else say "Có phần bị lỗi: %1" "$(sed -n 's/^@module \([^ ]*\) fail.*/\1/p' "$engout" | tr '\n' ' ')"; fi
    say "Log: %1 (tiến trình: %2)" "$logs/$LOGPFX-latest.log" "$logs/$LOGPFX-events-latest.log"
    if [ -z "$DRY" ]; then
        # shellcheck source=lib/doctor.sh
        . "$DOT/lib/doctor.sh"; row() { printf '%s %s\n' "$([ "$1" = ok ] && echo ✓ || echo ✗)" "$2"; }; doctor_system
    fi
    read_choice || break
done
wait "$gui"
exit $rc
