# shellcheck shell=bash
DOT="${DOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

dot_lang() {
    case "${DOT_LANG:-${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}}" in
        vi*) echo vi ;; en*) echo en ;; zh*) echo zh ;; *) echo vi ;;
    esac
}

i18n_load() {
    DOT_TLANG=$(dot_lang)
    [ "$DOT_TLANG" = zh ] && [ "${TERM:-}" = linux ] && DOT_TLANG=en
    declare -gA __T=()
    [ "$DOT_TLANG" = vi ] || [ ! -f "$DOT/lib/i18n.tsv" ] && return 0
    local vi en zh
    while IFS=$'\t' read -r vi en zh; do
        case "$vi" in ''|'#'*) continue ;; esac
        if [ "$DOT_TLANG" = en ]; then __T["$vi"]="$en"; else __T["$vi"]="$zh"; fi
    done < "$DOT/lib/i18n.tsv"
}

t() {
    [ -n "${1-}" ] || return 0
    local s="${__T[$1]:-$1}" out="" n
    shift
    while [[ $s =~ ^(([^%]|%[^1-9])*)%([1-9])(.*)$ ]]; do
        n=${BASH_REMATCH[3]}; out+="${BASH_REMATCH[1]}"
        if [ "$n" -le $# ]; then out+="${!n}"; else out+="%$n"; fi
        s="${BASH_REMATCH[4]}"
    done
    printf '%s' "$out$s"
}

i18n_load
