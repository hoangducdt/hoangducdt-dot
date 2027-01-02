const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path");
const ROOT = path.join(__dirname, "..");
const read = f => fs.readFileSync(path.join(ROOT, f), "utf8");

test("AGENTS.md holds the rules, small enough for every tool to read whole", () => {
    const a = read("AGENTS.md");
    assert.ok(Buffer.byteLength(a) <= 12288, "AGENTS.md is " + Buffer.byteLength(a) + " bytes");
    for (const h of ["## Dự án này", "## Bảng tra", "## Quy tắc chung"]) assert.ok(a.includes(h), h);
    assert.ok(!fs.existsSync(path.join(ROOT, "GEMINI.md")), "one rule file: Antigravity reads AGENTS.md and GEMINI.md both");
});

test("CLAUDE.md only brings AGENTS.md in, plus what is Claude Code's own", () => {
    const c = read("CLAUDE.md");
    assert.match(c, /^@AGENTS\.md$/m);
    assert.ok(Buffer.byteLength(c) < 3000, "CLAUDE.md keeps no copy of the rules");
    assert.ok(!c.includes("## Quy tắc chung"), "the rules live in AGENTS.md");
});
