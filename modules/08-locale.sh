# shellcheck shell=bash
# title: Ngôn ngữ, giờ & bàn phím
# desc: Ngôn ngữ hệ thống, múi giờ và kiểu bàn phím (cho niri, màn đăng nhập, console).
# desc[en]: The system language, time zone and keyboard layout (for niri, the login screen, the console).
# desc[zh]: 系统语言、时区和键盘布局（用于 niri、登录界面、控制台）。
# detail: locale.gen + localectl, timedatectl (giờ qua mạng), localectl set-x11-keymap — niri đọc bố cục từ đó; trống = giữ như đang có
# title[en]: Language, time & keyboard
# detail[en]: locale.gen + localectl, timedatectl (network time), localectl set-x11-keymap — niri reads the layout from it; empty = keep as is
# title[zh]: 语言、时间和键盘
# detail[zh]: locale.gen + localectl、timedatectl（网络时间）、localectl set-x11-keymap——niri 从中读取布局；留空 = 保持现状
# option: SYS_LOCALE | choice:keep,en_US.UTF-8,vi_VN.UTF-8,zh_CN.UTF-8 | keep | Ngôn ngữ hệ thống
# label[en]: SYS_LOCALE | System language
# label[zh]: SYS_LOCALE | 系统语言
# option: TIMEZONE | text | | Múi giờ, vd Asia/Ho_Chi_Minh (trống = giữ)
# label[en]: TIMEZONE | Time zone, e.g. Asia/Ho_Chi_Minh (empty = keep)
# label[zh]: TIMEZONE | 时区，例如 Asia/Shanghai（留空 = 保持）
# option: KB_LAYOUT | text | | Bàn phím, vd us hoặc us,de (trống = giữ)
# label[en]: KB_LAYOUT | Keyboard, e.g. us or us,de (empty = keep)
# label[zh]: KB_LAYOUT | 键盘，例如 us 或 us,de（留空 = 保持）
# hint: SYS_LOCALE | Ngôn ngữ của ứng dụng và thông báo hệ thống. "keep" = giữ như lúc cài CachyOS.
# hint[en]: SYS_LOCALE | The language of the apps and the system's messages. "keep" = as CachyOS was installed.
# hint[zh]: SYS_LOCALE | 应用程序和系统消息的语言。"keep" = 保持安装 CachyOS 时的设置。
# hint: TIMEZONE | Tên trong /usr/share/zoneinfo; giờ tự lấy qua mạng.
# hint[en]: TIMEZONE | A name under /usr/share/zoneinfo; the clock is set from the network.
# hint[zh]: TIMEZONE | /usr/share/zoneinfo 下的名称；时间通过网络同步。
# hint: KB_LAYOUT | Bố cục xkb, nhiều bố cục cách nhau bằng dấu phẩy. Gõ tiếng Việt dùng bộ gõ Lotus, không cần đổi ở đây.
# hint[en]: KB_LAYOUT | xkb layouts, several separated by commas. Vietnamese typing uses the Lotus input method, nothing to change here.
# hint[zh]: KB_LAYOUT | xkb 布局，多个用逗号分隔。越南语输入使用 Lotus 输入法，无需在此更改。
# default: off
# group: Hệ thống
main() {
    local loc="${SYS_LOCALE:-keep}" tz="${TIMEZONE:-}" kb="${KB_LAYOUT:-}" lg="${DOT_LOCALE_GEN:-/etc/locale.gen}"
    if [ "$loc" != keep ]; then
        [[ "$loc" =~ ^[a-z]{2}_[A-Z]{2}\.UTF-8$ ]] || { warn "Ngôn ngữ không hợp lệ: %1" "$loc"; return 1; }
        if ! grep -q "^$loc UTF-8" "$lg" 2>/dev/null; then
            info "Bật %1 trong %2" "$loc" "$lg"
            sed "s/^#[[:space:]]*\\($loc UTF-8\\)/\\1/" "$lg" | root_write "$lg" || { warn "Không ghi được %1" "$lg"; return 1; }
            grep -q "^$loc UTF-8" "$lg" 2>/dev/null || dry || root_append "$lg" "$loc UTF-8"
            as_root locale-gen || { warn "locale-gen lỗi"; return 1; }
        fi
        backup_root /etc/locale.conf || { cant_backup /etc/locale.conf; return 1; }
        as_root localectl set-locale "LANG=$loc" || soft_fail "Không đặt được ngôn ngữ %1" "$loc"
    fi
    if [ -n "$tz" ]; then
        [[ "$tz" =~ ^[A-Za-z_]+(/[A-Za-z0-9_+-]+)*$ ]] && [ -e "/usr/share/zoneinfo/$tz" ] || { warn "Múi giờ không có: %1" "$tz"; return 1; }
        backup_root_link /etc/localtime || { cant_backup /etc/localtime; return 1; }
        as_root timedatectl set-timezone "$tz" || soft_fail "Không đặt được múi giờ %1" "$tz"
        as_root timedatectl set-ntp true || soft_fail "Không bật được giờ qua mạng"
    fi
    if [ -n "$kb" ]; then
        [[ "$kb" =~ ^[a-z]{2,3}(,[a-z]{2,3})*$ ]] || { warn "Kiểu bàn phím không hợp lệ: %1" "$kb"; return 1; }
        local kf
        for kf in /etc/X11/xorg.conf.d/00-keyboard.conf /etc/vconsole.conf; do backup_root "$kf" || { cant_backup "$kf"; return 1; }; done
        as_root localectl set-x11-keymap "$kb" || soft_fail "Không đặt được bàn phím %1" "$kb"
        info "Bàn phím: %1 (niri dùng khi cfg/input.kdl không đặt layout riêng)" "$kb"
    fi
    return 0
}
