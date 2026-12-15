// The summary page let Install be pressed while the AUR packages were still being listed, fetched or
// read: each one not approved yet was skipped by the install (clean install, 2026-12-15).
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path");
const A = require("../installer/aurreview.js");
const qml = f => fs.readFileSync(path.join(__dirname, "../installer", f), "utf8");
const row = (name, state, hash = "h") => ({ name, hash, state, dir: "/d" });
const S = o => Object.assign({ reviewOn: true, listed: true, listing: false, fetching: false, names: ["a", "b"], rows: [row("a", "approved"), row("b", "approved")] }, o);

test("Install waits for the review: listing, fetching, unread, changed, failed, missing rows", () => {
    assert.equal(A.ready(S()), true);
    assert.equal(A.ready(S({ rows: [row("a", "approved"), row("b", "refused")] })), true, "refused is a decision");
    assert.equal(A.ready(S({ names: [], rows: [] })), true, "nothing from the AUR");
    for (const o of [{ listed: false, names: [], rows: [] }, { listing: true }, { fetching: true }, { rows: [] }, { rows: [row("a", "approved")] }])
        assert.equal(A.ready(S(o)), false, JSON.stringify(o));
    for (const st of ["new", "changed", "failed"]) assert.equal(A.ready(S({ rows: [row("a", "approved"), row("b", st)] })), false, st);
    assert.equal(A.ready(S({ rows: [row("a", "approved"), row("b", "approved"), row("dep", "new")] })), false, "a package one of them needs");
    assert.equal(A.ready(S({ reviewOn: false, listed: false, rows: [] })), true, "review off");
});
// audit 8 R1#H1: the rows of an earlier choice (one with AUR packages) held Install back for good once the
// choice had none left — the review box hid itself and nothing could be pressed
test("a choice with no AUR package left: the rows of the earlier choice don't hold Install back", () => {
    const stale = [row("rider", "new"), row("dep", "new")];
    assert.deepEqual(A.undecided([], stale), []);
    assert.equal(A.ready(S({ names: [], rows: stale })), true);
    assert.deepEqual(A.undecided(["rider"], stale), ["rider", "dep"], "still asked while the package is picked");
    assert.match(qml("AurReview.qml"), /function refetch\(\): void \{\s*if \(!reviewOn\) return;[^\n]*\n[^\n]*\n\s*if \(!names\.length\) \{ refusedBefore = [^;]*; rows = \[\];/);
});
test("skip the rest refuses only the undecided ones; a fetch again keeps a refusal of the same files", () => {
    const r = A.refuseRest(["a", "b", "c"], [row("a", "approved"), row("b", "new")]);
    assert.deepEqual(r.map(x => x.name + ":" + x.state), ["a:approved", "b:refused", "c:refused"]);
    assert.equal(A.ready(S({ names: ["a", "b", "c"], rows: r })), true);
    assert.equal(A.merge([row("b", "refused", "1")], [row("b", "new", "1")])[0].state, "refused");
    assert.equal(A.merge([row("b", "refused", "1")], [row("b", "new", "2")])[0].state, "new");
    assert.equal(A.merge([row("b", "refused", "")], [row("b", "failed", "")])[0].state, "failed");
});
test("shell.qml: the Install button and start() both wait for the review", () => {
    const s = qml("shell.qml");
    assert.match(s, /enabled: app\.canInstall; text: I18n\.tr\("Cài đặt"\)/);
    assert.match(s, /readonly property bool canInstall: problems\(\)\.length === 0 && aurReview\.ready/);
    assert.match(s, /function start\(only: var\): void \{\s*if \(!only && !canInstall\) \{[^\n]*return; \}/);
    assert.match(qml("AurReview.qml"), /readonly property bool ready: Aur\.ready\(/);
});
test("progress: each @step line moves it; a needed package joins the list; other output ignored", () => {
    let p = A.progress(A.progressStart([]), "@step\tcheck\t3\t20\trider");
    assert.deepEqual([p.phase, p.n, p.total, p.name], ["check", 3, 20, "rider"]);
    p = A.progressStart(["a", "b"]);
    assert.deepEqual(p.items.map(i => i.state), ["waiting", "waiting"]);
    for (const l of ["@step\tfetch\ta", "Cloning into 'a'...", "@step\tgot\ta\tnew", "@step\tfetch\tdep"]) p = A.progress(p, l);
    assert.deepEqual([p.phase, p.n, p.total, p.name], ["fetch", 1, 3, "dep"]);
    assert.deepEqual(p.items, [{ name: "a", state: "new" }, { name: "b", state: "waiting" }, { name: "dep", state: "fetching" }]);
});

// audit 9 R4-6: another choice in the summary lists the packages again — names emptied first, so rows
// were emptied and every "Không duyệt" was asked again. A refusal is remembered across the relist (same
// package, same files) as it is across a refetch.
test("AurReview: a package refused stays refused when the list is made again", () => {
    const s = qml("AurReview.qml");
    assert.match(s, /property var refusedBefore: \[\]/);
    assert.match(s, /refusedBefore = refusedBefore\.concat\(rows\.filter\(r => r\.state === "refused"\)\); rows = \[\];/);
    assert.match(s, /Aur\.merge\(root\.rows\.concat\(root\.refusedBefore\), /);
    const A = require("../installer/aurreview.js");
    const kept = [{ name: "x", hash: "h1", state: "refused", dir: "" }];
    assert.equal(A.merge([].concat(kept), [{ name: "x", hash: "h1", state: "new", dir: "/d" }])[0].state, "refused");
});
