# shellcheck shell=bash
# What this user's code may change, and what the TTY holding the sudo ticket runs (audit 9 R2-H1).
# Code fetched from the Internet (an AUR build, the Claude installer, fisher, rustup…) runs as this
# same user: `untrusted` keeps it off the TTY (sudo keeps its ticket per terminal) — but as this user
# it can still change every file of theirs: this repo, the shell's clone, ~/.gitconfig… So the TTY
# never runs, sources or copies as root a file this user can write once such code may have run:
#   dot_seal       the installer itself (install.sh, engine, lib, modules, scripts, config.env) is run
#                  from a root-owned copy made right after `sudo -v`, before any module
#                  (install.sh re-runs itself from it; install.sh --update after its pull);
#                  DOT_REPO stays the user's checkout — only for what is theirs: home/ links, the
#                  dot-dir record, paths in messages, git
#   ugit           git off the TTY, without the user's git config (hooks, fsmonitor, templates)
#   untrusted      leaves nothing running once it returns (its session, and its systemd scope)
# A process that got away all the same (a unit started through `systemctl --user`…) can still
# change the user's own files, never the copies the TTY runs. SECURITY.md.

# where the copies go: /run (root's, 755) — another folder only under the test runner (a folder of
# the tests', with a fake sudo; lib/paths.sh test_bin)
if [ -n "${NODE_TEST_CONTEXT:-}" ]; then DOT_SEAL_BASE="${DOT_SEAL_BASE:-/run}"; else DOT_SEAL_BASE=/run; fi

# its own systemd scope when the user's systemd answers (stopped whole, daemons that left the
# session too — gpg-agent from makepkg…); checked once per shell
_ut_scope=""
_ut_scope_ok() {
    if [ -z "$_ut_scope" ]; then
        _ut_scope=0
        if [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -S "$XDG_RUNTIME_DIR/systemd/private" ] && command -v systemd-run >/dev/null \
            && systemd-run --user --scope -q --collect --expand-environment=no -- true </dev/null >/dev/null 2>&1; then _ut_scope=1; fi
    fi
    [ "$_ut_scope" = 1 ]
}
# every process of session $1 killed (read from /proc: state ppid pgrp session …), a few rounds for
# one forked in between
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
# Run code fetched from the Internet detached from the TTY: sudo keeps its ticket per terminal, so
# what runs here can't reuse the password given at the start (it gets no sudo at all). Its own
# session (setsid: not a group leader here — no job control — so its pid is the session's id); the
# installer's variables (DOT, DOT_*: where the installer and its logs are) not handed on; whatever it
# left running is killed when it returns (a daemon it started would go on changing files meanwhile).
untrusted() {
    local v pid rc unit=""
    local -a cmd=(env)
    for v in $(compgen -e); do case "$v" in DOT|DOT_*) cmd+=(-u "$v") ;; esac; done
    if _ut_scope_ok; then
        unit="hoangducdt-untrusted-$BASHPID-$RANDOM"
        # --expand-environment=no: systemd 262 expands ${…} in a scope's command line too — a module's
        # `bash -c '…$HOME…'` ran with the text changed (and ${DOT-unset} read as an empty name). A systemd
        # without the option fails the probe above: no scope, as before.
        cmd+=(systemd-run --user --scope -q --collect --expand-environment=no --unit="$unit" --)
    fi
    # the caller stopped meanwhile (Ctrl-C, Huỷ: TERM to the module's shell, a closed TTY): what it
    # started is stopped first, then the caller's own trap (or the signal's default) as before — its
    # own session never gets the TTY's signals (audit 10 R1#4)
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
# what `untrusted` started stopped (its scope, its session)
_ut_reap() {
    [ -z "$2" ] || systemctl --user kill -s KILL "$2.scope" >/dev/null 2>&1
    [ -z "$1" ] || _ut_kill_session "$1"
}
# a signal while `untrusted` waited: its processes stopped, the caller's traps back, the signal again
_ut_stopped() {
    trap - INT TERM HUP; eval "$_ut_old"
    _ut_reap "$_ut_pid" "$_ut_unit"
    kill -s "$1" "$BASHPID"
}
# git for the installer's TTY: off it (untrusted — a hook or a filter of the repo, which the user can
# change, gets no ticket) and without the user's git config (~/.gitconfig: core.hooksPath,
# core.fsmonitor, init.templateDir… — never a hook of theirs run by the installer). The system's
# config (/etc/gitconfig, root's) is kept. (GIT_CONFIG_COUNT/KEY/VALUE: as `git -c`, over every file)
ugit() {
    untrusted env GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0 GIT_CONFIG_COUNT=2 \
        GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null GIT_CONFIG_KEY_1=core.fsmonitor GIT_CONFIG_VALUE_1=false git "$@"
}

# a root-owned folder for a copy (its path on stdout): 755, under DOT_SEAL_BASE
_seal_dir() {
    local s
    s="$(sudo mktemp -d -p "$DOT_SEAL_BASE" "$1.XXXXXX")" && [ -n "$s" ] && [ -d "$s" ] || return 1
    sudo chmod 755 -- "$s" || { sudo rm -rf -- "$s"; return 1; }
    printf '%s\n' "$s"
}
# a copy made writable by root only: no setuid/setgid, no group/other write, nothing but files and
# folders (a link would lead out of it, to a file of the user's; a FIFO, a device… — audit 10 R2#12)
_seal_close() { sudo chmod -R u-s,g-s,o-t,go-w -- "$1" && [ -z "$(find "$1" ! -type f ! -type d -print -quit 2>/dev/null)" ]; }

# dot_seal <checkout>: the installer copied to a root-owned folder — DOT_SEALED (exported); a
# DOT_MODULES folder (tests) copied into it too. This user only reads the checkout (tar); root
# writes the copy — root never follows a path of the user's — without the archive's s bits (root's
# tar keeps them by default: one there until _seal_close otherwise).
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
# the copy removed (only one of ours: hoangducdt-dot.XXXXXX under DOT_SEAL_BASE)
dot_unseal() {
    local s="${DOT_SEALED:-}"
    case "$s" in "$DOT_SEAL_BASE"/hoangducdt-dot.??????) sudo rm -rf --one-file-system -- "$s" ;; esac
    unset DOT_SEALED
    return 0
}
