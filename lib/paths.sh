#!/usr/bin/env bash
# Where the installer keeps its own files (sourced by install.sh and engine/run.sh).
# logs hold the machine's addresses, drives, card names: outside the repo, readable by the user only
DOT_LOGS="${DOT_LOGS:-${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/logs}"; export DOT_LOGS
# The PATH of a real run: only folders the user can't change (audit 8 R2#H2). The installer's TTY holds
# the sudo ticket; an AUR build (run as the user) could put a "sudo", "pacman"… in ~/.local/bin,
# ~/.dotnet/tools or any folder of the user's that the inherited PATH names, and the next as_root ran
# it. A folder is dropped when it, or a folder above it, is the user's or writable by them; relative
# entries too. Nothing left: the system's. $2: folders kept all the same — the tests' fake system
# commands (a later run can't be guarded from the user anyway: this repo is theirs to change).
trusted_path() {
    local out="" d p ok
    local -a dirs keep
    IFS=: read -ra dirs <<< "$1"
    IFS=: read -ra keep <<< "${2:-}"
    for d in "${dirs[@]}"; do
        [[ "$d" == /* && -d "$d" ]] || continue
        ok=1; p="$d"
        [[ " ${keep[*]} " == *" $d "* ]] || while :; do
            if [ -O "$p" ] || [ -w "$p" ]; then ok=0; break; fi
            [ "$p" = / ] && break
            p="$(dirname -- "$p")"
        done
        [ $ok = 1 ] && [[ ":$out:" != *":$d:"* ]] && out+="${out:+:}$d"
    done
    printf '%s' "${out:-/usr/bin}"
}
