# shellcheck shell=bash
# title: Shell Hoàng Đức Sell
# desc: Giao diện desktop: thanh trạng thái, dock, thông báo, màn khoá, trình mở ứng dụng và trang Cài đặt.
# desc[en]: The desktop: status bar, dock, notifications, lock screen, app launcher and Settings.
# desc[zh]: 桌面界面：状态栏、程序坞、通知、锁屏、应用启动器和设置。
# detail: Desktop shell (bar, dock, panel, launcher, thông báo, màn khoá…) — tải về rồi chạy scripts/install.sh của nó
# title[en]: Hoàng Đức Sell shell
# detail[en]: Desktop shell (bar, dock, panels, launcher, notifications, lock screen…) — downloads it and runs its scripts/install.sh
# title[zh]: Hoàng Đức Sell 桌面外壳
# detail[zh]: 桌面外壳（状态栏、程序坞、面板、启动器、通知、锁屏…）——下载后运行其 scripts/install.sh
# default: on
# group: Hệ thống
# warn: Bỏ chọn được để dùng shell khác: khi đó không có màn hình đăng nhập theo theme của shell, và shell bạn chọn tự lo bar, thông báo, khoá màn hình.
# warn[en]: Can be left out to use another shell: then there is no login screen in the shell's theme, and your shell provides the bar, notifications and lock screen.
# warn[zh]: 可取消选择以使用其他外壳：此时没有外壳主题的登录界面，状态栏、通知和锁屏由你选择的外壳提供。
# option: QS_BUILD | choice:auto,release,git | auto | Bản Quickshell
# label[en]: QS_BUILD | Quickshell build
# label[zh]: QS_BUILD | Quickshell 版本
# hint: QS_BUILD | "release" = gói quickshell của repo (0.3.2, đã kiểm kỹ nhất; máy tự build lại khi Qt đổi). "git" = quickshell-git từ AUR (bản mới nhất của nhánh chính, build trên máy vài phút; Qt đổi thì build lại bằng scripts/rebuild-quickshell.sh). "auto" = giữ bản đang có (chưa có thì release).
# hint[en]: QS_BUILD | "release" = the repo's quickshell package (0.3.2, the most tested; rebuilt by the machine itself on a Qt update). "git" = quickshell-git from the AUR (the newest of its main branch, built on the machine in a few minutes; on a Qt update rebuild it with scripts/rebuild-quickshell.sh). "auto" = keep the one installed (none yet: release).
# hint[zh]: QS_BUILD | "release" = 仓库的 quickshell 软件包（0.3.2，测试最充分；Qt 更新时机器自动重建）。"git" = 来自 AUR 的 quickshell-git（主分支最新版，在本机构建需几分钟；Qt 更新后用 scripts/rebuild-quickshell.sh 重建）。"auto" = 保留已安装的版本（尚未安装则用 release）。
# option: QS_PIN | choice:no,yes | no | Ghim Quickshell (không nâng cấp)
# when: QS_PIN | QS_BUILD!=git
# label[en]: QS_PIN | Pin Quickshell (no upgrades)
# label[zh]: QS_PIN | 固定 Quickshell（不升级）
# hint: QS_PIN | Shell viết cho Quickshell 0.3.2. "yes" = thêm quickshell vào IgnorePkg của pacman.conf: pacman -Syu không nâng nó lên bản mới (Qt đổi thì máy tự build lại đúng bản đang có). "no" = nâng như mọi gói (ghim do bộ cài thêm thì được gỡ); shell tự báo ở Cài đặt → Giới thiệu khi chạy trên bản khác 0.3.
# hint[en]: QS_PIN | The shell is written for Quickshell 0.3.2. "yes" = add quickshell to pacman.conf's IgnorePkg: pacman -Syu won't upgrade it (on a Qt update the machine rebuilds the same version). "no" = upgraded like any package (a pin the installer added is removed); the shell says so in Settings → About when it runs on another version than 0.3.
# hint[zh]: QS_PIN | 外壳为 Quickshell 0.3.2 编写。"yes" = 将 quickshell 加入 pacman.conf 的 IgnorePkg：pacman -Syu 不会升级它（Qt 更新时机器会自动重建同一版本）。"no" = 像其他软件包一样升级（安装程序添加的锁定会被移除）；外壳在非 0.3 版本上运行时会在 设置 → 关于 中提示。

