// Shell code the tests hand to bash -c must not carry the checkout's path pasted in: a checkout path with
// " or $ in it breaks out of the quotes (CodeQL js/shell-command-injection-from-environment). Tests name it
// "$T_ROOT" (or pass it as an argument) instead — this catches a new one before code scanning does.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path");

test("tests: no bash -c code with the checkout path pasted in (CodeQL shell-command-injection-from-environment)", () => {
    const bad = [];
    for (const f of fs.readdirSync(__dirname).filter(n => n.endsWith(".test.js"))) {
        fs.readFileSync(path.join(__dirname, f), "utf8").split("\n").forEach((l, i) => {
            if (/"-c",\s*`[^`]*\$\{(root|__dirname|ROOT|DOT)\b/.test(l)) bad.push(`${f}:${i + 1}`);
        });
    }
    assert.deepEqual(bad, []);
});
