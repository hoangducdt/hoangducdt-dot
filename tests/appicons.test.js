const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path");
const A = require("../installer/appicons.js");

const listed = g => fs.readFileSync(path.join(__dirname, "..", "packages", g + ".txt"), "utf8")
    .split("\n").map(l => l.replace(/#.*/, "").trim().split(/\s+/)[0]).filter(x => x);

test("appicons: every program offered on the Tuỳ chỉnh page has its own icon (theme names + a symbol)", () => {
    const missing = [];
    for (const g of ["apps", "dev", "gaming"])
        for (const p of listed(g)) if (!A.MAP[p]) missing.push(g + ":" + p);
    assert.deepEqual(missing, []);
});

test("appicons: theme names first (the app's own logo when an icon theme has it), then a symbol", () => {
    const b = A.iconOf("brave-bin");
    assert.ok(b.theme.indexOf("brave-browser") >= 0);
    assert.equal(b.sym, "public");
    assert.ok(A.iconOf("visual-studio-code-bin").theme.indexOf("visual-studio-code") >= 0);
    // unknown: the name without -bin / -git / -stable, and a generic package symbol
    assert.deepEqual(A.iconOf("foo-bar-git"), { theme: ["foo-bar"], sym: "package_2" });
    assert.deepEqual(A.iconOf(""), { theme: [], sym: "package_2" });
});
