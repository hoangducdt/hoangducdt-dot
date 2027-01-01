# shellcheck shell=bash
# title: Màn hình đăng nhập
# desc: Màn hình đăng nhập cùng kiểu với màn khoá (nền video, đồng hồ, widget).
# desc[en]: A login screen that matches the lock screen (video background, clock, widgets).
# desc[zh]: 与锁屏一致的登录界面（视频背景、时钟、小组件）。
# detail: Màn đăng nhập của shell Hoàng Đức Sell, biên dịch trên máy (nền video, bố cục widget dùng chung với màn khoá; chỉnh ở Settings → Đăng nhập); có màn cứu hộ khi nó hỏng
# title[en]: Login screen
# detail[en]: The Hoàng Đức Sell shell's own login screen, built on this computer (video background, widget layout shared with the lock screen; edit it in Settings → Login); a rescue screen takes over if it fails
# title[zh]: 登录界面
# detail[zh]: Hoàng Đức Sell 外壳自己的登录界面，在本机编译（视频背景，与锁屏共用小组件布局；在 设置 → 登录 中修改）；出现故障时由救援界面接替
# warn: Thay màn hình đăng nhập hiện tại (SDDM, GDM, LightDM…) từ lần khởi động sau. Đăng nhập được bằng màn mới rồi thì gói SDDM được gỡ; GDM, LightDM giữ gói.
# warn[en]: Replaces the current login screen (SDDM, GDM, LightDM…) from the next start. Once a sign-in through the new screen works, the SDDM package is removed; GDM and LightDM keep theirs.
# warn[zh]: 从下次启动起替换当前的登录界面（SDDM、GDM、LightDM 等）。通过新界面成功登录后会移除 SDDM 软件包；GDM、LightDM 的软件包保留。
# default: on
# group: Hệ thống
# shellcheck source=../lib/loginscreen.sh
. "$DOT/lib/loginscreen.sh"
main() {
    local sell="${SELL_DIR:-$HOME/.local/share/hoangducdt-sell}" rc=0
    if dry; then
        echo "[dry-run] $(t "biên dịch, cài và bật màn hình đăng nhập của shell (%1)" "$sell/scripts/login-setup.sh")"
        plan svc sell-login.service enable
        return 0
    fi
    [ -d "$sell/.git" ] || { soft_fail "Màn hình đăng nhập là của shell Hoàng Đức Sell — chưa cài shell (%1), bỏ qua" "$sell"; return 0; }
    sell_seal "$sell" || { warn "Không lấy được bản shell đang có (%1) từ %2 — chưa đổi màn hình đăng nhập (có mạng thì chạy lại: install.sh --repair login)" "$(ugit -C "$sell" rev-parse --short HEAD 2>/dev/null)" "$SELL_REPO"; return 1; }
    if [ -f "$SELL_SEALED/scripts/login-setup.sh" ]; then
        info "Màn hình đăng nhập: biên dịch và cài"
        login_screen "$SELL_SEALED" || rc=1
    else soft_fail "Bản shell đang có chưa kèm màn hình đăng nhập riêng — cập nhật shell rồi chạy lại: install.sh --repair login"; fi
    sell_unseal
    return $rc
}
