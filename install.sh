#!/usr/bin/env bash
# hoangducdt-dot — cài hệ thống hoàn chỉnh (niri + shell Hoàng Đức Sell) trên CachyOS "No Desktop".
#   git clone https://github.com/hoangducdt/hoangducdt-dot ~/dotfiles && ~/dotfiles/install.sh
#
#   install.sh [--gui]    giao diện đồ hoạ (cage + Quickshell); không mở được thì giao diện chữ
#   install.sh --tui      giao diện chữ
#   install.sh --all      không hỏi: cài mọi module bật sẵn (mặc định), hiện tiến trình dạng chữ
#   install.sh --dry-run  chỉ in ra những gì sẽ làm (dùng được cùng các tuỳ chọn trên)
#   install.sh --list     liệt kê module
#   install.sh --update   kéo bản mới của repo và shell, liên kết lại home/, kiểm tra config niri,
#                         chạy thử shell; shell bản mới không lên thì tự quay lại (lib/update.sh)
#   install.sh --rollback quay lại bản trước lần --update gần nhất
#   install.sh --aur-review [gói…]  đọc và duyệt PKGBUILD các gói AUR sẽ build (dùng với AUR_REVIEW=yes)
#   install.sh --plan [id,id…]  liệt kê tệp hệ thống, dịch vụ… sẽ bị đổi (mặc định: các phần bật sẵn), không cài gì
#   install.sh --report   tệp báo cáo để gửi khi báo lỗi (che tên máy, người dùng, IP, mật khẩu)
#   install.sh --config F cài không hỏi theo tệp F: MODULES=a,b,c + dòng TÊN=giá trị (tuỳ chọn; khoá không ghi
#                       → lựa chọn đã lưu từ lần cài trước, options.env, chưa có thì mặc định)
#   install.sh --resume   chạy tiếp các phần chưa xong của lần cài gần nhất (lỗi / bị ngắt)
#   install.sh --doctor   kiểm tra nhanh (niri, shell, Qt) + gom cảnh báo trong log shell (lib/doctor.sh)
#   install.sh --restore [<lần-cài>]  hoàn tác một lần cài (mặc định: lần gần nhất) — xem scripts/restore.sh
#   install.sh --lang en  ngôn ngữ: vi | en | zh (mặc định theo $LANG; giao diện đồ hoạ cho đổi ở bước đầu)
# Log: ~/.local/state/hoangducdt-dot/logs/install-latest.log (đọc được cả từ USB live nếu máy không vào được).
set -uo pipefail
# (files and the backup folder: never writable by others, whatever umask the session had — audit 7 R3#L4)
umask 022
DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/paths.sh
. "$DOT/lib/paths.sh"
# shellcheck source=lib/trust.sh
. "$DOT/lib/trust.sh"
export DOT
# (running from the root-owned copy — below: it goes when this script ends, however it ends)
[ "${DOT_SEALED:-}" = "$DOT" ] && trap dot_unseal EXIT
# the language first (every message below, even an error about another argument, is in it)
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
# --dry-run first: it applies to every command, wherever it is written (--update --dry-run too)
for a in "${args[@]}"; do case "$a" in --dry-run|-n) DRY=--dry-run ;; esac; done
# never as root, before any command runs (--update, --restore, --uninstall… would work in root's home
# and run git in the user's repo as root): only what changes nothing and reads no home answers
__root_no() { say "Đừng chạy bằng root; bộ cài tự gọi sudo khi cần." >&2; exit 1; }
if [ "$(id -u)" -eq 0 ]; then
    [ ${#args[@]} -gt 0 ] || __root_no
    for i in "${!args[@]}"; do
        [[ "$skip" == *" $i "* ]] && continue
        case "${args[$i]}" in -h|--help|-V|--version|--list|--lang|--lang=*|--dry-run|-n) ;; *) __root_no ;; esac
    done
