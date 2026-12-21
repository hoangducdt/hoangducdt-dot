# shellcheck shell=bash
UPD_STATE="${UPD_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot}"
UPD_CFG="${UPD_CFG:-hoangducdt}"
UPD_WAIT="${UPD_WAIT:-20}"
SELL_DIR="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}"
UPD_RUN_RE='^[0-9]{8}-[0-9]{6}$'

declare -F say >/dev/null || say() { t "$@"; echo; }
# shellcheck source=trust.sh
declare -F dot_seal >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/trust.sh"

upd_shell_pid() { qs list --any-display -c "$UPD_CFG" 2>/dev/null | awk '/Process ID:/ { print $3; exit }'; }

upd_snapshot() {
    mkdir -p "$UPD_STATE" || return 1
    local sh="" br=""
    if ugit -C "$SELL_DIR" rev-parse --verify -q HEAD >/dev/null 2>&1; then
        sh="$(ugit -C "$SELL_DIR" rev-parse HEAD)"; br="$(ugit -C "$SELL_DIR" symbolic-ref -q --short HEAD)"
    fi
    printf 'dot\t%s\nshell\t%s\nbranch\t%s\nrun\t%s\n' "$(ugit -C "${DOT_REPO:-$DOT}" rev-parse HEAD)" "$sh" "$br" "${BACKUP##*/}" > "$UPD_STATE/update-last"
}

upd_trial() {
    local log="$UPD_STATE/update-trial.log" i
    mkdir -p "$UPD_STATE"
    for ((i = 0; i < 5; i++)); do qs kill --any-display -c "$UPD_CFG" >/dev/null 2>&1 || break; done
    for ((i = 0; i < 20; i++)); do [ -z "$(upd_shell_pid)" ] && break; sleep 0.25; done
    : > "$log"
    local run="$SELL_DIR/scripts/run.sh"; [ -x "$run" ] || run=qs
    # shellcheck disable=SC2016
    niri msg action spawn -- sh -c 'exec "$3" -c "$1" > "$2" 2>&1' sh "$UPD_CFG" "$log" "$run" >/dev/null 2>&1 || return 1
    for ((i = 0; i < UPD_WAIT * 4; i++)); do
        grep -q 'Failed to load configuration' "$log" && return 1
        if grep -q 'Configuration Loaded' "$log"; then
            sleep 3; [ -n "$(upd_shell_pid)" ]; return
        fi
        [ "$i" -ge 16 ] && [ -z "$(upd_shell_pid)" ] && return 1
        sleep 0.25
    done
    return 1
}

update_rollback() {
    local f="$UPD_STATE/update-last" k v dot="" sh="" br="" run="" fail=0
    [ -f "$f" ] || { say "Chưa có lần cập nhật nào để quay lại (%1)" "$f" >&2; return 1; }
    while IFS=$'\t' read -r k v; do
        case "$k" in dot) dot="$v" ;; shell) sh="$v" ;; branch) br="$v" ;; run) run="$v" ;; esac
    done < "$f"
    if ! [[ "$dot" =~ ^[0-9a-f]{40}$ ]] || ! [[ -z "$sh" || "$sh" =~ ^[0-9a-f]{40}$ ]] \
        || ! [[ -z "$br" || "$br" =~ ^[A-Za-z0-9._][A-Za-z0-9._/-]*$ ]] || ! [[ -z "$run" || "$run" =~ $UPD_RUN_RE ]]; then
        say "Bản ghi trước khi cập nhật bị hỏng, không dùng: %1" "$f" >&2; return 1
    fi
    say "Quay lại bản trước khi cập nhật…"
    if [ -n "$run" ] && [ -f "$HOME/.dotfiles-backup/$run/manifest.tsv" ]; then
        DOT_ROLLBACK=1 bash "$DOT/scripts/restore.sh" "$run" || fail=1
    fi
    ugit -C "${DOT_REPO:-$DOT}" reset -q --keep "$dot" || { say "Không đưa được %1 về bản cũ (có thay đổi tay?)" "${DOT_REPO:-$DOT}" >&2; fail=1; }
    if [ -n "$sh" ]; then
        if [ -n "$br" ]; then ugit -C "$SELL_DIR" checkout -q "$br" && ugit -C "$SELL_DIR" reset -q --keep "$sh"
        else ugit -C "$SELL_DIR" checkout -q --detach "$sh"; fi || { say "Không đưa được %1 về bản cũ (có thay đổi tay?)" "$SELL_DIR" >&2; fail=1; }
    fi
    return $fail
}

upd_fail() {
    local was="$1"
    if update_rollback; then
        if [ "$was" = 1 ]; then upd_trial || say "Shell bản cũ cũng không lên — xem %1" "$UPD_STATE/update-trial.log" >&2; fi
        say "Đã quay lại bản trước khi cập nhật."
    else
        say "Quay lại chưa trọn — xem các dòng trên; thử lại: install.sh --rollback" >&2
    fi
    return 1
}

upd_validate() {
    local v
    command -v niri >/dev/null && [ -f "$HOME/.config/niri/config.kdl" ] || return 0
    v="$(niri validate -c "$HOME/.config/niri/config.kdl" 2>&1)" || { printf '%s\n' "$v" >&2; return 1; }
}

