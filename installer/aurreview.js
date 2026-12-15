// The AUR review on the summary page (AurReview.qml): when Install may be pressed. Pure functions:
// used by AurReview.qml and tests/aurreview.test.js.
// rows: [{ name, hash, state: approved | refused | new | changed | failed, dir }]; names: the packages
// the parts picked would build (rows also holds the AUR packages those need).

// the packages nobody decided on yet: not read, changed since, not fetched — or named but not in rows.
// No AUR package picked: nothing to decide, whatever rows an earlier choice left (audit 8 R1#H1)
function undecided(names, rows) {
    if (!(names || []).length) return [];
    const list = rows || [];
    const open = list.filter(r => r.state !== "approved" && r.state !== "refused").map(r => r.name);
    return open.concat((names || []).filter(n => !list.some(r => r.name === n)));
}
// review off: nothing to wait for; on: the list read, its files fetched, every package approved or refused
// — before that the install skipped each one not approved, without the person having been asked
function ready(s) {
    return !s.reviewOn || (s.listed && !s.listing && !s.fetching && undecided(s.names, s.rows).length === 0);
}
// rows fetched again: a package refused stays refused while its files are the same
function merge(old, fresh) {
    return fresh.map(r => r.state !== "approved" && (old || []).some(o => o.name === r.name && o.hash === r.hash && r.hash !== "" && o.state === "refused")
        ? Object.assign({}, r, { state: "refused" }) : r);
}
// "skip the rest": every package not decided on is refused
function refuseRest(names, rows) {
    const open = undecided(names, rows), list = rows || [];
    return list.map(r => open.indexOf(r.name) >= 0 ? Object.assign({}, r, { state: "refused" }) : r)
        .concat(open.filter(n => !list.some(r => r.name === n)).map(n => ({ name: n, hash: "", state: "refused", dir: "" })));
}
// Progress while listing / fetching: the "@step" lines of scripts/aur-review.sh (its stderr), one at a time
// → { phase: ""|shell|check|fetch, n, total, name, items: [{ name, state: waiting|fetching|<row state> }] }
function progressStart(names) { return { phase: "", n: 0, total: (names || []).length, name: "", items: (names || []).map(n => ({ name: n, state: "waiting" })) }; }
function progress(p, line) {
    const f = String(line).split("\t");
    if (f[0] !== "@step") return p;      // (what git or pacman says)
    if (f[1] === "shell") return Object.assign({}, p, { phase: "shell", name: "" });
    if (f[1] === "check") return Object.assign({}, p, { phase: "check", n: parseInt(f[2]) || 0, total: parseInt(f[3]) || 0, name: f[4] || "" });
    if (f[1] !== "fetch" && f[1] !== "got") return p;
    const st = f[1] === "fetch" ? "fetching" : f[3];
    // (a package one of them needs: not in the list yet)
    const items = p.items.some(i => i.name === f[2]) ? p.items.map(i => i.name === f[2] ? { name: i.name, state: st } : i) : p.items.concat([{ name: f[2], state: st }]);
    return { phase: "fetch", name: f[1] === "fetch" ? f[2] : p.name, items: items, total: items.length,
             n: items.filter(i => i.state !== "waiting" && i.state !== "fetching").length };
}
if (typeof module !== "undefined") module.exports = { undecided, ready, merge, refuseRest, progressStart, progress };