fi
# a real run: no program from a folder the user can write, on the TTY that will hold the sudo ticket
[ -n "$DRY" ] || { PATH="$(trusted_path "$PATH" "$(test_bin)")"; export PATH; }
# a dry run's logs beside the real install's, never over them (audit 5 R4#6): dry-run-*
LOGPFX=install GUILOG=installer-gui-latest.log
[ -z "$DRY" ] || LOGPFX=dry-run GUILOG=dry-run-gui-latest.log
# one installer at a time: a second one (another TTY, the shell's Update button) would run the same
# modules on the same files at once (5.5 A12). The lock is held by flock itself (-o: never by what
# the install starts — a daemon spawned meanwhile must not keep it after the install ends).
__lock=1; for a in "${args[@]}"; do case "$a" in -h|--help|--list|--doctor|--report|--aur-review|--plan|--version|-V) __lock=0 ;; esac; done
if [ -z "$DRY" ] && [ $__lock = 1 ] && [ -z "${DOT_LOCKED:-}" ] && command -v flock >/dev/null; then
    # (never /tmp: another user's file there would block every run — audit 4 R2#13)
    __ld="${XDG_RUNTIME_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot}"
    __lf="$__ld/hoangducdt-dot.lock"
    # (a folder that can't be made is said as it is: flock's failure on it read "already running" — CI 2026-12-11)
    if ! { mkdir -p "$__ld" && : >> "$__lf"; } 2>/dev/null; then say "Không tạo được tệp khoá: %1" "$__lf" >&2; exit 2; fi
    if ! flock -n "$__lf" true 2>/dev/null; then say "Bộ cài đang chạy ở nơi khác (chờ nó xong rồi chạy lại)." >&2; exit 3; fi
    DOT_LOCKED=1 exec flock -n -o -E 3 "$__lf" bash "$0" "${args[@]}"
