# shellcheck shell=bash
# shellcheck disable=SC2034
QSH_LIB=/usr/local/lib/hoangducdt-dot
QSH_CHK=$QSH_LIB/quickshell-qt-check.sh
QSH_RB=$QSH_LIB/rebuild-quickshell.sh
# shellcheck disable=SC2034
QSH_HOOK=/etc/pacman.d/hooks/hoangducdt-quickshell-qt.hook
# shellcheck disable=SC2034
QSH_UNIT=/etc/systemd/system/hoangducdt-quickshell-rebuild.service

qsh_unit_text() {
    printf '%s\n' '[Unit]' 'Description=Build quickshell again on the Qt installed (hoangducdt-dot)' \
        'Wants=network-online.target' 'After=network-online.target' '' \
        '[Service]' 'Type=oneshot' "ExecStart=/bin/bash $QSH_RB --auto" 'Nice=10' 'IOSchedulingClass=idle' \
        'CPUWeight=idle' 'MemoryHigh=60%' 'TimeoutStartSec=2h' \
        'PrivateTmp=yes' 'ProtectHome=yes' 'NoNewPrivileges=yes'
}

qsh_check_text() {
    local dot="$1" s
    if [[ "$dot" != /* || "$dot" == *[\"\$\`\\\|\&]* || "$dot" == *$'\n'* ]]; then
        echo "unsafe checkout path for root's script: $dot" >&2; return 1
    fi
    s="$(cat -- "$2")" || return 1
    printf '%s\n' "${s//@DOT@/"$dot"}"
}

qsh_hook_text() {
    printf '%s\n' '[Trigger]' 'Operation = Install' 'Operation = Upgrade' 'Type = Package' 'Target = qt6-base' 'Target = quickshell' 'Target = quickshell-git' '' \
        '[Action]' 'Description = quickshell: same Qt as the system?' 'When = PostTransaction' "Exec = /bin/sh $QSH_CHK --hook"
}

qsh_rebuilding() {
    case "$(systemctl show -p ActiveState --value hoangducdt-quickshell-rebuild.service 2>/dev/null)" in
        active | activating | reloading) return 0 ;;
    esac
    return 1
}
