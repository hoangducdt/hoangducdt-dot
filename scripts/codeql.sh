#!/usr/bin/env bash
# CodeQL on this machine, the same as GitHub's code scanning of this repo (its default setup: actions,
# c-cpp, javascript-typescript, python; the default suite, C without a build) — to see before a push
# what the PR would be flagged for.
# Needs the gh extension: gh extension install github/gh-codeql (its CLI downloads at first use).
#   scripts/codeql.sh            → findings as text; exit 1 when there are any
#   scripts/codeql.sh --sarif F  → also keep the JavaScript SARIF file
# The database and results go to a temporary folder, removed at the end; nothing is written in the repo.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
sarif=""
[ "${1:-}" = "--sarif" ] && sarif="${2:?--sarif FILE}"

if command -v codeql >/dev/null 2>&1; then cq=(codeql)
elif command -v gh >/dev/null 2>&1 && grep -q 'github/gh-codeql' <<<"$(gh extension list 2>/dev/null)"; then cq=(gh codeql)
else
    echo "CodeQL is not installed: gh extension install github/gh-codeql (then gh codeql version downloads its CLI)" >&2
    exit 2
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# (only the files git tracks, as the CI's checkout has them: no node_modules, no build output)
mkdir -p "$tmp/src"
git -C "$root" ls-files -z | (cd "$root" && xargs -0 cp --parents -t "$tmp/src")

langs=(actions cpp javascript python)
"${cq[@]}" database create "$tmp/db" --db-cluster --language="$(IFS=,; echo "${langs[*]}")" --build-mode=none \
    --source-root="$tmp/src" --overwrite --quiet >&2
sarifs=()
for l in "${langs[@]}"; do
    "${cq[@]}" database analyze "$tmp/db/$l" "codeql/$l-queries:codeql-suites/$l-code-scanning.qls" \
        --download --format=sarif-latest --output="$tmp/$l.sarif" --quiet >&2
    sarifs+=("$tmp/$l.sarif")
done
[ -n "$sarif" ] && cp "$tmp/javascript.sarif" "$sarif"

# alerts dismissed on GitHub (false positive, used in tests…) are not shown again: "rule<TAB>path" lines
# (offline, not signed in or no remote there: nothing hidden)
(cd "$root" && gh api "repos/{owner}/{repo}/code-scanning/alerts?state=dismissed&per_page=100" --paginate \
    --jq '.[] | [.rule.id, .most_recent_instance.location.path] | @tsv') > "$tmp/dismissed" 2>/dev/null \
    || : > "$tmp/dismissed"

(cd "$root" && node - "$tmp/dismissed" "${sarifs[@]}") <<'JS'
const fs = require("fs");
const hidden = new Set(fs.readFileSync(process.argv[2], "utf8").split("\n").filter(Boolean));
const out = [];
let skipped = 0;
for (const f of process.argv.slice(3)) for (const run of JSON.parse(fs.readFileSync(f, "utf8")).runs) for (const r of run.results || []) {
    const l = r.locations?.[0]?.physicalLocation;
    if (hidden.has(r.ruleId + "\t" + l?.artifactLocation?.uri)) { skipped++; continue; }
    out.push(`${l?.artifactLocation?.uri}:${l?.region?.startLine}: ${r.ruleId} — ${r.message.text.split("\n")[0]}`);
}
out.sort().forEach(x => console.log(x));
console.error((out.length ? `${out.length} finding(s)` : "CodeQL: no findings") + (skipped ? ` (${skipped} dismissed on GitHub, not shown)` : ""));
process.exit(out.length ? 1 : 0);
JS