fi
# --help in the installer's language (the header above is the same text, for readers of the file)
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
for ai in "${!args[@]}"; do
    a="${args[$ai]}"
    [[ "$skip" == *" $ai "* ]] && continue
    case "$a" in
        --lang|--lang=*) ;;
        --tui) MODE=tui ;;
        --gui) MODE=gui ;;
        --all|--yes) MODE=all ;;
        --resume) MODE=resume ;;
        # one part (or a few) done again with the saved picks: install.sh --repair login,home (5.7 C2)
        --repair) MODE=repair; REPAIR="${args[$((ai + 1))]-}"; skip+=" $((ai + 1)) " ;;
        # an install without questions, from a file: MODULES=a,b,c and NAME=value lines (5.6 B3)
        --config) MODE=config; CFGFILE="${args[$((ai + 1))]-}"; skip+=" $((ai + 1)) " ;;
        --dry-run|-n) DRY=--dry-run ;;
        --list) exec bash "$DOT/engine/run.sh" --list ;;
        # what an install would change on the system (4.26), nothing installed, no sudo: the parts
        # named after it, else those on by default (with their default options)
        --plan) ids="${args[$((ai + 1))]-}"
                [[ "$ids" =~ ^[a-z0-9-]+(,[a-z0-9-]+)*$ ]] || ids="$(bash "$DOT/engine/run.sh" --list | awk -F'\t' '$4=="on" {printf "%s%s", (n++ ? "," : ""), $1}')"
                # the list read once, grep on a here-string: grep -q ending first under pipefail made
                # the pipe fail (SIGPIPE) and a real part look unknown (SC2337)
                known="$(bash "$DOT/engine/run.sh" --list | cut -f1)"
                for x in ${ids//,/ }; do grep -qx -- "$x" <<< "$known" || { say "Không có phần: %1 (danh sách: install.sh --list)" "$x" >&2; exit 2; }; done
                exec bash "$DOT/lib/plan.sh" "$ids" ;;
        # undo a run (the latest, or the one named after it): see scripts/restore.sh
        # (only the run name goes on: --lang and its value, --dry-run are the installer's own)
        --restore) rest=(); for ((k = ai + 1; k < ${#args[@]}; k++)); do
                       case "${args[$k]}" in --lang) k=$((k + 1)) ;; --lang=*|--dry-run|-n) ;; *) rest+=("${args[$k]}") ;; esac
                   done
                   exec bash "$DOT/scripts/restore.sh" "${rest[@]}" $DRY ;;
        # pull the repo; the shell brought up to date (pulled or moved to SELL_REF, its required
        # packages and links — DOT_UPDATE: not its optional groups again); re-link home/ (new files,
        # dead links, niri includes); check the niri config; the running shell restarted and watched —
        # it doesn't load → everything back as before the update (lib/update.sh). Only these two
        # modules: an update never reinstalls or re-enables the rest.
        --update) # shellcheck source=lib/update.sh
                  . "$DOT/lib/update.sh"; update_main $DRY; exit $? ;;
        # back to the commits and home links of before the last --update (from a TTY too)
        # read-only: no sudo
        --doctor) # shellcheck source=lib/doctor.sh
                  . "$DOT/lib/doctor.sh"; doctor_main; exit $? ;;
        # read and approve the PKGBUILDs of the AUR packages the install builds (4.20): on this TTY,
        # no sudo — only the package names after it go on
        --aur-review) rest=(); for ((k = ai + 1; k < ${#args[@]}; k++)); do
                          case "${args[$k]}" in --lang) k=$((k + 1)) ;; --lang=*|--dry-run|-n) ;; *) rest+=("${args[$k]}") ;; esac
                      done
                      exec bash "$DOT/scripts/aur-review.sh" "${rest[@]}" ;;
        # a text file to attach to a bug report, private details masked (read-only)
        --report) # shellcheck source=lib/report.sh
                  . "$DOT/lib/report.sh"; f="$(report_main)"; say "Báo cáo: %1 (đã che tên máy, người dùng, IP, mật khẩu — xem lại trước khi gửi)" "$f"; exit 0 ;;
        # everything this installer added taken away (packages listed, not removed): lib/uninstall.sh
        --uninstall) # shellcheck source=lib/uninstall.sh
                     . "$DOT/lib/uninstall.sh"; uninstall_main $DRY; exit $? ;;
        --rollback) # shellcheck source=lib/update.sh
                    . "$DOT/lib/update.sh"; update_rollback; exit $? ;;
        # this installer's version (a release tag, else the commit) and the installed shell's (5.7 C8)
        -V|--version) printf 'hoangducdt-dot %s (%s)\n' "$(git -C "$DOT" describe --tags --always 2>/dev/null || echo ?)" "$(git -C "$DOT" log -1 --format=%cs 2>/dev/null)"
                      sd="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}"
                      [ -d "$sd/.git" ] && printf 'hoangducdt-sell %s (%s)\n' "$(git -C "$sd" describe --tags --always 2>/dev/null)" "$(git -C "$sd" log -1 --format=%cs 2>/dev/null)"
                      exit 0 ;;
        -h|--help) usage; exit 0 ;;
        *) t "Tuỳ chọn lạ: %1" "$a" >&2; echo >&2; exit 2 ;;
    esac
done