ignorepkg_add() {
    grep -qE '^[[:space:]]*IgnorePkg[[:space:]]*=(.*[[:space:]=])?quickshell([[:space:]]|$)' "$1" && return 0
    if grep -qE '^[[:space:]]*IgnorePkg[[:space:]]*=' "$1"; then
        awk '!done && /^[[:space:]]*IgnorePkg[[:space:]]*=/ { sub(/[[:space:]]+$/, ""); print $0 " quickshell"; done = 1; next } { print }' "$1"
    else
        awk '{ print } !done && /^\[options\]/ { print "IgnorePkg = quickshell"; done = 1 }' "$1"
    fi
}
ignorepkg_del() {
    grep -qE '^[[:space:]]*IgnorePkg[[:space:]]*=(.*[[:space:]=])?quickshell([[:space:]]|$)' "$1" || return 0
    awk '/^[[:space:]]*IgnorePkg[[:space:]]*=/ {
            k = $0; sub(/=.*/, "", k); v = $0; sub(/^[^=]*=/, "", v); n = split(v, w, /[[:space:]]+/); out = ""
            for (i = 1; i <= n; i++) if (w[i] != "" && w[i] != "quickshell") out = out (out == "" ? "" : " ") w[i]
            if (out == "") next
            sub(/[[:space:]]+$/, "", k); print k " = " out; next }
        { print }' "$1"
}
SELL_SYSTEM_FILES="/usr/lib/hoangducdt/plymouth-video
/usr/lib/hoangducdt/nm-dns
/usr/lib/hoangducdt/lan-name
/usr/lib/hoangducdt/firewall
/usr/lib/hoangducdt/lid
/usr/lib/hoangducdt/drives
/usr/lib/hoangducdt/docker-dir
/usr/lib/hoangducdt/printers
/usr/lib/hoangducdt/login-ctl
/usr/share/polkit-1/actions/org.hoangducdt.sell.policy
/etc/udev/rules.d/90-hoangducdt-kbd-leds.rules
/usr/lib/hoangducdt/cpu-power
/etc/systemd/system/hoangducdt-cpu-power.service
/etc/systemd/system/hoangducdt-cpu-power.socket
/usr/lib/firefox/browser/extensions/sell-get@hoangducdt.github.io.xpi
/usr/lib/firefox/browser/defaults/preferences/hoangducdt-sell.js"
qs_build_now() { if [ "$(pacman -Qq quickshell-git 2>/dev/null)" = quickshell-git ]; then echo git; else echo release; fi; }
qs_build() {
    local want="${QS_BUILD:-auto}" now
    now="$(qs_build_now)"
    [ "$want" = auto ] && want="$now"
    [ "$want" = "$now" ] && return 0
    case "$want" in
        git)
            info "Quickshell: chuyển sang quickshell-git (build từ AUR — vài phút)"
            AUR_REPLACE=quickshell aur_build quickshell-git && return 0
            soft_fail "Chưa chuyển được sang quickshell-git — vẫn dùng bản phát hành (xem log; PKGBUILD chưa duyệt: install.sh --aur-review quickshell-git)" ;;
        release)
            info "Quickshell: chuyển về bản phát hành (gói quickshell của repo)"
            as_root pacman -Sw --noconfirm quickshell || { soft_fail "Không tải được gói quickshell — vẫn dùng quickshell-git"; return 0; }
            as_root pacman -Rdd --noconfirm quickshell-git || { soft_fail "Không gỡ được quickshell-git"; return 0; }
            as_root pacman -S --noconfirm quickshell || soft_fail "Không cài được quickshell sau khi gỡ quickshell-git — cài tay: sudo pacman -S quickshell" ;;
        *) warn "QS_BUILD lạ: %1 (auto | release | git)" "$want" ;;
    esac
    return 0
}
QS_PIN_MARK="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/qs-pinned"
qs_pin() {
    local conf="${PACMAN_CONF:-/etc/pacman.conf}" new
    new="$(ignorepkg_add "$conf")"
    [ -n "$new" ] && [ "$new" != "$(cat -- "$conf")" ] || return 0
    info "Ghim Quickshell: IgnorePkg = quickshell (%1)" "$conf"
    printf '%s\n' "$new" | root_write "$conf" || { soft_fail "Không ghi được %1" "$conf"; return 0; }
    dry || { mkdir -p "$(dirname "$QS_PIN_MARK")" && : > "$QS_PIN_MARK"; }
}
qs_unpin() {
    local conf="${PACMAN_CONF:-/etc/pacman.conf}" new
    [ -e "$QS_PIN_MARK" ] || return 0
    new="$(ignorepkg_del "$conf")"
    if [ -n "$new" ] && [ "$new" != "$(cat -- "$conf")" ]; then
        info "Bỏ ghim Quickshell: gỡ quickshell khỏi IgnorePkg (%1)" "$conf"
        printf '%s\n' "$new" | root_write "$conf" || { soft_fail "Không ghi được %1" "$conf"; return 0; }
    fi
    dry || rm -f -- "$QS_PIN_MARK"
}

