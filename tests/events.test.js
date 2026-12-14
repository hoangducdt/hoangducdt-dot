const test = require("node:test");
const assert = require("node:assert/strict");
const { asUser } = require("./lib/asuser.js");
const E = require("../installer/events.js");

// A real install: Claude's installer ended its output with a terminal code and no newline, the
// engine's "@module claude ok 0" came after it on the same line — the window showed it as log text
// and Claude Code kept spinning forever.
test("installer events: terminal codes and control characters before an engine line don't hide it", () => {
    for (const pre of ["\x1b[?25h", "\x1b[0m", "\r", "\x1b]0;title\x07", "\x1b(B", "\x1b[2K\r", "​", "﻿"])
        assert.deepEqual(E.parse(pre + "@module claude ok 0"), { kind: "module", id: "claude", what: "ok", args: ["0"] }, JSON.stringify(pre));
    assert.deepEqual(E.parse("@module base start 1 3 Hệ thống lõi"), { kind: "module", id: "base", what: "start", args: ["1", "3", "Hệ", "thống", "lõi"] });
    assert.deepEqual(E.parse("@progress 2 4 paru"), { kind: "progress", a: 2, b: 4, text: "paru" });
    assert.deepEqual(E.parse("@status Receiving 10%"), { kind: "status", text: "Receiving 10%" });
    assert.deepEqual(E.parse("@done fail ollama claude"), { kind: "done", ok: false, failed: "ollama claude" });
    assert.deepEqual(E.parse("@done ok"), { kind: "done", ok: true, failed: "" });
    assert.deepEqual(E.parse("@log /x/install.log"), { kind: "log", path: "/x/install.log" });
    // a log line keeps its text (colour codes dropped), a mention of "@module" inside text is not an event
    assert.deepEqual(E.parse("\x1b[1;32m==> xong\x1b[0m"), { kind: "text", text: "==> xong" });
    assert.deepEqual(E.parse("echo @module x ok"), { kind: "text", text: "echo @module x ok" });
});

test("installer events: at the end, a part still marked running gets its result (never spins forever)", () => {
    const st = { base: "ok", claude: "running", ollama: "running", wallpapers: "pending" };
    assert.deepEqual(E.finish(st, true, ""), { base: "ok", claude: "ok", ollama: "ok", wallpapers: "pending" });
    assert.deepEqual(E.finish(st, false, "ollama"), { base: "ok", claude: "ok", ollama: "fail", wallpapers: "pending" });
    // the engine killed (no "@done"): what was running did not finish
    assert.deepEqual(E.finish(st, false, "?"), { base: "ok", claude: "fail", ollama: "fail", wallpapers: "pending" });
    // the next part starting means the one before it has ended
    assert.deepEqual(E.started({ claude: "running", base: "ok" }, "wallpapers"), { claude: "ok", base: "ok", wallpapers: "running" });
});

// 4.7 R4: a run whose modules left parts out ("warn") is not plainly "installed" — the end screen
// (and the terminal) name them
test("installer events: warned() lists the modules that ended with a warning", () => {
    assert.deepEqual(E.warned({ base: "ok", apps: "warn", ai: "warn", net: "fail" }), ["apps", "ai"]);
    assert.deepEqual(E.warned({ base: "ok" }), []);
    assert.deepEqual(E.warned(null), []);
});

test("install.sh: the terminal summary names modules with a warning instead of a plain 'Cài xong'", () => {
    const sh = require("node:fs").readFileSync(require("node:path").join(__dirname, "../install.sh"), "utf8");
    assert.match(sh, /@module \\\(\[\^ \]\*\\\) warn/);
});

// 4.7 R4: `install.sh --restore --lang en` must not hand "--lang en" to restore.sh as the run name
test("install.sh --restore drops --lang (and its value) before calling restore.sh", () => {
    const { spawnSync } = require("node:child_process"), os = require("node:os"), fs = require("node:fs"), path = require("node:path");
    const home = fs.mkdtempSync(path.join(os.tmpdir(), "hd-rs-"));
    try {
        const r = spawnSync("bash", [path.join(__dirname, "../install.sh"), "--restore", "--lang", "en", "--dry-run"], { encoding: "utf8", env: { ...process.env, HOME: home } });
        assert.doesNotMatch(r.stdout + r.stderr, /--lang|\/en\b/, r.stdout + r.stderr);
    } finally { fs.rmSync(home, { recursive: true, force: true }); }
});

// 4.7 R4: restore.sh speaks the installer's language (DOT_LANG / --lang), not only Vietnamese
test("install.sh --restore --lang en: restore.sh's messages are in English", asUser, () => {
    const { spawnSync } = require("node:child_process"), os = require("node:os"), fs = require("node:fs"), path = require("node:path");
    const home = fs.mkdtempSync(path.join(os.tmpdir(), "hd-rl-"));
    try {
        const r = spawnSync("bash", [path.join(__dirname, "../install.sh"), "--restore", "--lang", "en"], { encoding: "utf8", env: { ...process.env, HOME: home } });
        assert.equal(r.status, 1);
        assert.match(r.stderr, /No backup/);
        const B = path.join(home, ".dotfiles-backup/20260101-000000"); fs.mkdirSync(B, { recursive: true });
        fs.writeFileSync(path.join(B, "manifest.tsv"), "");
        const r2 = spawnSync("bash", [path.join(__dirname, "../install.sh"), "--restore", "--lang", "zh", "--dry-run"], { encoding: "utf8", env: { ...process.env, HOME: home } });
        assert.equal(r2.status, 0, r2.stderr);
        assert.doesNotMatch(r2.stdout, /Khôi phục|Xong/);
    } finally { fs.rmSync(home, { recursive: true, force: true }); }
});

// 5.7 C7: the time a part took ("@module <id> ok <code> <seconds>"), as the engine's summary writes it
test("events: a part's duration (5.7 C7)", () => {
    assert.deepEqual(E.parse("@module base ok 0 192"), { kind: "module", id: "base", what: "ok", args: ["0", "192"] });
    assert.deepEqual([0, 45, 60, 192, 3600, 3725].map(E.duration), ["0s", "45s", "1m00s", "3m12s", "1h00m", "1h02m"]);
    assert.equal(E.duration(undefined), "");
    assert.equal(E.duration("x"), "");
    assert.equal(E.seconds(E.parse("@module base ok 0 192")), 192);
    assert.equal(E.seconds(E.parse("@module base ok 0")), -1, "an engine without times: nothing shown");
});
