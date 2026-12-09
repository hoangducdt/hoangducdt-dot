# shellcheck shell=bash
# what a log must not keep (5.5 A11): the value after password / passphrase / psk / token / secret /
# api key / authorization (= : or a space), and bearer tokens
# shellcheck disable=SC2016  # (sed expressions, not shell)
REDACT='s/(bearer[[:space:]]+)[A-Za-z0-9._~+\/-]+=*/\1***/Ig; s/((pass(word|phrase)?|passwd|psk|token|secret|api[_-]?key|authorization)["'"'"']?[[:space:]]*[=:][[:space:]]*["'"'"']?)(bearer[[:space:]]+\*\*\*|[^[:space:]"'"'"']+)/\1***/Ig; s/(\b(password|psk)[[:space:]]+)[^[:space:]-][^[:space:]]*/\1***/g'
redact() { sed -E "$REDACT"; }
redact_file() { [ -f "$1" ] && sed -i -E "$REDACT" "$1"; }