sell_update() {
    local dir="$1" ref="$2" br
    if [ -n "$ref" ]; then
        run ugit -C "$dir" fetch -q --tags --force origin && run ugit -C "$dir" checkout -q --detach "$ref" || soft_fail "Không chuyển được shell sang %1 — dùng bản đang có" "$ref"
        return 0
    fi
    if ! ugit -C "$dir" symbolic-ref -q HEAD >/dev/null 2>&1; then
        run ugit -C "$dir" fetch -q origin || { soft_fail "Không cập nhật được shell (không tải được từ origin) — dùng bản đang có"; return 0; }
        br="$(ugit -C "$dir" symbolic-ref --short -q refs/remotes/origin/HEAD 2>/dev/null)"
        [ -n "$br" ] || { run ugit -C "$dir" remote set-head origin -a >/dev/null 2>&1; br="$(ugit -C "$dir" symbolic-ref --short -q refs/remotes/origin/HEAD 2>/dev/null)"; }
        br="${br#origin/}"
        if [ -z "$br" ] || ! run ugit -C "$dir" checkout -q "$br"; then
            soft_fail "Không cập nhật được shell (không về được nhánh mặc định%1) — dùng bản đang có" "${br:+ $br}"; return 0
        fi
    fi
    run ugit -C "$dir" pull --ff-only -q || soft_fail "Không cập nhật được shell — dùng bản đang có"
    return 0
}

sell_group_pkgs() {
    local s="$1" g p; shift
    for g in "$@"; do
        while IFS= read -r p; do [[ "$p" =~ ^[a-z0-9][a-z0-9.+_@-]*$ ]] && printf '%s %s\n' "$g" "$p"; done < <(untrusted bash "$s/scripts/install.sh" --list "$g" 2>/dev/null)
    done
}
sell_groups_off() {
    local g on off=()
    for g in $1; do
        case "$g" in
            onedrive|gdrive) systemctl --user is-enabled --quiet "sell-$g.service" 2>/dev/null; on=$? ;;
            fingerprint) pacman -Qq fprintd >/dev/null 2>&1; on=$? ;;
            *) on=1 ;;
        esac
        [ "$on" = 0 ] || off+=("$g")
    done
    (IFS='|'; printf '%s' "${off[*]}")
}
sell_added_pkgs() {
    local old="$1" new="$2" g p q
    while read -r g p; do
        [ -n "$p" ] && ! grep -qxF -- "$g $p" <<< "$old" || continue
        grep -q -- "^$g " <<< "$old" || { [ -z "$old" ] || printf '%s\n' "$p"; continue; }
        while read -r _ q; do pacman -Qq "$q" >/dev/null 2>&1 && { printf '%s\n' "$p"; break; }; done < <(grep -- "^$g " <<< "$old")
    done <<< "$new" | sort -u
}

