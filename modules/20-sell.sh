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
# warn: Bỏ chọn được để dùng shell khác (Waybar, Noctalia…): khi đó không có màn hình đăng nhập theo theme của shell, và shell bạn chọn tự lo bar, thông báo, khoá màn hình.
# warn[en]: Can be left out to use another shell (Waybar, Noctalia…): then there is no login screen in the shell's theme, and your shell provides the bar, notifications and lock screen.
# warn[zh]: 可取消选择以使用其他外壳（Waybar、Noctalia…）：此时没有外壳主题的登录界面，状态栏、通知和锁屏由你选择的外壳提供。
# option: QS_PIN | choice:no,yes | no | Ghim Quickshell (không nâng cấp)
# label[en]: QS_PIN | Pin Quickshell (no upgrades)
# label[zh]: QS_PIN | 固定 Quickshell（不升级）
# hint: QS_PIN | Shell viết cho Quickshell 0.3.2. "yes" = thêm quickshell vào IgnorePkg của pacman.conf: pacman -Syu không nâng nó lên bản mới (Qt đổi thì máy tự build lại đúng bản đang có). "no" = nâng như mọi gói; shell tự báo ở Cài đặt → Giới thiệu khi chạy trên bản khác 0.3.
# hint[en]: QS_PIN | The shell is written for Quickshell 0.3.2. "yes" = add quickshell to pacman.conf's IgnorePkg: pacman -Syu won't upgrade it (on a Qt update the machine rebuilds the same version). "no" = upgraded like any package; the shell says so in Settings → About when it runs on another version than 0.3.
# hint[zh]: QS_PIN | 外壳为 Quickshell 0.3.2 编写。"yes" = 将 quickshell 加入 pacman.conf 的 IgnorePkg：pacman -Syu 不会升级它（Qt 更新时机器会自动重建同一版本）。"no" = 像其他软件包一样升级；外壳在非 0.3 版本上运行时会在 设置 → 关于 中提示。

# pacman.conf ($1) with quickshell in IgnorePkg, on stdout: added to the first IgnorePkg line in use,
# else a line of its own right after [options]; nothing printed when it is there already
ignorepkg_add() {
    grep -qE '^[[:space:]]*IgnorePkg[[:space:]]*=(.*[[:space:]=])?quickshell([[:space:]]|$)' "$1" && return 0
    if grep -qE '^[[:space:]]*IgnorePkg[[:space:]]*=' "$1"; then
        awk '!done && /^[[:space:]]*IgnorePkg[[:space:]]*=/ { sub(/[[:space:]]+$/, ""); print $0 " quickshell"; done = 1; next } { print }' "$1"
    else
        awk '{ print } !done && /^\[options\]/ { print "IgnorePkg = quickshell"; done = 1 }' "$1"
    fi
}
qs_pin() {
    local conf="${PACMAN_CONF:-/etc/pacman.conf}" new
    new="$(ignorepkg_add "$conf")"
    [ -n "$new" ] && [ "$new" != "$(cat -- "$conf")" ] || return 0
    info "Ghim Quickshell: IgnorePkg = quickshell ($conf)"
    printf '%s\n' "$new" | root_write "$conf" || soft_fail "Không ghi được $conf"
}

main() {
    local dir="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}" ref="${SELL_REF:-}"
    # a release of this installer (checked out at a tag) installs the shell's release of the same
    # name — both repos are tagged together (docs/RELEASE.md) — never the newest commit on its branch
    # while the installer holds a sudo ticket (audit 3 R2#7)
    [ -n "$ref" ] || ref="$(git -C "$DOT" describe --exact-match --tags HEAD 2>/dev/null || true)"
    # a usable clone: a commit checked out and the installer there (a clone cut off half-way has
    # .git but neither)
    if [ -d "$dir/.git" ] && git -C "$dir" rev-parse --verify -q HEAD >/dev/null 2>&1 && [ -f "$dir/scripts/install.sh" ]; then
        info "Cập nhật shell ($dir)"
        if [ -n "$ref" ]; then
            run git -C "$dir" fetch -q --tags origin && run git -C "$dir" checkout -q --detach "$ref" || warn "Không chuyển được shell sang $ref — dùng bản đang có"
        else
            run git -C "$dir" pull --ff-only -q || warn "Không cập nhật được shell — dùng bản đang có"
        fi
    else
        if [ -e "$dir" ]; then
            warn "Thư mục shell hỏng (lần tải trước bị ngắt?) — chuyển sang $BACKUP/hoangducdt-sell"
            run mkdir -p "$BACKUP"; run mv "$dir" "$BACKUP/hoangducdt-sell" || return 1
        fi
        info "Tải shell: $SELL_REPO${ref:+ ($ref)}"
        run mkdir -p "$(dirname "$dir")"
        # cloned beside, moved in place only once complete
        run rm -rf "$dir.part"          # (left by a clone cut off before)
        run git clone -q "$SELL_REPO" "$dir.part" || { run rm -rf "$dir.part"; return 1; }
        if [ -n "$ref" ]; then run git -C "$dir.part" checkout -q --detach "$ref" || { warn "Không có phiên bản $ref"; run rm -rf "$dir.part"; return 1; }; fi
        run mv "$dir.part" "$dir" || return 1
    fi
    # an update (install.sh --update): the required packages, the links, and only the optional groups
    # the shell added since (noted in $known) — the ones known before stay as the user left them
    # (removed ones are not installed again). No note yet (installed before it was kept): the groups
    # whose packages are all there count as known — one missing a package is installed (once).
    local known="${DOT_STATE:-$HOME/.local/state/hoangducdt-dot}/sell-groups" groups="all" now="" g base
    [ -f "$dir/scripts/install.sh" ] && now="$(bash "$dir/scripts/install.sh" --list groups 2>/dev/null | awk -F'\t' 'NF >= 3 && $1 ~ /^[a-z0-9-]+$/ { print $1 }')"
    if [ "${DOT_UPDATE:-}" = 1 ]; then
        if [ -f "$known" ]; then base="$(cat "$known")"
        else
            base=""
            for g in $now; do
                # shellcheck disable=SC2046  # (package names: one word each)
                pacman -T $(bash "$dir/scripts/install.sh" --list "$g") >/dev/null 2>&1 && base+="$g"$'\n'
            done
        fi
        groups="$(comm -13 <(printf '%s\n' "$base" | sed '/^$/d' | sort -u) <(printf '%s\n' "$now" | sed '/^$/d' | sort -u) | paste -sd, -)"
        [ -n "$groups" ] && info "Nhóm tuỳ chọn mới của shell: $groups"
    fi
    local args=(--yes --groups "${groups:-none}" --no-services --progress)
    dry && args+=(--dry-run)
    if dry && [ ! -x "$dir/scripts/install.sh" ]; then echo "[dry-run] $dir/scripts/install.sh ${args[*]}"
    else
        # (its AUR packages built this installer's way: never beside the sudo ticket, AUR_REVIEW kept)
        SELL_AUR_CMD="bash $DOT/scripts/aur-build.sh" bash "$dir/scripts/install.sh" "${args[@]}" || return 1
        dry || [ -z "$now" ] || { mkdir -p "$(dirname "$known")" && printf '%s\n' "$now" > "$known"; }
    fi
    quickshell_qt_hook
    [ "${QS_PIN:-no}" = yes ] && qs_pin
    return 0
}

