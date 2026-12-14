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

// audit 7 R4#F6: the module list printed a group's header again each time the group came back
// (rows in file order: Hệ thống … Ứng dụng … Hệ thống …) — rows are now listed group by group, and the
// number typed is the one shown beside the row
function mods(files) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-tuig-"));
    const m = path.join(d, "modules"); fs.mkdirSync(m);
    for (const [f, s] of Object.entries(files)) fs.writeFileSync(path.join(m, f), s);
    return { d, env: { ...process.env, PATH: "/usr/bin:/bin", TERM: "xterm", HOME: d, DOT_MODULES: m, DOT_LOGS: path.join(d, "logs"), XDG_STATE_HOME: path.join(d, "st") } };
}
const mod = (title, group, extra = "") => `# title: ${title}\n# desc: d\n# default: off\n# group: ${group}\n${extra}main() { echo "ran ${title}"; }\n`;

test("text installer: each group's header once, rows numbered as shown (audit 7 R4#F6)", () => {
    const { d, env } = mods({ "10-a.sh": mod("ModA", "G1"), "20-b.sh": mod("ModB", "G2"), "30-c.sh": mod("ModC", "G1") });
    try {
        const r = spawnSync("bash", [path.join(root, "lib/tui.sh"), "--dry-run"], { encoding: "utf8", env: { ...env, DOT_LANG: "en" }, input: "2\n\ny\n", timeout: 30000 });
        const out = plain(r.stdout);
        const menu = out.slice(0, out.indexOf("> "));   // (the first screen)
        assert.equal(menu.match(/^ G1$/gm)?.length, 1, menu);
        assert.match(menu, / 1 \[ \] ModA\s+d\s+2 \[ \] ModC\s+d\s+G2\s+3 \[ \] ModB/);
        assert.match(out, /ran ModC/);
        assert.doesNotMatch(out, /ran ModB/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 7 R3#L2: the text installer a graphical one fell back to asked "Read and approve each
// package's PKGBUILD…" before the language was picked (so in the console's language), then asked
// AUR_REVIEW again among the options — now asked once, after the language, and not again
test("text installer: the PKGBUILD question comes after the language, once (audit 7 R3#L2)", () => {
    const { d, env } = mods({ "10-a.sh": mod("ModA", "G1", "# option: AUR_REVIEW | choice:no,yes | $AUR_REVIEW | ReviewOpt\n").replace("default: off", "default: on") });
    const tty = path.join(d, "tty"); fs.writeFileSync(tty, "n\n");
    try {
        const e = { ...env, DOT_AUR_ASK: "1", DOT_TTY: tty, AUR_REVIEW_CMD: "true" };
        delete e.DOT_LANG; delete e.AUR_REVIEW;
        const r = spawnSync("bash", [path.join(root, "lib/tui.sh"), "--dry-run"], { encoding: "utf8", env: e, input: "2\n\ny\n", timeout: 30000 });
        const out = plain(r.stdout);
        assert.ok(out.indexOf("Language") >= 0 && out.indexOf("Read and approve each package") > out.indexOf("Language"), out);
        assert.equal(out.match(/Read and approve each package/g)?.length, 1, out);
        assert.doesNotMatch(out, /ReviewOpt\S* \[/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 7 R3#L5: a failed install told to "run install.sh again" — what goes on from the failed part
// is install.sh --resume
test("text installer: a failed install points to install.sh --resume (audit 7 R3#L5)", () => {
    const { d, env } = mods({ "10-a.sh": "# title: ModA\n# desc: d\n# default: on\n# group: G1\nmain() { return 3; }\n" });
    try {
        const r = spawnSync("bash", [path.join(root, "lib/tui.sh"), "--run", "a"], { encoding: "utf8", env: { ...env, DOT_LANG: "en", DOT_TUI_DEFAULTS: "1" }, input: "", timeout: 30000 });
        assert.match(plain(r.stdout), /install\.sh --resume/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});