main() {
    local dir="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}" ref="${SELL_REF:-}"
    [ -n "$ref" ] || ref="$(ugit -C "${DOT_REPO:-$DOT}" describe --exact-match --tags HEAD 2>/dev/null || true)"
    local pkfile="${DOT_STATE:-$HOME/.local/state/hoangducdt-dot}/sell-group-pkgs" pkold="" pknow=""
    if [ "${DOT_UPDATE:-}" = 1 ]; then
        if [ -f "$pkfile" ]; then pkold="$(cat -- "$pkfile")"
        elif [ -f "$dir/scripts/install.sh" ]; then
            # shellcheck disable=SC2046
            pkold="$(sell_group_pkgs "$dir" $(untrusted bash "$dir/scripts/install.sh" --list groups 2>/dev/null | awk -F'\t' 'NF >= 3 && $1 ~ /^[a-z0-9-]+$/ { print $1 }'))"
            if ! dry && [ -n "$pkold" ]; then mkdir -p "$(dirname "$pkfile")" && printf '%s\n' "$pkold" > "$pkfile"; fi
        fi
    fi
    if [ -d "$dir/.git" ] && ugit -C "$dir" rev-parse --verify -q HEAD >/dev/null 2>&1 && [ -f "$dir/scripts/install.sh" ]; then
        info "Cập nhật shell (%1)" "$dir"
        sell_update "$dir" "$ref"
    else
        if [ -e "$dir" ]; then
            warn "Thư mục shell hỏng (lần tải trước bị ngắt?) — chuyển sang %1/hoangducdt-sell" "$BACKUP"
            run mkdir -p "$BACKUP"; run mv "$dir" "$BACKUP/hoangducdt-sell" || return 1
        fi
        info "Tải shell: %1%2" "$SELL_REPO" "${ref:+ ($ref)}"
        run mkdir -p "$(dirname "$dir")"
        run rm -rf "$dir.part"
        run ugit clone -q "$SELL_REPO" "$dir.part" || { run rm -rf "$dir.part"; return 1; }
        if [ -n "$ref" ]; then run ugit -C "$dir.part" checkout -q --detach "$ref" || { warn "Không có phiên bản %1" "$ref"; run rm -rf "$dir.part"; return 1; }; fi
        run mv "$dir.part" "$dir" || return 1
    fi
    local src="$dir"
    if ! dry && sell_seal "$dir"; then src="$SELL_SEALED"
    elif ! dry; then
        src=""
        soft_fail "Không lấy được bản shell đang có (%1) từ %2 để chạy bộ cài của nó — chưa cài gói và trợ giúp hệ thống của shell lần này (có mạng thì chạy lại: install.sh --repair sell)" "$(ugit -C "$dir" rev-parse --short HEAD 2>/dev/null)" "$SELL_REPO"
    fi
    local SELL_GROUPS_OWNED="fingerprint onedrive gdrive" SELL_GROUPS_OPTIN="cliphist loginmanager"
    local known="${DOT_STATE:-$HOME/.local/state/hoangducdt-dot}/sell-groups" groups="" now="" g base
    [ -n "$src" ] && [ -f "$src/scripts/install.sh" ] && now="$(bash "$src/scripts/install.sh" --list groups 2>/dev/null | awk -F'\t' 'NF >= 3 && $1 ~ /^[a-z0-9-]+$/ { print $1 }')"
    if [ "${DOT_UPDATE:-}" = 1 ]; then
        if [ -f "$known" ]; then base="$(cat "$known")"
        else
            base=""
            for g in $now; do
                # shellcheck disable=SC2046
                pacman -T $(bash "$src/scripts/install.sh" --list "$g") >/dev/null 2>&1 && base+="$g"$'\n'
            done
        fi
        groups="$(comm -13 <(printf '%s\n' "$base" | sed '/^$/d' | sort -u) <(printf '%s\n' "$now" | sed '/^$/d' | sort -u) | paste -sd, -)"
        [ -n "$groups" ] && info "Nhóm tuỳ chọn mới của shell: %1" "$groups"
    elif [ -n "$now" ]; then groups="$(printf '%s\n' "$now" | paste -sd, -)"
    fi
    groups="$(printf '%s\n' "${groups//,/$'\n'}" | grep -vxF -f <(printf '%s\n' $SELL_GROUPS_OWNED $SELL_GROUPS_OPTIN) | paste -sd, -)"
    qs_build
    if dry && [ -n "${DOT_PLAN:-}" ]; then
        local sf
        sf="$(bash "$src/scripts/install.sh" --list system 2>/dev/null)" || sf=""
        [ -n "$sf" ] || sf="$SELL_SYSTEM_FILES"
        while IFS= read -r g; do [ -n "$g" ] && plan shellfile "$g"; done <<< "$sf"
    fi
    local args=(--yes --groups "${groups:-none}" --no-services --progress)
    dry && args+=(--dry-run)
    if dry && [ ! -x "$dir/scripts/install.sh" ]; then echo "[dry-run] $dir/scripts/install.sh ${args[*]}"
    elif [ -z "$src" ]; then untrusted bash "$dir/scripts/link.sh" || return 1
    else
        SELL_LOGIN_SCREEN=skip SELL_AUR_CMD="bash $DOT/scripts/aur-build.sh" bash "$src/scripts/install.sh" "${args[@]}" | progress_tr
        local rc=${PIPESTATUS[0]}
        # shellcheck disable=SC2086
        pknow="$(sell_group_pkgs "$src" $now)"
        if ! dry && [ "$rc" = 0 ] && [ "$src" != "$dir" ]; then
            case "$(login_screen_state "$src")" in
                stale) info "Màn hình đăng nhập: bản mới"; login_screen_update "$src" ;;
                move) info "Màn hình đăng nhập: chuyển từ SDDM sang màn của shell"; login_screen "$src" || soft_fail "Chưa chuyển được khỏi SDDM — thử lại: install.sh --repair login" ;;
            esac
        fi
        if [ "$src" != "$dir" ]; then untrusted bash "$dir/scripts/link.sh" || rc=1; sell_unseal; fi
        [ "$rc" = 0 ] || return 1
        dry || [ -z "$now" ] || { mkdir -p "$(dirname "$known")" && printf '%s\n' "$now" > "$known"; }
        if ! dry && [ -n "$pknow" ]; then
            local -a add
            local off; off="$(sell_groups_off "$SELL_GROUPS_OWNED")"
            mapfile -t add < <(sell_added_pkgs "$pkold" "$(grep -vE "^(${off:-none}) " <<< "$pknow")")
            if [ ${#add[@]} -gt 0 ]; then
                info "Gói mới của nhóm đang dùng trong shell: %1" "${add[*]}"
                pkg_install "${add[@]}"
            fi
            local -a miss
            mapfile -t miss < <({ printf '%s\n' "${add[@]}"; awk -v gs=",$groups," 'index(gs, "," $1 ",") { print $2 }' <<< "$pknow"; } | sed '/^$/d' | sort -u | while IFS= read -r p; do pacman -T "$p" >/dev/null 2>&1 || printf '%s\n' "$p"; done)
            if [ ${#miss[@]} -gt 0 ]; then
                soft_fail "Chưa cài được gói tuỳ chọn của shell: %1 — lần cập nhật sau sẽ thử lại (hoặc: install.sh --repair sell)" "${miss[*]}"
                pknow="$(grep -vE " ($(printf '%s\n' "${miss[@]}" | sed 's/[.+]/\\&/g' | paste -sd'|' -))$" <<< "$pknow")"
            fi
            printf '%s\n' "$pknow" > "$pkfile"
        fi
    fi
    quickshell_qt_hook
    if [ "${QS_PIN:-no}" = yes ] && [ "$(qs_build_now)" = release ]; then qs_pin; else qs_unpin; fi
    return 0
}

# shellcheck source=../lib/loginscreen.sh
. "$DOT/lib/loginscreen.sh"
# shellcheck source=../lib/qshook.sh
. "$DOT/lib/qshook.sh"
qs_rebuild_now() { run as_root systemctl start hoangducdt-quickshell-rebuild.service; }
quickshell_qt_hook() {
    local chk
    chk="$(qsh_check_text "${DOT_REPO:-$DOT}" "$DOT/scripts/quickshell-qt-check.sh")" || { soft_fail "Đường dẫn bộ cài (%1) có ký tự không dùng được trong script của root — chưa cài hook Qt; chuyển bộ cài sang thư mục khác rồi chạy lại: install.sh --repair sell" "${DOT_REPO:-$DOT}"; return 0; }
    printf '%s\n' "$chk" | root_write "$QSH_CHK" || { soft_fail "Không ghi được %1" "$QSH_CHK"; return 0; }
    root_write "$QSH_RB" < "$DOT/scripts/rebuild-quickshell.sh" || { soft_fail "Không ghi được %1" "$QSH_RB"; return 0; }
    qsh_unit_text | root_write "$QSH_UNIT" || { soft_fail "Không ghi được %1" "$QSH_UNIT"; return 0; }
    as_root systemctl daemon-reload || true
    qsh_hook_text | root_write "$QSH_HOOK" || soft_fail "Không ghi được %1" "$QSH_HOOK"
    local msg; msg="$(sh "$DOT/scripts/quickshell-qt-check.sh" "${SELL_QS_BIN:-}" 2>/dev/null)"; msg="${msg//@DOT@/"${DOT_REPO:-$DOT}"}"
    [ -n "$msg" ] || return 0
    if qsh_rebuilding; then
        info "Quickshell đang được build lại ở nền (journalctl -u hoangducdt-quickshell-rebuild)"; return 0
    fi
    info "Quickshell được build trên bản Qt khác — build lại cho khớp Qt của máy (vài phút)"
    if qs_rebuild_now; then
        if dry; then msg=""; else msg="$(sh "$DOT/scripts/quickshell-qt-check.sh" "${SELL_QS_BIN:-}" 2>/dev/null)"; msg="${msg//@DOT@/"${DOT_REPO:-$DOT}"}"; fi
    fi
    if [ -n "$msg" ]; then
        printf '%s\n' "$msg" >&2
        soft_fail "$(printf '%s' "$msg" | head -n1 | sed 's/^!! *//')"
        next_step quickshell-rebuild
    fi
}
