# shellcheck shell=bash
# shellcheck disable=SC2016
REDACT='s/(bearer[[:space:]]+)[A-Za-z0-9._~+\/-]+=*/\1***/Ig; s/((pass(word|phrase)?|passwd|psk|token|secret|api[_-]?key|authorization)["'"'"']?[[:space:]]*[=:][[:space:]]*["'"'"']?)(bearer[[:space:]]+\*\*\*|[^[:space:]"'"'"']+)/\1***/Ig; s/(\b(password|psk)[[:space:]]+)[^[:space:]-][^[:space:]]*/\1***/g'
redact() { sed -E "$REDACT"; }
redact_file() { [ -f "$1" ] && sed -i -E "$REDACT" "$1"; }
