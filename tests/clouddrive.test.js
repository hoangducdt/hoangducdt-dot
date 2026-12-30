const test = require("node:test");
const assert = require("node:assert");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { spawnSync } = require("node:child_process");

const root = path.join(__dirname, "..");

function run(to, refuse, before, build = "exit 0", extra = {}) {
    const home = fs.mkdtempSync(path.join(os.tmpdir(), "clouddrive-"));
    if (before) before(home);
    const sell = path.join(home, "sell");
    fs.mkdirSync(path.join(sell, "scripts"), { recursive: true });
    fs.mkdirSync(path.join(home, ".local/bin"), { recursive: true });
    fs.writeFileSync(path.join(sell, "scripts/install.sh"), "echo fuse3\n");
    fs.writeFileSync(path.join(sell, "scripts/onedrive-build.sh"), build + "\n");
    fs.writeFileSync(path.join(home, ".local/bin/sell-onedrive"), `#!/bin/sh\n[ "$3" = folder ] && [ -e "$4" ] && echo existed >> "$HOME/folder-check"\n[ "$3" = folder ] && printf "%s\\n" "$4" >> "$HOME/folder-calls"\n${refuse ? 'echo "config: refused" >&2; exit 1' : "exit 0"}\n`, { mode: 0o755 });
    const script = `
dry() { return 1; }; warn() { echo "warn $*"; }; soft_fail() { echo "soft_fail $1"; }; info() { :; }
untrusted() { "$@"; }; sell_seal() { SELL_SEALED="$1"; }; sell_unseal() { SELL_SEALED=""; }; SELL_REPO=x; pkg_install() { :; }; systemctl() { echo "systemctl $*"; }
. "$CD_ROOT/lib/mounts.sh"; . "$CD_ROOT/lib/clouddrive.sh"
cloud_drive gdrive "Google Drive" "$CD_TO"; echo "rc=$?"`;
    const r = spawnSync("bash", ["-c", script], { encoding: "utf8", env: { PATH: process.env.PATH, HOME: home, SELL_DIR: sell,
        XDG_STATE_HOME: path.join(home, "state"), CD_ROOT: root, CD_TO: to.replace("<home>", home), ...extra } });
    return { r, home };
}

test("cloud_drive: a refused new nested folder leaves none of the folders it made", () => {
    const { r, home } = run("<home>/OneDrive/a/b/Google", true);
    try {
        assert.match(r.stdout, /rc=2/, r.stdout + r.stderr);
        assert.doesNotMatch(r.stdout, /enable/);
        assert.ok(!fs.existsSync(path.join(home, "OneDrive")), "parents left: " + fs.readdirSync(home).join(" "));
    } finally { fs.rmSync(home, { recursive: true, force: true }); }
});

test("cloud_drive: a refused folder that was there stays, its contents too", () => {
    const { r, home } = run("<home>/Old/Cloud", true, h => {
        fs.mkdirSync(path.join(h, "Old/Cloud"), { recursive: true });
        fs.writeFileSync(path.join(h, "Old/Cloud/mine.txt"), "x");
    });
    try {
        assert.match(r.stdout, /rc=2/);
        assert.equal(fs.readFileSync(path.join(home, "Old/Cloud/mine.txt"), "utf8"), "x");
    } finally { fs.rmSync(home, { recursive: true, force: true }); }
});

test("cloud_drive: a folder taken is made and the service turned on", () => {
    const { r, home } = run("<home>/Mây/Google Drive", false);
    try {
        assert.match(r.stdout, /systemctl --user enable sell-gdrive\.service/);
        assert.match(r.stdout, /rc=0/);
        assert.ok(fs.statSync(path.join(home, "Mây/Google Drive")).isDirectory());
    } finally { fs.rmSync(home, { recursive: true, force: true }); }
});

