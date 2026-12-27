"use strict";
const test = require("node:test"), assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path");
const { spawnSync } = require("node:child_process");
const SRC = path.join(__dirname, "..", "scripts", "ai-quota.js");

function run(t, place) {
    const base = fs.mkdtempSync(path.join(os.tmpdir(), "quota-")), home = path.join(base, "home"), script = path.join(base, "dot/scripts/ai-quota.js");
    t.after(() => fs.rmSync(base, { recursive: true, force: true }));
    fs.mkdirSync(path.dirname(script), { recursive: true });
    fs.mkdirSync(home);
    fs.copyFileSync(SRC, script);
    if (place) {
        const real = path.join(base, place, "scripts/ai-quota.js");
        fs.mkdirSync(path.dirname(real), { recursive: true });
        fs.writeFileSync(real, 'console.log(process.argv.slice(2).join(" ")); process.exitCode = 3;\n');
    }
    return spawnSync(process.execPath, [script, "codex", "--json"], { encoding: "utf8", env: { ...process.env, HOME: home } });
}

test("ai-quota: hands the arguments and the exit code to the shell repo beside this one, or the installed one", t => {
    for (const place of ["hoangducdt-sell", "home/.local/share/hoangducdt-sell"]) {
        const r = run(t, place);
        assert.deepEqual([r.status, r.stdout.trim()], [3, "codex --json"], place);
    }
});

test("ai-quota: no shell repo means the quota is unknown (2), never spent", t => {
    const r = run(t, "");
    assert.equal(r.status, 2);
    assert.match(r.stderr, /không rõ hạn mức/);
});
