const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const root = path.join(__dirname, "..");

// audit 6 R3#BK5-H1: a pick kept from an earlier install (options.env) is what Enter applies — the text
// installer showed the module's default in brackets instead, so the user got another value than shown
function bed(picks) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-tui-"));
    fs.mkdirSync(path.join(d, "st/hoangducdt-dot"), { recursive: true });
    fs.writeFileSync(path.join(d, "st/hoangducdt-dot/options.env"), picks);
    return { d, env: { ...process.env, HOME: d, XDG_STATE_HOME: path.join(d, "st"), DOT_LANG: "en" } };
}
const plain = s => s.replace(/\x1b\[[0-9;]*m/g, "");

test("engine --options: the default shown is the pick kept from an earlier install", () => {
    const { d, env } = bed("LID_ACTION_AC=lock\n");
    try {
        const out = spawnSync("bash", [path.join(root, "engine/run.sh"), "--options"], { encoding: "utf8", env }).stdout;
        const row = out.split("\n").map(l => l.split("\t")).find(f => f[1] === "LID_ACTION_AC");
        assert.equal(row[3], "lock");
        const other = out.split("\n").map(l => l.split("\t")).find(f => f[1] === "LID_ACTION");
        assert.equal(other[3], "suspend", "no pick kept: the module's default");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("text installer: Enter applies the value shown in brackets (a kept pick)", () => {
    const { d, env } = bed("LID_ACTION_AC=lock\n");
    try {
        const r = spawnSync("bash", [path.join(root, "lib/tui.sh"), "--run", "laptop", "--only", "--dry-run"], { encoding: "utf8", env, input: "\n\ny\n", timeout: 60000 });
        const out = plain(r.stdout + r.stderr);
        assert.match(out, /When the lid closes \(plugged in\) \[lock\]:/);
        assert.match(out, /Lid close: suspend \(battery\), lock \(plugged in\)/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});
