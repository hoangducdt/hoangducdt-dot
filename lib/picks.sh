# shellcheck shell=bash
picks_unq() {
    local v=$1 out="" c seq
    if [[ "$v" =~ ^\$\'(.*)\'$ ]]; then
        v=${BASH_REMATCH[1]}
        while [ -n "$v" ]; do
            c=${v:0:1}
            if [ "$c" != '\' ]; then out+=$c; v=${v:1}; continue; fi
            if [[ "$v" =~ ^\\([\'\"\\?]) ]]; then out+=${BASH_REMATCH[1]}; v=${v:2}; continue; fi
            if [[ "$v" =~ ^\\([abeEfnrtv]|[0-7]{1,3}|x[0-9A-Fa-f]{1,2}|u[0-9A-Fa-f]{1,4}|U[0-9A-Fa-f]{1,8}) ]]; then
                seq=${BASH_REMATCH[1]}; [ "$seq" = E ] && seq=e
                printf -v c "\\$seq"; out+=$c; v=${v:$((${#seq} + 1))}; continue
            fi
            out+=${v:1:1}; v=${v:2}
        done
    elif [[ "$v" =~ ^\'(.*)\'$ ]]; then
        out=${BASH_REMATCH[1]}
    elif [[ "$v" =~ ^\"(.*)\"$ ]]; then
        v=${BASH_REMATCH[1]}
        while [ -n "$v" ]; do
            c=${v:0:1}
            if [ "$c" = '\' ] && [[ "${v:1:1}" == [\"\\\$\`] ]]; then out+=${v:1:1}; v=${v:2}; else out+=$c; v=${v:1}; fi
        done
    else
        while [ -n "$v" ]; do
            c=${v:0:1}
            if [ "$c" = '\' ]; then out+=${v:1:1}; v=${v:2}; else out+=$c; v=${v:1}; fi
        done
    fi
    printf '%s' "$out"
}
