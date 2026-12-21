# shellcheck shell=bash
dur() {
    local s=$1
    [[ "$s" =~ ^[0-9]+$ ]] || s=0
    s=$((10#$s))
    if [ "$s" -lt 60 ]; then printf '%ds' "$s"
    elif [ "$s" -lt 3600 ]; then printf '%dm%02ds' $((s / 60)) $((s % 60))
    else printf '%dh%02dm' $((s / 3600)) $((s % 3600 / 60)); fi
}