test("cloud_drive: a failed build leaves the drive marked as chosen, with its folder; on, the mark goes", () => {
    const pend = h => path.join(h, "state/hoangducdt/gdrive/install-pending");
    let { r, home } = run("<home>/Mây/G", false, null, "exit 4");
    try {
        assert.match(r.stdout, /rc=2/);
        assert.equal(fs.readFileSync(pend(home), "utf8"), path.join(home, "Mây/G") + "\n");
    } finally { fs.rmSync(home, { recursive: true, force: true }); }
    ({ r, home } = run("", false, null, "exit 4"));
    try { assert.equal(fs.readFileSync(pend(home), "utf8"), "\n", "the default folder"); } finally { fs.rmSync(home, { recursive: true, force: true }); }
    ({ r, home } = run("<home>/Mây/G", false));
    try { assert.match(r.stdout, /rc=0/); assert.ok(!fs.existsSync(pend(home))); } finally { fs.rmSync(home, { recursive: true, force: true }); }
});

test("cloud_drive: the folder is checked before anything is made", () => {
    for (const refuse of [true, false]) {
        const { r, home } = run("<home>/OneDrive/a/Google", refuse);
        try {
            assert.ok(!fs.existsSync(path.join(home, "folder-check")), "made before the check: " + r.stdout + r.stderr);
            assert.equal(fs.existsSync(path.join(home, "OneDrive")), !refuse);
        } finally { fs.rmSync(home, { recursive: true, force: true }); }
    }
});

const config = dir => h => {
    fs.mkdirSync(path.join(h, ".config/hoangducdt"), { recursive: true });
    fs.writeFileSync(path.join(h, ".config/hoangducdt/gdrive.json"), JSON.stringify({ mountDir: dir }));
};
const folders = home => { try { return fs.readFileSync(path.join(home, "folder-calls"), "utf8").trim().split("\n"); } catch { return []; } };

test("cloud_drive: a repair keeps the folder changed in Settings; one asked for now wins (audit 12 D4#1)", () => {
    let { r, home } = run("<home>/Old", false, config("/data/New"));
    try {
        assert.match(r.stdout, /rc=0/, r.stdout + r.stderr);
        assert.deepEqual(folders(home), []);
        assert.ok(!fs.existsSync(path.join(home, "Old")));
        assert.match(r.stdout, /enable sell-gdrive/);
    } finally { fs.rmSync(home, { recursive: true, force: true }); }
    ({ r, home } = run("<home>/Old", false, config("/data/New"), "exit 0", { OPT_EXPLICIT: "GPU GDRIVE_DIR" }));
    try { assert.deepEqual(folders(home), [path.join(home, "Old")]); } finally { fs.rmSync(home, { recursive: true, force: true }); }
    ({ r, home } = run("<home>/Old", false, config("")));
    try { assert.deepEqual(folders(home), [path.join(home, "Old")]); } finally { fs.rmSync(home, { recursive: true, force: true }); }
});

test("cloud_drive: ~/ is the home folder, not a folder called ~ (audit 12 D1#3)", () => {
    const { r, home } = run("~/GD thử", false);
    try {
        assert.match(r.stdout, /rc=0/, r.stdout + r.stderr);
        assert.deepEqual(folders(home), [path.join(home, "GD thử")]);
        assert.ok(fs.existsSync(path.join(home, "GD thử")));
        assert.ok(!fs.existsSync("~"));
    } finally { fs.rmSync(home, { recursive: true, force: true }); }
});

test("cloud_drive: a shell whose drive program is named sell-drive (no sell-onedrive beside it) still gets the folder set", () => {
    const { r, home } = run("<home>/Mây/G", false, null, 'mv "$HOME/.local/bin/sell-onedrive" "$HOME/.local/bin/sell-drive"');
    try {
        assert.match(r.stdout, /rc=0/, r.stdout + r.stderr);
        assert.equal(fs.readFileSync(path.join(home, "folder-calls"), "utf8").trim(), path.join(home, "Mây/G"));
    } finally { fs.rmSync(home, { recursive: true, force: true }); }
});
