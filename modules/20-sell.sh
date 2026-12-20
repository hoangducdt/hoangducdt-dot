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
# pacman.conf ($1) without quickshell in the IgnorePkg lines in use, on stdout (a line left empty
# removed); nothing printed when it isn't there
ignorepkg_del() {
    grep -qE '^[[:space:]]*IgnorePkg[[:space:]]*=(.*[[:space:]=])?quickshell([[:space:]]|$)' "$1" || return 0
    awk '/^[[:space:]]*IgnorePkg[[:space:]]*=/ {
            k = $0; sub(/=.*/, "", k); v = $0; sub(/^[^=]*=/, "", v); n = split(v, w, /[[:space:]]+/); out = ""
            for (i = 1; i <= n; i++) if (w[i] != "" && w[i] != "quickshell") out = out (out == "" ? "" : " ") w[i]
            if (out == "") next
            sub(/[[:space:]]+$/, "", k); print k " = " out; next }
        { print }' "$1"
}
# the shell's installer's system files (its scripts/install.sh --list system), for a plan made before
# the shell is downloaded
SELL_SYSTEM_FILES="/usr/lib/hoangducdt/sddm-install
/usr/lib/hoangducdt/plymouth-video
/usr/lib/hoangducdt/nm-dns
/usr/lib/hoangducdt/lan-name
/usr/lib/hoangducdt/firewall
/usr/lib/hoangducdt/autologin
/usr/lib/hoangducdt/lid
/usr/lib/hoangducdt/drives
/usr/share/polkit-1/actions/org.hoangducdt.sell.policy
/etc/udev/rules.d/90-hoangducdt-kbd-leds.rules"
# Quickshell installed now: "git" (quickshell-git) or "release"
qs_build_now() { if [ "$(pacman -Qq quickshell-git 2>/dev/null)" = quickshell-git ]; then echo git; else echo release; fi; }
# QS_BUILD: swap to the build picked ("auto": the one there) — before the shell's installer, whose
# package list asks for "quickshell" (quickshell-git provides it: kept). The two conflict, and pacman
# --noconfirm answers "no" to removing one, so the swap is done in two steps, the old one removed
# only once the new one is at hand (built / downloaded).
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
# the pin the installer added (one the user had before is theirs: never removed — audit 10 R3#7)
QS_PIN_MARK="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/qs-pinned"
qs_pin() {
    local conf="${PACMAN_CONF:-/etc/pacman.conf}" new
    new="$(ignorepkg_add "$conf")"
    [ -n "$new" ] && [ "$new" != "$(cat -- "$conf")" ] || return 0
    info "Ghim Quickshell: IgnorePkg = quickshell (%1)" "$conf"
    printf '%s\n' "$new" | root_write "$conf" || { soft_fail "Không ghi được %1" "$conf"; return 0; }
    dry || { mkdir -p "$(dirname "$QS_PIN_MARK")" && : > "$QS_PIN_MARK"; }
}
# QS_PIN back to "no" (or quickshell-git now): the installer's own pin removed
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

# The shell's clone brought up to date: at $2 (a tag of a release, detached), or ($2 empty) at the
# newest commit of its default branch — also when it was installed from a release (HEAD detached at
# the tag: `git pull` there is an error, the shell stuck at that release — audit 5 R1#1). A pull that
# fails is a soft failure (the module "warn"), never a plain line beside "updated". Tags fetched with
# --force: a release tag moved upstream (re-tagged) replaces the clone's old copy — without it git keeps
# the old one and the shell stays on the old commit.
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

# The shell's installer runs on the TTY with the ticket (packages, its root helpers): never from the
# clone, which is this user's — an AUR build of this run (qs_build, the shell's own AUR packages, an
# earlier module's) could have changed it, or its .git (audit 9 R2-H1). Root fetches the commit the
# clone is at from SELL_REPO itself (by its id, into a root-owned folder: only a commit that is
# SELL_REPO's — never what is in the clone), and the installer runs from there: SELL_SEALED.
SELL_SEALED=""
sell_seal() {
    local c s
    c="$(ugit -C "$1" rev-parse --verify -q HEAD 2>/dev/null)" && [[ "$c" =~ ^[0-9a-f]{40}$ ]] || return 1
    s="$(_seal_dir hoangducdt-sell)" || return 1
    SELL_SEALED="$s"; trap sell_unseal EXIT
    # (root's git: no config but the system's, no hook, no template; the proxy the user's has)
    local -a ge=(env GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0) v
    for v in http_proxy https_proxy HTTP_PROXY HTTPS_PROXY no_proxy NO_PROXY; do [ -n "${!v:-}" ] && ge+=("$v=${!v}"); done
    ge+=(git -c core.hooksPath=/dev/null -c core.fsmonitor=false -c init.templateDir= -C "$s")
    sudo "${ge[@]}" init -q && sudo "${ge[@]}" fetch -q --depth 1 -- "$SELL_REPO" "$c" \
        && sudo "${ge[@]}" checkout -q --detach FETCH_HEAD && [ "$(sudo "${ge[@]}" rev-parse HEAD)" = "$c" ] \
        && sudo rm -rf -- "$s/.git" && _seal_close "$s" || { sell_unseal; return 1; }
}
sell_unseal() {
    case "$SELL_SEALED" in "$DOT_SEAL_BASE"/hoangducdt-sell.??????) sudo rm -rf --one-file-system -- "$SELL_SEALED" ;; esac
    SELL_SEALED=""
}

