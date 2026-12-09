# shellcheck shell=bash
# The Qt hook and its rebuild service (modules/20-sell.sh writes them, root-owned): their paths and
# their text in one place — the module writes this text, --doctor (lib/doctor.sh qs_hook_stale)
# compares the files on the machine with it, so a hook or unit from an older install is found
# (audit 5 R3#13).
# shellcheck disable=SC2034 # (read by the files that source this one: modules/20-sell.sh, lib/doctor.sh)
QSH_LIB=/usr/local/lib/hoangducdt-dot
QSH_CHK=$QSH_LIB/quickshell-qt-check.sh
QSH_RB=$QSH_LIB/rebuild-quickshell.sh
# shellcheck disable=SC2034
QSH_HOOK=/etc/pacman.d/hooks/hoangducdt-quickshell-qt.hook
# shellcheck disable=SC2034
QSH_UNIT=/etc/systemd/system/hoangducdt-quickshell-rebuild.service

# The service: built as nobody by the root-owned rebuild; the build held back (audit 5 R3#5): CPU
# only when nothing else wants it, memory throttled past 60 % of the RAM; given up after 2 h (R1#8)
qsh_unit_text() {
    printf '%s\n' '[Unit]' 'Description=Build quickshell again on the Qt installed (hoangducdt-dot)' \
        'Wants=network-online.target' 'After=network-online.target' '' \
        '[Service]' 'Type=oneshot' "ExecStart=/bin/bash $QSH_RB --auto" 'Nice=10' 'IOSchedulingClass=idle' \
        'CPUWeight=idle' 'MemoryHigh=60%' 'TimeoutStartSec=2h'
}

# The pacman hook: after Qt or quickshell changes, the check (which starts the service when they differ)
qsh_hook_text() {
    printf '%s\n' '[Trigger]' 'Operation = Install' 'Operation = Upgrade' 'Type = Package' 'Target = qt6-base' 'Target = quickshell' 'Target = quickshell-git' '' \
        '[Action]' 'Description = quickshell: same Qt as the system?' 'When = PostTransaction' "Exec = /bin/sh $QSH_CHK --hook"
}

# The background rebuild running now: a oneshot service is "activating" while it runs, never
# "active" — `systemctl is-active` says no right then (audit 5 R3#12)
qsh_rebuilding() {
    case "$(systemctl show -p ActiveState --value hoangducdt-quickshell-rebuild.service 2>/dev/null)" in
        active | activating | reloading) return 0 ;;
    esac
    return 1
}
