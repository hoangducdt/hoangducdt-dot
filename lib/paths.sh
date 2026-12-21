#!/usr/bin/env bash
DOT_LOGS="${DOT_LOGS:-${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/logs}"; export DOT_LOGS
trusted_path() {
    local out="" d p r ok
    local -a dirs keep
    IFS=: read -ra dirs <<< "$1"
    IFS=: read -ra keep <<< "${2:-}"
    for d in "${dirs[@]}"; do
        [[ "$d" == /* && -d "$d" ]] || continue
        ok=1
        if [[ " ${keep[*]} " != *" $d "* ]]; then
            r="$(realpath -e -- "$d" 2>/dev/null)" || ok=0
            for p in "$d" "$r"; do
                [ $ok = 1 ] || break
                while :; do
                    if [ -O "$p" ] || [ -w "$p" ]; then ok=0; break; fi
                    [ "$p" = / ] && break
                    p="$(dirname -- "$p")"
                done
            done
        fi
        [ $ok = 1 ] && [[ ":$out:" != *":$d:"* ]] && out+="${out:+:}$d"
    done
    printf '%s' "${out:-/usr/bin}"
}
test_bin() { [ -n "${NODE_TEST_CONTEXT:-}" ] && printf '%s' "${DOT_TEST_BIN:-}"; return 0; }