upd_pull() {
    local stashed=0
    if [ -n "$(ugit -C "${DOT_REPO:-$DOT}" status --porcelain --untracked-files=no)" ]; then
        ugit -C "${DOT_REPO:-$DOT}" stash push -q -m "hoangducdt-dot --update $(date +%Y%m%d-%H%M%S)" || return 1
        stashed=1
    fi
    if ! ugit -C "${DOT_REPO:-$DOT}" pull -q --rebase; then
        ugit -C "${DOT_REPO:-$DOT}" rebase --abort >/dev/null 2>&1
        [ $stashed = 1 ] && ugit -C "${DOT_REPO:-$DOT}" stash pop -q
        return 1
    fi
    [ $stashed = 1 ] || return 0
    if ugit -C "${DOT_REPO:-$DOT}" stash apply -q >/dev/null 2>&1 && [ -z "$(ugit -C "${DOT_REPO:-$DOT}" diff --name-only --diff-filter=U)" ]; then
        ugit -C "${DOT_REPO:-$DOT}" stash drop -q
        return 0
    fi
    ugit -C "${DOT_REPO:-$DOT}" reset -q --hard HEAD
    say "Sửa đổi của bạn trong %1 trùng chỗ với bản mới — đã giữ trong git stash; xem: git -C %1 stash show -p" "${DOT_REPO:-$DOT}" >&2
    return 0
}

upd_preview() {
    ugit -C "${DOT_REPO:-$DOT}" fetch -q --tags --force 2>/dev/null || { say "Không tải được thông tin bản mới (mạng?) — vẫn cập nhật shell và liên kết."; UPD_OFFLINE=1; return 0; }
    local n; n=$(ugit -C "${DOT_REPO:-$DOT}" rev-list --count 'HEAD..@{u}' 2>/dev/null || echo 0)
    if [ "$n" = 0 ]; then say "Bộ cài đã là bản mới nhất."; return 0; fi
    say "Bản mới của bộ cài: %1 thay đổi" "$n"
    ugit -C "${DOT_REPO:-$DOT}" log --oneline --no-decorate -n 15 'HEAD..@{u}' | sed 's/^/    /'
    ugit -C "${DOT_REPO:-$DOT}" diff --stat=100 'HEAD...@{u}' | tail -n 1 | sed 's/^/    /'
    if [ -z "${DOT_YES:-}" ] && [ -t 0 ]; then
        local a; t "Cập nhật? [Y/n] "; read -r a || a=""
        [[ "$a" =~ ^[nNkK] ]] && { say "Đã huỷ — không đổi gì."; return 1; }
    fi
    return 0
}

upd_parts() { if [ -d "$SELL_DIR/.git" ]; then echo sell,home; else echo home; fi; }

update_main() {
    local dry="${1:-}" was=0
    if [ -n "$dry" ]; then
        echo "[dry-run] git -C $DOT pull --rebase (sửa đổi cục bộ: stash rồi áp lại)"
        DOT_UPDATE=1 DOT_TUI_DEFAULTS=1 bash "$DOT/lib/tui.sh" --run "$(upd_parts)" --only "$dry" || return 1
        upd_validate; return
    fi
    upd_preview || return 0
    say "Cập nhật cần quyền quản trị (sudo) — nhập mật khẩu một lần:"; sudo -v || return 1
    trap 'sudo -k 2>/dev/null' EXIT
    DOT_BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"; BACKUP="$DOT_BACKUP"; export DOT_BACKUP
    upd_snapshot || return 1
    [ -n "${NIRI_SOCKET:-}" ] && [ -n "$(upd_shell_pid)" ] && was=1
    [ -n "${UPD_OFFLINE:-}" ] || upd_pull || return 1
    DOT_REPO="$DOT"; export DOT_REPO
    dot_seal "$DOT_REPO" || { say "Không tạo được bản sao chỉ root ghi được của bộ cài (trong %1) — chưa cài gì." "$DOT_SEAL_BASE" >&2; return 1; }
    DOT="$DOT_SEALED"
    trap 'dot_unseal; sudo -k 2>/dev/null' EXIT
    DOT_UPDATE=1 DOT_TUI_DEFAULTS=1 bash "$DOT/lib/tui.sh" --run "$(upd_parts)" --only || { upd_fail $was; return 1; }
    [ -d "$SELL_DIR/.git" ] || { say "Đã cập nhật (không có shell Hoàng Đức Sell — chỉ cấu hình)."; return 0; }
    upd_validate || { upd_fail $was; return 1; }
    if [ $was = 0 ]; then
        say "Đã cập nhật. Để shell dùng bản mới: Cài đặt → Giới thiệu → Khởi động lại (hoặc: qs -c hoangducdt kill; niri msg action spawn -- ~/.config/quickshell/hoangducdt/scripts/run.sh)."
        say "Nếu shell bản mới không lên: %1" "${DOT_REPO:-$DOT}/install.sh --rollback"
        return 0
    fi
    say "Khởi động lại shell để thử bản mới…"
    if upd_trial; then say "Đã cập nhật — shell đang chạy bản mới."; return 0; fi
    say "Shell bản mới không lên (log: %1)." "$UPD_STATE/update-trial.log" >&2
    upd_fail 1
}
