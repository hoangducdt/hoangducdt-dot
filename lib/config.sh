# shellcheck shell=bash
# config.env, under the last install's picks, under what is already set: a value the installer picked (exported by engine/run.sh,
# or given by the user on the command line) wins over config.env's default.
#   . "$DOT/lib/config.sh"
__keep=()
while IFS= read -r __k; do
    [ -n "${!__k+x}" ] && __keep+=("$__k=${!__k}")
done < <(grep -oE '^[A-Z_][A-Z0-9_]*=' "$DOT/config.env" 2>/dev/null | tr -d '=')
# shellcheck source=../config.env
[ -f "$DOT/config.env" ] && . "$DOT/config.env"
# what the last install picked (engine/run.sh savepicks) over config.env's defaults
__picks="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/options.env"
# (only NAME=… lines with an option's name: a line written by hand or by an older version that
# would run something or set PATH is skipped — audit 3 R2#11)
__bad='(^|[^\\])(\$\(|\$\{|`)'
if [ -f "$__picks" ]; then
    while IFS= read -r __kv; do
        [[ "$__kv" =~ ^([A-Z][A-Z0-9_]*)=(.*)$ ]] || continue
        __k="${BASH_REMATCH[1]}"; __v="${BASH_REMATCH[2]}"
        case "$__k" in PATH|HOME|IFS|USER|SHELL|PWD|ENV|BASH_ENV|BASH_*|LD_*|PS[0-9]|PROMPT_COMMAND|DOT|DOT_*|SUDO_*) continue ;; esac
        # (the value as savepicks wrote it, printf %q: never an unescaped $( ${ or ` — eval only
        # unquotes it)
        [[ "$__v" =~ $__bad ]] && continue
        eval "$__k=$__v"
    done < "$__picks"
fi
for __kv in "${__keep[@]}"; do printf -v "${__kv%%=*}" '%s' "${__kv#*=}"; export "${__kv%%=*}"; done
unset __keep __k __v __kv __picks __bad

# ONEDRIVE_SYNC_FOLDERS ("a; \"b c\"; …") → one folder a line, as the OneDrive client's sync_list
# wants them: trimmed, quotes taken off, empty ones dropped — typed with quotes and spaces they reached
# sync_list as is and matched no folder (audit 4 R4#F8)
sync_list_lines() {
    local IFS=';' x
    local -a parts
    read -r -a parts <<< "${1:-}"
    for x in "${parts[@]}"; do
        x="${x#"${x%%[![:space:]]*}"}"; x="${x%"${x##*[![:space:]]}"}"
        case "$x" in \"*\") x="${x:1:${#x}-2}" ;; \'*\') x="${x:1:${#x}-2}" ;; esac
        [ -n "$x" ] && printf '%s\n' "$x"
    done
    return 0
}
