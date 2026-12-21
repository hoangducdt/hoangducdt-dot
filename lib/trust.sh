# shellcheck shell=bash

if [ -n "${NODE_TEST_CONTEXT:-}" ]; then DOT_SEAL_BASE="${DOT_SEAL_BASE:-/run}"; else DOT_SEAL_BASE=/run; fi

_ut_scope=""
_ut_scope_ok() {
    if [ -z "$_ut_scope" ]; then
        _ut_scope=0
        if [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -S "$XDG_RUNTIME_DIR/systemd/private" ] && command -v systemd-run >/dev/null \
            && systemd-run --user --scope -q --collect --expand-environment=no -- true </dev/null >/dev/null 2>&1; then _ut_scope=1; fi
    fi
    [ "$_ut_scope" = 1 ]
}
_ut_kill_session() {
    local sid="$1" f s p hit
    local -a a
    for _ in 1 2 3 4 5 6 7 8; do
        hit=0
        for f in /proc/[0-9]*/stat; do
            { read -r s < "$f"; } 2>/dev/null || continue
            read -ra a <<< "${s##*) }"
            [ "${a[3]:-}" = "$sid" ] || continue
            p="${f#/proc/}"; p="${p%/stat}"
            kill -KILL "$p" 2>/dev/null && hit=1
        done
        [ $hit = 0 ] && return 0
        sleep 0.05
    done
    return 0
}
untrusted() {
    local v pid rc unit=""
    local -a cmd=(env)
    for v in $(compgen -e); do case "$v" in DOT|DOT_*) cmd+=(-u "$v") ;; esac; done
    if _ut_scope_ok; then
        unit="hoangducdt-untrusted-$BASHPID-$RANDOM"
        cmd+=(systemd-run --user --scope -q --collect --expand-environment=no --unit="$unit" --)
    fi
    local old; old="$(trap -p INT TERM HUP)"
    _ut_pid="" _ut_unit="$unit" _ut_old="$old"
    trap '_ut_stopped INT' INT; trap '_ut_stopped TERM' TERM; trap '_ut_stopped HUP' HUP
    "${cmd[@]}" setsid -w "$@" </dev/null &
    pid=$!; _ut_pid=$pid
    wait "$pid"; rc=$?
    trap - INT TERM HUP; eval "$old"
    _ut_reap "$pid" "$unit"
    return $rc
}
_ut_reap() {
    [ -z "$2" ] || systemctl --user kill -s KILL "$2.scope" >/dev/null 2>&1
    [ -z "$1" ] || _ut_kill_session "$1"
}
_ut_stopped() {
    trap - INT TERM HUP; eval "$_ut_old"
    _ut_reap "$_ut_pid" "$_ut_unit"
    kill -s "$1" "$BASHPID"
}
ugit() {
    untrusted env GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0 GIT_CONFIG_COUNT=2 \
        GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null GIT_CONFIG_KEY_1=core.fsmonitor GIT_CONFIG_VALUE_1=false git "$@"
}

_seal_dir() {
    local s
    s="$(sudo mktemp -d -p "$DOT_SEAL_BASE" "$1.XXXXXX")" && [ -n "$s" ] && [ -d "$s" ] || return 1
    sudo chmod 755 -- "$s" || { sudo rm -rf -- "$s"; return 1; }
    printf '%s\n' "$s"
}
_seal_close() { sudo chmod -R u-s,g-s,o-t,go-w -- "$1" && [ -z "$(find "$1" ! -type f ! -type d -print -quit 2>/dev/null)" ]; }

dot_seal() {
    local src="$1" s
    s="$(_seal_dir hoangducdt-dot)" || return 1
    DOT_SEALED="$s"; export DOT_SEALED
    if ! { tar -C "$src" --exclude=./.git --exclude=./node_modules -cf - . | sudo tar -C "$s" -xf - --no-same-owner --no-same-permissions; }; then dot_unseal; return 1; fi
    if [ -n "${DOT_MODULES:-}" ]; then
        { sudo mkdir -- "$s/.modules" && tar -C "$DOT_MODULES" -cf - . | sudo tar -C "$s/.modules" -xf - --no-same-owner --no-same-permissions; } || { dot_unseal; return 1; }
        DOT_MODULES="$s/.modules"; export DOT_MODULES
    fi
    _seal_close "$s" || { dot_unseal; return 1; }
}
dot_unseal() {
    local s="${DOT_SEALED:-}"
    case "$s" in "$DOT_SEAL_BASE"/hoangducdt-dot.??????) sudo rm -rf --one-file-system -- "$s" ;; esac
    unset DOT_SEALED
    return 0
}
