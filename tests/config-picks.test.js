const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const root = path.join(__dirname, "..");

// audit 6 R2#M1: options.env (a file in the user's folder) was read back with eval — only $( ${ and `
// were refused, so "K=a;touch X" ran a command, in the engine holding the sudo ticket
function bed(lines) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-picks-"));
    fs.mkdirSync(path.join(d, "st/hoangducdt-dot"), { recursive: true });
    fs.writeFileSync(path.join(d, "st/hoangducdt-dot/options.env"), lines);
    return { d, env: { ...process.env, HOME: d, XDG_STATE_HOME: path.join(d, "st"), DOT: root, T_ROOT: root } };
}
const FORGED = ["QS_PIN=no;touch $T_X/a", "AUR_REVIEW=yes&&touch $T_X/b", "LID_ACTION=x|touch $T_X/c", "LID_ACTION_AC=$(touch $T_X/d)", "TIMEZONE=\"x\";touch $T_X/e"];

test("lib/config.sh: a forged options.env line never runs anything", () => {
    const { d, env } = bed("");
    try {
        const x = path.join(d, "x"); fs.mkdirSync(x);
        fs.writeFileSync(path.join(d, "st/hoangducdt-dot/options.env"), FORGED.map(l => l.replace(/\$T_X/g, x)).join("\n") + "\n");
        spawnSync("bash", ["-c", 'cd "$HOME"; . "$T_ROOT/lib/config.sh"; echo "QS_PIN=$QS_PIN"'], { encoding: "utf8", env });
        assert.deepEqual(fs.readdirSync(x), []);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("engine: a forged options.env line never runs anything (loadpicks, --options)", () => {
    const { d, env } = bed("");
    try {
        const x = path.join(d, "x"); fs.mkdirSync(x);
        fs.writeFileSync(path.join(d, "st/hoangducdt-dot/options.env"), FORGED.map(l => l.replace(/\$T_X/g, x)).join("\n") + "\n");
        spawnSync("bash", [path.join(root, "engine/run.sh"), "--options"], { encoding: "utf8", env: { ...env, DOT_MODULES: undefined } });
        assert.deepEqual(fs.readdirSync(x), []);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("picks written by savepicks (printf %q) read back as they were", () => {
    const vals = ["/home/u/OD Sync", 'Documents; "My Pics"', "a'b", "tab\there", "x$y", "", "plain", "é ü 中"];
    const { d, env } = bed("");
    try {
        const r = spawnSync("bash", ["-c", 'i=0; for v in "$@"; do printf "ONEDRIVE_SYNC_DIR=%q\\n" "$v"; done', "_", ...vals], { encoding: "utf8" });
        for (const [i, line] of r.stdout.trim().split("\n").entries()) {
            fs.writeFileSync(path.join(d, "st/hoangducdt-dot/options.env"), line + "\n");
            const o = spawnSync("bash", ["-c", 'unset ONEDRIVE_SYNC_DIR; . "$T_ROOT/lib/config.sh"; printf "%s" "$ONEDRIVE_SYNC_DIR"'], { encoding: "utf8", env });
            assert.equal(o.stdout, vals[i], line);
        }
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("a line written by hand in double quotes reads as its text, nothing expanded", () => {
    const { d, env } = bed('ONEDRIVE_SYNC_DIR="/a b/$HOME/\\"q\\""\n');
    try {
        const o = spawnSync("bash", ["-c", '. "$T_ROOT/lib/config.sh"; printf "%s" "$ONEDRIVE_SYNC_DIR"'], { encoding: "utf8", env });
        assert.equal(o.stdout, '/a b/$HOME/"q"');
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});
