// audit 4 R2#14: a plain Qt `Text {}` defaults to AutoText — HTML in a log line or a drive label was
// rendered, an <img src="http://…"> fetched. Every raw Text of the installer states its textFormat.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path"), { execFileSync } = require("node:child_process");
const root = path.join(__dirname, "..");

test("installer: every raw Text {} sets textFormat", () => {
    const files = execFileSync("git", ["ls-files", "*.qml"], { cwd: root, encoding: "utf8" }).split("\n").filter(Boolean);
    const bad = [];
    for (const f of files) {
        const s = fs.readFileSync(path.join(root, f), "utf8"), re = /(^|[\s;{])Text\s*\{/g;
        let m;
        while ((m = re.exec(s))) {
            const i = s.indexOf("{", m.index + m[1].length);
            let depth = 0, j = i, own = "";
            for (; j < s.length; j++) {
                const c = s[j];
                if (c === "{") depth++;
                if (depth === 1) own += c;
                if (c === "}" && --depth === 0) break;
            }
            if (!/textFormat\s*:/.test(own)) bad.push(f + ":" + s.slice(0, m.index).split("\n").length);
        }
    }
    assert.deepEqual(bad, []);
});

// audit 4 R2#13: the install lock fell back to /tmp without XDG_RUNTIME_DIR — another user's file
// there blocked every run
test("install lock never under /tmp", () => {
    const s = fs.readFileSync(path.join(root, "install.sh"), "utf8");
    assert.doesNotMatch(s, /:-\/tmp\}\/hoangducdt-dot\.lock/);
    assert.match(s, /__lf="\$__ld\/hoangducdt-dot\.lock"/);
});

// audit 4 R1#L1: the language changed while the module list was still loading → `running = true` on a
// running Process does nothing, the list stayed in the old language
test("installer: a language change during listing lists again after", () => {
    const s = fs.readFileSync(path.join(root, "installer/shell.qml"), "utf8");
    assert.equal((s.match(/onRunningChanged: if \(!running && again\) \{ again = false; running = true; \}/g) || []).length, 2);
    assert.match(s, /if \(p\.running\) p\.again = true; else p\.running = true;/);
});
