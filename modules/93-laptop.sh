# shellcheck shell=bash
# title: Laptop: nắp máy
# desc: Gập nắp thì ngủ (hoặc ngủ đông, khoá, không làm gì); cắm dock thì bỏ qua.
# desc[en]: Closing the lid suspends (or hibernates, locks, does nothing); docked: ignored.
# desc[zh]: 合上盖子时挂起（或休眠、锁定、不操作）；连接扩展坞时忽略。
# detail: /etc/systemd/logind.conf.d/zz-hoangducdt-lid.conf; ngủ đông chỉ khi máy hibernate được (swap đủ lớn + resume), không thì ngủ
# title[en]: Laptop: lid
# detail[en]: /etc/systemd/logind.conf.d/zz-hoangducdt-lid.conf; hibernate only when the machine can (swap large enough + resume), else suspend
# title[zh]: 笔记本：盖子
# detail[zh]: /etc/systemd/logind.conf.d/zz-hoangducdt-lid.conf；仅当本机可以休眠（交换空间足够 + resume）时休眠，否则挂起
# option: LID_ACTION | choice:suspend,hibernate,lock,ignore | suspend | Khi gập nắp (chạy pin)
# label[en]: LID_ACTION | When the lid closes (on battery)
# label[zh]: LID_ACTION | 合上盖子时（使用电池）
# option: LID_ACTION_AC | choice:suspend,hibernate,lock,ignore | suspend | Khi gập nắp (đang cắm sạc)
# label[en]: LID_ACTION_AC | When the lid closes (plugged in)
# label[zh]: LID_ACTION_AC | 合上盖子时（接通电源）
# hint: LID_ACTION | Ngủ đông lưu RAM vào ổ rồi tắt hẳn: cần swap ≥ RAM và resume — máy chưa có thì dùng ngủ.
# hint[en]: LID_ACTION | Hibernate saves memory to disk and powers off: it needs swap ≥ RAM and resume — without them, suspend.
# hint[zh]: LID_ACTION | 休眠会把内存写入磁盘后关机：需要交换空间 ≥ 内存并配置 resume——否则使用挂起。
# hint: LID_ACTION_AC | Màn hình ngoài đang cắm (dock) thì gập nắp không làm gì.
# hint[en]: LID_ACTION_AC | With an external screen (docked), closing the lid does nothing.
# hint[zh]: LID_ACTION_AC | 连接外接显示器（扩展坞）时，合上盖子不执行任何操作。
# default: auto
# group: Hệ thống

detect() { compgen -G "${DOT_SYS:-/sys}/class/power_supply/BAT*" >/dev/null; }

main() {
    local a b can docked f="${DOT_ETC:-/etc}/systemd/logind.conf.d/zz-hoangducdt-lid.conf"
    can="$(busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanHibernate 2>/dev/null | awk '{ gsub(/"/, "", $2); print $2 }')"
    lid() {
        case "$1" in
            hibernate) if [ "$can" = yes ]; then echo hibernate; else echo suspend; fi ;;
            suspend|lock|ignore) echo "$1" ;;
            *) echo suspend ;;
        esac
    }
    a="$(lid "${LID_ACTION:-suspend}")"; b="$(lid "${LID_ACTION_AC:-suspend}")"
    { [ "${LID_ACTION:-}" = hibernate ] || [ "${LID_ACTION_AC:-}" = hibernate ]; } && [ "$can" != yes ] \
        && soft_fail "Máy chưa ngủ đông được (logind: %1 — cần swap ≥ RAM và resume): gập nắp sẽ ngủ" "${can:-?}"
    docked="$(sed -n 's/^HandleLidSwitchDocked=\(ignore\|suspend\)$/\1/p' "$f" 2>/dev/null | tail -n 1)"
    printf '[Login]\nHandleLidSwitch=%s\nHandleLidSwitchExternalPower=%s\nHandleLidSwitchDocked=%s\n' "$a" "$b" "${docked:-ignore}" \
        | root_write /etc/systemd/logind.conf.d/zz-hoangducdt-lid.conf || { warn "Không ghi được cấu hình logind"; return 1; }
    if [ "${docked:-ignore}" = suspend ]; then info "Gập nắp: %1 (pin), %2 (cắm sạc); dock: ngủ — áp dụng từ lần khởi động sau" "$a" "$b"
    else info "Gập nắp: %1 (pin), %2 (cắm sạc); dock: không làm gì — áp dụng từ lần khởi động sau" "$a" "$b"; fi
    return 0
}