# The arguments checked before sudo and the network: a wrong part or file is said at once, not after
# a password and a network check (audit 7 R4#F5)
case "$MODE" in
    config) [ -r "${CFGFILE:-}" ] || { say "Không đọc được tệp cấu hình: %1" "${CFGFILE:-}" >&2; exit 2; }
            mods="" sets=()
            while IFS= read -r l || [ -n "$l" ]; do
                l="${l%%$'\r'}"; [[ "$l" =~ ^[[:space:]]*(#|$) ]] && continue
                # (KEY=- : empty, as the text installer reads "-" — audit 7 R3#L3)
                [[ "$l" =~ ^[A-Z][A-Z0-9_]*=-$ ]] && l="${l%-}"
                case "$l" in
                    MODULES=*) mods="${l#MODULES=}" ;;
                    [A-Z]*=*) k="${l%%=*}"
                        # (an option dropped since — ONEDRIVE_* at 5.11 — skipped, said: a file from an
                        # older install stopped the whole install; an unknown one stops, naming key and
                        # file — audit 11 R3#5)
                        # (only one no part declares: ONEDRIVE_DIR is the onedrive part's own — sell audit
                        # 6.160.8 R3b-H3)
                        case "$k" in ONEDRIVE_*) grep -qE "^# option: $k \|" "${DOT_MODULES:-$DOT/modules}"/*.sh 2>/dev/null \
                            || { say "Bỏ qua %1 trong %2: tuỳ chọn không còn dùng" "$k" "$CFGFILE" >&2; continue; } ;; esac
                        [[ "$k" =~ ^[A-Z][A-Z0-9_]*$ ]] && { grep -qE "^# option: $k \|" "${DOT_MODULES:-$DOT/modules}"/*.sh 2>/dev/null || grep -qE "^$k=" "$DOT/config.env" 2>/dev/null; } \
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

# sudo once, here on the TTY (its credentials are kept per terminal: the graphical front-end has
# none, so every command runs from this script), kept alive while THIS script runs — and dropped
# when it ends (keep-alive killed, `sudo -k`), whatever way it ends.
# The rest of the run, from here on, from a root-owned copy of this installer (lib/trust.sh dot_seal):
# a module's downloaded code (an AUR build…) runs as this user and could change this checkout —
# lib/common.sh, a module, config.env, a script copied as root, this very file (bash reads it as it
# goes) — and the TTY would run that with the ticket (audit 9 R2-H1). Made after the password, before
# any module; this script runs again from it (DOT = the copy, DOT_REPO = this checkout) and removes it
# at the end.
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

# ── before anything is installed ──
# shellcheck source=lib/preflight.sh
. "$DOT/lib/preflight.sh"
if [ -z "$DRY" ]; then
    net_ok || { say "Chưa có mạng (không tới được máy chủ gói). Wi-Fi: chạy nmtui (hoặc iwctl), rồi chạy lại install.sh." >&2; exit 1; }
    # the machine: too little room stops here; low memory, battery, BIOS are said (5.5 A6)
    # the system it is written for (CachyOS No Desktop, niri >= 26.04…): what is missing, said now
    # rather than an install left half-done; DOT_PREFLIGHT=warn goes on anyway (stops said as warnings)
    stops=0
    while IFS=$'\t' read -r kind msg arg; do
        [ -n "$kind" ] || continue
        if [ "$kind" = stop ] && [ "${DOT_PREFLIGHT:-}" != warn ]; then say "✗ $(t "$msg" "$arg")" >&2; stops=1; continue; fi
        say "⚠ $(t "$msg" "$arg")" >&2
    done < <(machine_check; system_check)
    [ $stops = 0 ] || { say "Máy chưa đủ điều kiện (các dòng ✗ ở trên) — chưa cài gì." >&2; exit 1; }
    # quickshell-git already there: kept (the shell's option "Quickshell build", auto), or swapped
    # for the release package when "release" is picked (modules/20-sell.sh qs_build)
    qsdev="$(qs_git)"
    [ -z "$qsdev" ] || say "Máy đang có %1 — được giữ nguyên (phần Shell, tuỳ chọn Bản Quickshell: auto); chọn release để về gói quickshell của repo." "$qsdev"
    have="$(existing_desktop)"
    if [ -n "$have" ]; then
        say "Máy này đã có giao diện khác: %1" "$have"
        say "Cài tiếp sẽ thay màn hình đăng nhập bằng SDDM (terminal và shell khác được giữ, trừ khi bạn chọn gỡ). Bộ cài dành cho CachyOS bản No Desktop."
        if [ -r /dev/tty ]; then
            t "Vẫn cài? [y/N] "; read -r ans </dev/tty || ans=""
            [[ "$ans" =~ ^[yYcC] ]] || { say "Đã huỷ."; exit 0; }
        fi
    fi
fi

defaults() { bash "$DOT/engine/run.sh" --list | awk -F'\t' '$4=="on" {printf "%s%s", (n++ ? "," : ""), $1}'; }
# the text installer (not exec: this script's exit trap must still run afterwards). AUR packages:
# read their PKGBUILDs first? Asked once (4.27), on the TTY, in the interactive text install only
# (--all / --config ask nothing: AUR_REVIEW from the file, else no) — the graphical one reads them
# in its window, on the summary page (4.29); a window that doesn't open lands here, and the text
# installer asks it after the language (DOT_AUR_ASK — audit 7 R3#L2)
tui() {
    [ -n "$DRY" ] || case "$MODE" in auto|gui|tui) export DOT_AUR_ASK=1 ;; esac
    bash "$DOT/lib/tui.sh" "$@" $DRY; exit $?
}

case "$MODE" in
    all) DOT_TUI_DEFAULTS=1 tui --run "$(defaults)" ;;
    # the parts of the last install that didn't finish (failed / never reached), with its picks
    # (options.env) — 5.5 A2
    config) DOT_TUI_DEFAULTS=1 tui --run "$mods" "${sets[@]}" ;;
    repair) say "Chạy lại: %1" "$REPAIR"
            DOT_TUI_DEFAULTS=1 tui --run "$REPAIR" --only ;;
    resume) say "Tiếp tục lần cài gần nhất: %1" "$left"
            DOT_TUI_DEFAULTS=1 tui --run "$left" --only ;;
    tui) tui ;;
esac

# ── graphical front-end: bootstrap what it needs, then talk to it through two FIFOs ──
need=()
command -v cage >/dev/null || need+=(cage)
command -v grim >/dev/null || need+=(grim)          # (the finished screen kept as a picture: 5.7 C9)
command -v paru >/dev/null || need+=(paru)          # (PKGBUILDs fetched for the summary page's review: 4.29)
command -v qs >/dev/null || need+=(quickshell qt6-svg qt6-5compat)
# (grep reads fc-list from a file descriptor, not a pipe: under pipefail `fc-list | grep -q` failed —
# grep stops at the first match, fc-list gets SIGPIPE — so both fonts were "missing" every run, audit 6 R1#M1)
fonts="$(fc-list 2>/dev/null)"
grep -qi "JetBrainsMono Nerd" <<< "$fonts" || need+=(ttf-jetbrains-mono-nerd)
grep -qi "Material Symbols" <<< "$fonts" || need+=(ttf-material-symbols-variable)
# Chinese in the language picker (the base module installs this font anyway)
[ -n "$(fc-list :lang=zh family 2>/dev/null)" ] || need+=(noto-fonts-cjk)
# -Syu always (even with nothing missing): a fresh system's package database is old (a plain -S
# can 404), and upgrading now means the install later doesn't swap Qt under the running front-end
[ ${#need[@]} -gt 0 ] && say "Cài phần cho giao diện cài đặt: %1" "${need[*]}"
if [ -n "$DRY" ]; then
    echo "[dry-run] sudo pacman -Syu --needed ${need[*]}"
    # a trial run installs nothing: without its programs (a fresh machine) the window can't open
    if ! command -v qs >/dev/null || { [ -z "${WAYLAND_DISPLAY:-}" ] && ! command -v cage >/dev/null; }; then
        say "Giao diện đồ hoạ cần các gói trên (chạy thử không cài gì) — dùng giao diện chữ."; tui
    fi
elif ! sudo pacman -Syu --needed --noconfirm "${need[@]}"; then
    say "Không cài được gói cho giao diện (xem lỗi pacman ở trên) — dùng giao diện chữ."; tui
fi

# a private run dir (never a guessable path someone else could have made)
RUN="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/hoangducdt-dot.XXXXXX")" || exit 1
mkfifo "$RUN/select" "$RUN/events"
# data drives not mounted yet: mounted read-only under $RUN/drives/<uuid> while the user picks
# folders ("uuid<TAB>path" lines in $RUN/drives.list); unmounted before the install runs
: > "$RUN/drives.list"
if [ -z "$DRY" ]; then
    while IFS=$'\x1f' read -r kind uuid _ _ _ _ mp; do
        [ "$kind" = drive ] && [ -z "$mp" ] || continue
        d="$RUN/drives/$uuid"; mkdir -p "$d"
        sudo mount -o ro,nosuid,nodev,noexec "UUID=$uuid" "$d" 2>/dev/null && printf '%s\t%s\n' "$uuid" "$d" >> "$RUN/drives.list"
    done < <(bash "$DOT/lib/detect.sh" | tr '\t' '\037')
fi
# the drives mounted read-only for the folder pickers; the list is kept while one is still mounted
# (a lazy unmount as a last resort), and nothing is ever deleted across a mount
unbrowse() {
    [ -f "$RUN/drives.list" ] || return 0
    local left=0 d
    while IFS=$'\t' read -r _ d; do
        sudo umount "$d" 2>/dev/null || sudo umount -l "$d" 2>/dev/null || { left=1; continue; }
        rmdir "$d" 2>/dev/null
    done < "$RUN/drives.list"
    [ $left = 0 ] && { rmdir "$RUN/drives" 2>/dev/null; rm -f "$RUN/drives.list"; }
}
# Ctrl-C / a closed TTY: the engine (pacman, paru…) is stopped too, then the ticket dropped — never
# an install going on alone without sudo and without a log
stop_engine() {
    [ -n "${eng:-}" ] && kill -0 "$eng" 2>/dev/null || return 0
    say "Đang dừng cài đặt…" >&2
    pkill -TERM -P "$eng" 2>/dev/null; kill -TERM "$eng" 2>/dev/null
    wait "$eng" 2>/dev/null
}
cleanup() {
    stop_engine
    [ -n "${gui:-}" ] && kill "$gui" 2>/dev/null       # the window too (it would stay up on a deleted FIFO)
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
    qs -p "$DOT/installer" >"$RUN/gui.log" 2>&1 &          # already in a graphical session
else
    # (cage has no scale of its own: a HiDPI laptop gets Qt's, from the panel's density — R3#9; nor
    # decorations: Qt would draw its own title bar, close button included, on the full-screen window)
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

# the front-end writes the chosen ids (or "cancel"), "@lang <vi|en|zh>", one KEY=VALUE line per option,
# then "@end". After a run it may send another choice ("Thử lại phần lỗi": the failed parts again);
# the install ends when the window closes.
# Read-write open: never blocks; if the front-end dies before choosing, stop instead of waiting.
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
unbrowse                                   # the drives module mounts them at their real places
logs="$DOT_LOGS"
round=0 rc=0
while :; do
    round=$((round + 1))
    sel="${lines[0]:-}"
    sets=()
    for l in "${lines[@]:1}"; do
        case "$l" in
            "@lang "*) export DOT_LANG="${l#@lang }"; i18n_load ;;     # the module titles, the messages here
            [A-Z_]*=*) sets+=(--set "$l") ;;
        esac
    done
    if [ "$sel" = cancel ] || [ -z "$sel" ]; then
        [ $round = 1 ] && { wait "$gui"; say "Đã huỷ."; exit 0; }
        break
    fi

    # the engine writes to a file; the front-end follows it. If the front-end dies, the install
    # carries on (nothing in the install ever writes into a pipe the front-end owns).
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
    . "$DOT/lib/redact.sh"; redact_file "$logs/$LOGPFX-events-latest.log"   # (5.5 A11)
    w="$(sed -n 's/^@module \([^ ]*\) warn.*/\1/p' "$engout" | tr '\n' ' ')"
    if [ $rc = 0 ] && [ -n "$DRY" ]; then say "Chạy thử xong — không cài gì."
    elif [ $rc = 0 ] && [ -n "$w" ]; then say "Cài xong, có phần bỏ qua (xem log): %1" "$w"
    elif [ $rc = 0 ]; then say "Cài xong."; else say "Có phần bị lỗi: %1" "$(sed -n 's/^@module \([^ ]*\) fail.*/\1/p' "$engout" | tr '\n' ' ')"; fi
    say "Log: %1 (tiến trình: %2)" "$logs/$LOGPFX-latest.log" "$logs/$LOGPFX-events-latest.log"
    # the system as the install left it: login screen, network, failed units, fstab (5.5 A9)
    if [ -z "$DRY" ]; then
        # shellcheck source=lib/doctor.sh
        . "$DOT/lib/doctor.sh"; row() { printf '%s %s\n' "$([ "$1" = ok ] && echo ✓ || echo ✗)" "$2"; }; doctor_system
    fi
    read_choice || break                   # the window closed: done
done
wait "$gui"
exit $rc
