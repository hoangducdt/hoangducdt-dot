# shellcheck shell=bash
__keep=()
while IFS= read -r __k; do
    [ -n "${!__k+x}" ] && __keep+=("$__k=${!__k}")
done < <(grep -oE '^[A-Z_][A-Z0-9_]*=' "$DOT/config.env" 2>/dev/null | tr -d '=')
# shellcheck source=../config.env
[ -f "$DOT/config.env" ] && . "$DOT/config.env"
__picks="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/options.env"
# shellcheck source=picks.sh
. "$DOT/lib/picks.sh"
if [ -f "$__picks" ]; then
    while IFS= read -r __kv; do
        [[ "$__kv" =~ ^([A-Z][A-Z0-9_]*)=(.*)$ ]] || continue
        __k="${BASH_REMATCH[1]}"; __v="${BASH_REMATCH[2]}"
        case "$__k" in PATH|HOME|IFS|USER|SHELL|PWD|ENV|BASH_ENV|BASH_*|LD_*|PS[0-9]|PROMPT_COMMAND|DOT|DOT_*|SUDO_*) continue ;; esac
        printf -v "$__k" '%s' "$(picks_unq "$__v")"
    done < "$__picks"
fi
for __kv in "${__keep[@]}"; do printf -v "${__kv%%=*}" '%s' "${__kv#*=}"; export "${__kv%%=*}"; done
unset __keep __k __v __kv __picks