main() {
    local dir="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}" ref="${SELL_REF:-}"
    # a release of this installer (checked out at a tag) installs the shell's release of the same
    # name — both repos are tagged together (CONTRIBUTING.md → Phát hành) — never the newest commit on its branch
    # while the installer holds a sudo ticket (audit 3 R2#7)
    [ -n "$ref" ] || ref="$(ugit -C "${DOT_REPO:-$DOT}" describe --exact-match --tags HEAD 2>/dev/null || true)"
    # a usable clone: a commit checked out and the installer there (a clone cut off half-way has
    # .git but neither)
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
        # cloned beside, moved in place only once complete
        run rm -rf "$dir.part"          # (left by a clone cut off before)
        run ugit clone -q "$SELL_REPO" "$dir.part" || { run rm -rf "$dir.part"; return 1; }
        if [ -n "$ref" ]; then run ugit -C "$dir.part" checkout -q --detach "$ref" || { warn "Không có phiên bản %1" "$ref"; run rm -rf "$dir.part"; return 1; }; fi
        run mv "$dir.part" "$dir" || return 1
    fi
    # the shell's installer from now on: the root-owned copy of the clone's commit (a dry run: the
    # clone — nothing in it gets the ticket). None (offline, a commit SELL_REPO doesn't have): its
    # packages and root helpers not done this time, only the link (said; the module "warn")
    local src="$dir"
    if ! dry && sell_seal "$dir"; then src="$SELL_SEALED"
    elif ! dry; then
        src=""
        soft_fail "Không lấy được bản shell đang có (%1) từ %2 để chạy bộ cài của nó — chưa cài gói và trợ giúp hệ thống của shell lần này (có mạng thì chạy lại: install.sh --repair sell)" "$(ugit -C "$dir" rev-parse --short HEAD 2>/dev/null)" "$SELL_REPO"
    fi
    # an update (install.sh --update): the required packages, the links, and only the optional groups
    # the shell added since (noted in $known) — the ones known before stay as the user left them
    # (removed ones are not installed again). No note yet (installed before it was kept): the groups
    # whose packages are all there count as known — one missing a package is installed (once).
    # (onedrive, gdrive: 76-onedrive, 78-gdrive, only when picked — every install had it built and turned on before)
    local SELL_GROUPS_OWNED="fingerprint onedrive gdrive"
    # (no group listed — an installer that lists none, or its list failed: none, never "all", which
    # put fprintd on every machine — audit 9 R3-E4)
    local known="${DOT_STATE:-$HOME/.local/state/hoangducdt-dot}/sell-groups" groups="" now="" g base
    [ -n "$src" ] && [ -f "$src/scripts/install.sh" ] && now="$(bash "$src/scripts/install.sh" --list groups 2>/dev/null | awk -F'\t' 'NF >= 3 && $1 ~ /^[a-z0-9-]+$/ { print $1 }')"
    if [ "${DOT_UPDATE:-}" = 1 ]; then
        if [ -f "$known" ]; then base="$(cat "$known")"
        else
            base=""
            for g in $now; do
                # shellcheck disable=SC2046  # (package names: one word each)
                pacman -T $(bash "$src/scripts/install.sh" --list "$g") >/dev/null 2>&1 && base+="$g"$'\n'
            done
        fi
        groups="$(comm -13 <(printf '%s\n' "$base" | sed '/^$/d' | sort -u) <(printf '%s\n' "$now" | sed '/^$/d' | sort -u) | paste -sd, -)"
        [ -n "$groups" ] && info "Nhóm tuỳ chọn mới của shell: %1" "$groups"
    elif [ -n "$now" ]; then groups="$(printf '%s\n' "$now" | paste -sd, -)"
    fi
    # groups a module of this installer decides on (fingerprint: 94-fingerprint, only with a reader;
    # onedrive, gdrive: 76-onedrive, 78-gdrive)
    # never come from here — "all" put fprintd on every machine (audit 8 R3-L3)
    groups="$(printf '%s\n' "${groups//,/$'\n'}" | grep -vxF -f <(printf '%s\n' $SELL_GROUPS_OWNED) | paste -sd, -)"
    qs_build
    # the system files the shell's installer writes (its root helpers), in a dry run's plan (4.26):
    # its own list once cloned, else the same list as of this release (tests/plan.test.js checks it)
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
        # (its AUR packages built this installer's way: never beside the sudo ticket, AUR_REVIEW kept)
        # (its step lines translated for the window: progress_tr)
        SELL_AUR_CMD="bash $DOT/scripts/aur-build.sh" bash "$src/scripts/install.sh" "${args[@]}" | progress_tr
        local rc=${PIPESTATUS[0]}
        # its link points at where it ran: the clone again — its own script, as this user, off the TTY
        # (the clone is theirs)
        if [ "$src" != "$dir" ]; then untrusted bash "$dir/scripts/link.sh" || rc=1; sell_unseal; fi
        [ "$rc" = 0 ] || return 1
        dry || [ -z "$now" ] || { mkdir -p "$(dirname "$known")" && printf '%s\n' "$now" > "$known"; }
    fi
    quickshell_qt_hook
    # (pinning is for the release package: quickshell-git is the AUR's, which pacman -Syu never upgrades)
    if [ "${QS_PIN:-no}" = yes ] && [ "$(qs_build_now)" = release ]; then qs_pin; else qs_unpin; fi
    return 0
}

# After a Qt / quickshell update the machine rebuilds quickshell by itself when it was built on
# another Qt (it would crash) — nobody is asked to build: the pacman hook starts a root service,
# which builds as nobody in a folder of its own (makepkg refuses root; nothing of this account is
# used: audit 4 R2#1), checks the package and installs it. The check and the rebuild are copied
# root-owned (root never runs a file this user can change). The build held back (audit 5 R3#5): CPU
# only when nothing else wants it, memory throttled past 60 % of the RAM, its compile jobs following
# the RAM (scripts/rebuild-quickshell.sh build_jobs). Any Qt version apart (a patch release too) is
# rebuilt: quickshell uses Qt's private API, which promises nothing between releases.
# The unit gives up after 2 h (TimeoutStartSec), the lock wait after 10 min (audit 5 R1#8).
# Rebuilt now (the install) by the same root service as after a Qt update: built as a uid of its own, the
# package checked — never makepkg of a downloaded PKGBUILD next to the install's sudo ticket (audit 4 R2#11)
# (the hook's and the unit's paths and text: lib/qshook.sh — --doctor compares the machine's with it)
# shellcheck source=../lib/qshook.sh
. "$DOT/lib/qshook.sh"
qs_rebuild_now() { run as_root systemctl start hoangducdt-quickshell-rebuild.service; }
quickshell_qt_hook() {
    local chk
    # (names the user's checkout: DOT is the installer's root copy, gone once it ends — audit 10 R1#2)
    chk="$(qsh_check_text "${DOT_REPO:-$DOT}" "$DOT/scripts/quickshell-qt-check.sh")" || { soft_fail "Đường dẫn bộ cài (%1) có ký tự không dùng được trong script của root — chưa cài hook Qt; chuyển bộ cài sang thư mục khác rồi chạy lại: install.sh --repair sell" "${DOT_REPO:-$DOT}"; return 0; }
    printf '%s\n' "$chk" | root_write "$QSH_CHK" || { soft_fail "Không ghi được %1" "$QSH_CHK"; return 0; }
    root_write "$QSH_RB" < "$DOT/scripts/rebuild-quickshell.sh" || { soft_fail "Không ghi được %1" "$QSH_RB"; return 0; }
    qsh_unit_text | root_write "$QSH_UNIT" || { soft_fail "Không ghi được %1" "$QSH_UNIT"; return 0; }
    as_root systemctl daemon-reload || true
    qsh_hook_text | root_write "$QSH_HOOK" || soft_fail "Không ghi được %1" "$QSH_HOOK"
    # the hook only runs at the next Qt / quickshell update: a mismatch already there (the repo's
    # quickshell built on an older Qt, as on a fresh CachyOS) is rebuilt now, while the install holds
    # sudo — a clean install leaves nothing to fix. Only when that fails: said in the summary and
    # as a step the shell shows (Settings → About) until they match (R3#7)
    local msg; msg="$(sh "$DOT/scripts/quickshell-qt-check.sh" "${SELL_QS_BIN:-}" 2>/dev/null)"; msg="${msg//@DOT@/"${DOT_REPO:-$DOT}"}"
    [ -n "$msg" ] || return 0
    # the background rebuild already at it (a Qt update in this run's pacman -Syu): not a second one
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