# After a Qt / quickshell update the machine rebuilds quickshell by itself when it was built on
# another Qt (it would crash) — nobody is asked to build: the pacman hook starts a root service,
# which builds as nobody in a folder of its own (makepkg refuses root; nothing of this account is
# used: audit 4 R2#1), checks the package and installs it. The check and the rebuild are copied
# root-owned (root never runs a file this user can change).
# Rebuilt now (the install) by the same root service as after a Qt update: built as nobody, the
# package checked — never makepkg of a downloaded PKGBUILD next to the install's sudo ticket (audit 4 R2#11)
qs_rebuild_now() { run as_root systemctl start hoangducdt-quickshell-rebuild.service; }
quickshell_qt_hook() {
    local lib=/usr/local/lib/hoangducdt-dot hook=/etc/pacman.d/hooks/hoangducdt-quickshell-qt.hook
    local chk=$lib/quickshell-qt-check.sh rb=$lib/rebuild-quickshell.sh unit=/etc/systemd/system/hoangducdt-quickshell-rebuild.service
    sed "s|@DOT@|$DOT|g" "$DOT/scripts/quickshell-qt-check.sh" | root_write "$chk" || { soft_fail "Không ghi được $chk"; return 0; }
    root_write "$rb" < "$DOT/scripts/rebuild-quickshell.sh" || { soft_fail "Không ghi được $rb"; return 0; }
    printf '%s\n' '[Unit]' 'Description=Build quickshell again on the Qt installed (hoangducdt-dot)' \
        'Wants=network-online.target' 'After=network-online.target' '' \
        '[Service]' 'Type=oneshot' "ExecStart=/bin/bash $rb --auto" 'Nice=10' 'IOSchedulingClass=idle' \
        | root_write "$unit" || { soft_fail "Không ghi được $unit"; return 0; }
    as_root systemctl daemon-reload || true
    printf '%s\n' '[Trigger]' 'Operation = Install' 'Operation = Upgrade' 'Type = Package' 'Target = qt6-base' 'Target = quickshell' '' \
        '[Action]' 'Description = quickshell: same Qt as the system?' 'When = PostTransaction' "Exec = /bin/sh $chk --hook" \
        | root_write "$hook" || soft_fail "Không ghi được $hook"
    # the hook only runs at the next Qt / quickshell update: a mismatch already there (the repo's
    # quickshell built on an older Qt, as on a fresh CachyOS) is rebuilt now, while the install holds
    # sudo — a clean install leaves nothing to fix. Only when that fails: said in the summary and
    # as a step the shell shows (Settings → About) until they match (R3#7)
    local msg; msg="$(sh "$DOT/scripts/quickshell-qt-check.sh" "${SELL_QS_BIN:-}" 2>/dev/null | sed "s|@DOT@|$DOT|g")"
    [ -n "$msg" ] || return 0
    # the background rebuild already at it (a Qt update in this run's pacman -Syu): not a second one
    if systemctl is-active --quiet hoangducdt-quickshell-rebuild.service 2>/dev/null; then
        info "Quickshell đang được build lại ở nền (journalctl -u hoangducdt-quickshell-rebuild)"; return 0
    fi
    info "Quickshell được build trên bản Qt khác — build lại cho khớp Qt của máy (vài phút)"
    if qs_rebuild_now; then
        if dry; then msg=""; else msg="$(sh "$DOT/scripts/quickshell-qt-check.sh" "${SELL_QS_BIN:-}" 2>/dev/null | sed "s|@DOT@|$DOT|g")"; fi
    fi
    if [ -n "$msg" ]; then
        printf '%s\n' "$msg" >&2
        soft_fail "$(printf '%s' "$msg" | head -n1 | sed 's/^!! *//')"
        next_step quickshell-rebuild
    fi
}
