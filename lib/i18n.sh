# shellcheck shell=bash
# The installer's language (vi | en | zh) and its translations (lib/i18n.tsv: "Vietnamese<TAB>English<TAB>中文").
#   dot_lang            the chosen language: DOT_LANG, else LANG/LC_*; anything else → vi
#   DOT_TLANG           the language this text front-end writes in (Chinese on a bare Linux console,
#                       which has no CJK glyphs, falls back to English)
#   t "Tiếng Việt %1" a the string in DOT_TLANG, %1 %2 … replaced by the arguments (no newline)
#   i18n_load           re-read after DOT_LANG changed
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
    # one pass, left to right: an argument holding "%2" is never replaced again
    while [[ $s =~ ^(([^%]|%[^1-9])*)%([1-9])(.*)$ ]]; do
        n=${BASH_REMATCH[3]}; out+="${BASH_REMATCH[1]}"
        if [ "$n" -le $# ]; then out+="${!n}"; else out+="%$n"; fi
        s="${BASH_REMATCH[4]}"
    done
    printf '%s' "$out$s"
}

i18n_load
