# shellcheck shell=bash
# A duration in seconds as people read it: 45s, 3m12s, 1h02m (engine/run.sh's summary, lib/tui.sh
# beside each part; installer/events.js duration() writes the same for the graphical installer).
dur() {
    local s=$1
    [[ "$s" =~ ^[0-9]+$ ]] || s=0
    s=$((10#$s))
    if [ "$s" -lt 60 ]; then printf '%ds' "$s"
    elif [ "$s" -lt 3600 ]; then printf '%dm%02ds' $((s / 60)) $((s % 60))
    else printf '%dh%02dm' $((s / 3600)) $((s % 3600 / 60)); fi
}
