// OneDrive: the install leaves a profile OneDriveGUI lists (only the sign-in is left to do)
const test = require("node:test");
const assert = require("node:assert");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { spawnSync } = require("node:child_process");
const { asUser } = require("./lib/asuser.js");

const root = path.join(__dirname, "..");
const script = path.join(root, "scripts/onedrive-profile.sh");

function run(home, env = {}) {
    const r = spawnSync("bash", [script], { encoding: "utf8",
        env: { PATH: process.env.PATH, HOME: home, DOT_DRY: "0", ONEDRIVE_SYNC_DIR: home + "/OD", ONEDRIVE_SYNC_FOLDERS: "Documents;Pictures/Phone", ...env } });
    assert.equal(r.status, 0, r.stdout + r.stderr);
    return r.stdout;
}
const read = (home, p) => fs.readFileSync(path.join(home, p), "utf8");

test("onedrive-profile: client config + sync_list + a OneDriveGUI profile pointing at it", () => {
    const h = fs.mkdtempSync(path.join(os.tmpdir(), "hd-od-"));
    try {
        run(h);
        assert.match(read(h, ".config/onedrive/config"), new RegExp(`^sync_dir = "${h}/OD"$`, "m"));
        assert.equal(read(h, ".config/onedrive/sync_list"), "Documents\nPictures/Phone\n");
        const prof = read(h, ".config/onedrive-gui/profiles");
        assert.match(prof, /^\[OneDrive\]$/m);
        assert.match(prof, new RegExp(`^config_file = ${h}/.config/onedrive/config$`, "m"));
        // not signed in yet: no sync at login (it would only fail); signing in from the GUI works
        assert.match(prof, /^auto_sync = False$/m);
    } finally { fs.rmSync(h, { recursive: true }); }
});

test("onedrive-profile: run again keeps one profile, keeps the person's other profiles, auto-sync once signed in", () => {
    const h = fs.mkdtempSync(path.join(os.tmpdir(), "hd-od-"));
    try {
        fs.mkdirSync(path.join(h, ".config/onedrive-gui"), { recursive: true });
        fs.writeFileSync(path.join(h, ".config/onedrive-gui/profiles"), "[work@x.com]\nconfig_file = /elsewhere/config\nauto_sync = True\n\n");
        run(h);
        fs.writeFileSync(path.join(h, ".config/onedrive/refresh_token"), "t");
        run(h);
        const prof = read(h, ".config/onedrive-gui/profiles");
        assert.equal((prof.match(/\.config\/onedrive\/config$/gm) || []).length, 1, prof);
        assert.match(prof, /^\[work@x\.com\]\nconfig_file = \/elsewhere\/config/m);
        assert.match(prof, /\[OneDrive\][^[]*auto_sync = True/);
    } finally { fs.rmSync(h, { recursive: true }); }
});

test("onedrive-profile: dry-run writes nothing", () => {
    const h = fs.mkdtempSync(path.join(os.tmpdir(), "hd-od-"));
    try {
        const out = run(h, { DOT_DRY: "1" });
        assert.match(out, /\[dry-run\]/);
        assert.ok(!fs.existsSync(path.join(h, ".config/onedrive")));
    } finally { fs.rmSync(h, { recursive: true }); }
});

test("module 76 and scripts/onedrive.sh both set up the profile through onedrive-profile.sh", () => {
    assert.match(fs.readFileSync(path.join(root, "modules/76-onedrive.sh"), "utf8"), /onedrive-profile\.sh/);
    const od = fs.readFileSync(path.join(root, "scripts/onedrive.sh"), "utf8");
    assert.match(od, /onedrive-profile\.sh/);
    assert.doesNotMatch(od, /Import existing profile/);
});

// scripts/onedrive.sh --mount-only with fake rclone/systemctl: the generated rclone unit
function mountOnly(picks) {
    const h = fs.mkdtempSync(path.join(os.tmpdir(), "hd-odm-"));
    const bin = path.join(h, "bin"); fs.mkdirSync(bin);
    const fake = (n, body) => fs.writeFileSync(path.join(bin, n), "#!/bin/sh\n" + body + "\n", { mode: 0o755 });
    fake("onedrive", "exit 0"); fake("systemctl", "exit 0"); fake("findmnt", "echo /");
    fake("rclone", `[ "$1 $2" = "config file" ] && { echo "${h}/rclone.conf"; exit 0; }; exit 0`);
    fs.writeFileSync(path.join(h, "rclone.conf"), "[onedrive]\ntype = onedrive\ntoken = {}\ndrive_id = D1\n");
    fs.mkdirSync(path.join(h, ".local/state/hoangducdt-dot"), { recursive: true });
    fs.writeFileSync(path.join(h, ".local/state/hoangducdt-dot/options.env"), picks);
    const r = spawnSync("bash", [path.join(root, "scripts/onedrive.sh"), "--mount-only"], { encoding: "utf8",
        env: { PATH: bin + ":" + process.env.PATH, HOME: h } });
    const unitP = path.join(h, ".config/systemd/user/rclone-onedrive.service");
    const unit = fs.existsSync(unitP) ? fs.readFileSync(unitP, "utf8") : null;
    fs.rmSync(h, { recursive: true });
    return { r, unit };
}

test("onedrive.sh: '%' in a path is escaped for systemd (%%) in the unit (R2#14)", asUser, () => {
    const { r, unit } = mountOnly('ONEDRIVE_MOUNT="/tmp/x/One%hDrive"\nONEDRIVE_CACHE="/tmp/x/c"\nONEDRIVE_CACHE_MAX="20G"\n');
    assert.equal(r.status, 0, r.stdout + r.stderr);
    assert.match(unit, /rclone mount onedrive: "\/tmp\/x\/One%%hDrive"/);
    assert.match(unit, /fusermount3 -uz "\/tmp\/x\/One%%hDrive"/);
    assert.doesNotMatch(unit, /One%hDrive/);
});

test("onedrive.sh: a newline / double quote in a path or a bad ONEDRIVE_CACHE_MAX writes no unit (R2#14)", asUser, () => {
    for (const picks of ['ONEDRIVE_MOUNT="/tmp/x/a\nExecStartPre=/bin/evil"\n', 'ONEDRIVE_CACHE="/tmp/x/a\\" --evil \\"b"\n',
                         'ONEDRIVE_CACHE_MAX="20G --rc"\n', 'ONEDRIVE_CACHE_MAX="lots"\n']) {
        const { r, unit } = mountOnly(picks);
        assert.notEqual(r.status, 0, picks);
        assert.equal(unit, null, picks);
    }
    assert.equal(mountOnly('ONEDRIVE_CACHE_MAX="512M"\nONEDRIVE_MOUNT="/tmp/x/m"\nONEDRIVE_CACHE="/tmp/x/c"\n').r.status, 0);
});

test("onedrive.sh: rclone.conf (holds the token) is backed up before it is rewritten, and replaced whole (never half-written), still 0600 (audit 3 R1#17)", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-rc-"));
    try {
        const bin = path.join(d, "bin"), conf = path.join(d, "rclone.conf"); fs.mkdirSync(bin);
        fs.writeFileSync(conf, "[other]\ntype = s3\n\n[onedrive]\ntype = onedrive\ntoken = {\"x\":1}\ndrive_id = OLD\n", { mode: 0o600 });
        const fake = (n, b) => fs.writeFileSync(path.join(bin, n), "#!/bin/sh\n" + b + "\n", { mode: 0o755 });
        fake("rclone", `case "$1" in config) echo "${conf}" ;; lsd) exit 1 ;; esac`);
        fake("onedrive", "exit 0");
        const r = spawnSync("bash", [path.join(root, "scripts/onedrive.sh"), "--mount-only"], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, ONEDRIVE_DRIVE_ID: "NEWID", ONEDRIVE_SYNC_DIR: d, DOT_LANG: "vi" } });
        assert.match(fs.readFileSync(conf, "utf8"), /drive_id = NEWID/, r.stdout + r.stderr);
        const baks = fs.readdirSync(d).filter(f => f.startsWith("rclone.conf.bak"));
        assert.equal(baks.length, 1, "a backup");
        assert.match(fs.readFileSync(path.join(d, baks[0]), "utf8"), /drive_id = OLD/);
        assert.equal(fs.statSync(conf).mode & 0o777, 0o600);
        assert.equal(fs.statSync(path.join(d, baks[0])).mode & 0o777, 0o600);
        assert.deepEqual(fs.readdirSync(d).filter(f => /\.tmp|\.new/.test(f)), []);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// ONEDRIVE_DRIVE_ID empty (the default): the drive is the account's own (Graph /me/drive, with
// rclone's token; a new sign-in when that token is out of date) — never an empty drive_id, which
// rclone refuses ("unable to get drive_id and drive_type"); one already set is kept
function findDrive(conf, { graph = '{"id":"ABC123","driveType":"business"}', env = {} } = {}) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-odd-"));
    try {
        const bin = path.join(d, "bin"), cp = path.join(d, "rclone.conf"), calls = path.join(d, "calls"); fs.mkdirSync(bin);
        fs.writeFileSync(cp, conf, { mode: 0o600 });
        fs.writeFileSync(path.join(d, "me-drive.json"), graph);
        const soon = new Date(Date.now() + 3600e3).toISOString().replace("Z", "123+00:00");
        const fake = (n, b) => fs.writeFileSync(path.join(bin, n), "#!/bin/sh\n" + b + "\n", { mode: 0o755 });
        fake("rclone", `echo "rclone $*" >> "${calls}"; case "$1" in config) echo "${cp}" ;; authorize) echo 'Paste:'; echo '{"access_token":"NEW","expiry":"${soon}"}' ;; esac; exit 0`);
        fake("onedrive", "exit 0"); fake("systemctl", "exit 0");
        const r = spawnSync("bash", [path.join(root, "scripts/onedrive.sh"), "--mount-only"], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, ONEDRIVE_DRIVE_ID: "", ONEDRIVE_SYNC_DIR: d, ONEDRIVE_MOUNT: d + "/m", ONEDRIVE_CACHE: d + "/c", ONEDRIVE_GRAPH: "file://" + path.join(d, "me-drive.json"), DOT_LANG: "vi", ...env } });
        return { r, conf: fs.readFileSync(cp, "utf8"), calls: fs.existsSync(calls) ? fs.readFileSync(calls, "utf8") : "" };
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
}
const fresh = () => new Date(Date.now() + 3600e3).toISOString().replace("Z", "456789+00:00");

test("onedrive.sh: ONEDRIVE_DRIVE_ID empty → the account's own drive (id and type from Graph), never an empty drive_id", asUser, () => {
    const { r, conf, calls } = findDrive(`[onedrive]\ntype = onedrive\ntoken = {"access_token":"T","expiry":"${fresh()}"}\n`);
    assert.equal(r.status, 0, r.stdout + r.stderr);
    assert.match(conf, /^drive_id = ABC123$/m);
    assert.match(conf, /^drive_type = business$/m);
    assert.doesNotMatch(conf, /^drive_id = $/m);
    assert.doesNotMatch(calls, /authorize/, "a valid token: no new sign-in");
});

test("onedrive.sh: the token out of date → signed in again, the new token kept, then the drive found", asUser, () => {
    const { r, conf, calls } = findDrive('[onedrive]\ntype = onedrive\ntoken = {"access_token":"OLD","expiry":"2020-01-01T00:00:00.1+00:00"}\ndrive_id = \ndrive_type = personal\n');
    assert.equal(r.status, 0, r.stdout + r.stderr);
    assert.match(calls, /rclone authorize onedrive/);
    assert.match(conf, /^token = \{"access_token":"NEW"/m);
    assert.match(conf, /^drive_id = ABC123$/m);
    assert.equal((conf.match(/^drive_id/gm) || []).length, 1, conf);
});

test("onedrive.sh: ONEDRIVE_DRIVE_ID empty keeps a drive_id already set; Graph unreachable → stops, drive_id never emptied", asUser, () => {
    const keep = findDrive('[onedrive]\ntype = onedrive\ntoken = {"access_token":"T","expiry":"2020-01-01T00:00:00+00:00"}\ndrive_id = KEEP\ndrive_type = personal\n');
    assert.equal(keep.r.status, 0, keep.r.stdout + keep.r.stderr);
    assert.match(keep.conf, /^drive_id = KEEP$/m);
    assert.doesNotMatch(keep.calls, /authorize/);
    const bad = findDrive(`[onedrive]\ntype = onedrive\ntoken = {"access_token":"T","expiry":"${fresh()}"}\n`, { env: { ONEDRIVE_GRAPH: "file:///nonexistent/x" } });
    assert.notEqual(bad.r.status, 0);
    assert.doesNotMatch(bad.conf, /^drive_id/m);
});

// OneDriveGUI's own defaults keep its debug log on (show_debug / save_debug, debug_level DEBUG): the
// client runs -v and ~60 MB of log per sync cycle go to /tmp (tmpfs: RAM), with a CPU core busy for
// ~30 s every ~5 min (audit 5 R5#2). Turned off where start_minimized is forced: by the profile script
// (install, scripts/onedrive.sh) and before each start at login (the GUI writes its settings back on exit)
test("onedrive-profile: OneDriveGUI's debug log off (show_debug / save_debug False, debug_level INFO), start minimised; the login line does the same (audit 5 R5#2)", () => {
    const h = fs.mkdtempSync(path.join(os.tmpdir(), "hd-od-"));
    try {
        const gs = path.join(h, ".config/onedrive-gui/gui_settings");
        fs.mkdirSync(path.dirname(gs), { recursive: true });
        fs.writeFileSync(gs, "[SETTINGS]\nstart_minimized = False\nshow_debug = True\nsave_debug = True\nlog_max_file_size = 20\ndebug_level = DEBUG\nclient_bin_path = onedrive\n");
        run(h);
        const s = read(h, ".config/onedrive-gui/gui_settings");
        assert.match(s, /^start_minimized = True$/m);
        assert.match(s, /^show_debug = False$/m);
        assert.match(s, /^save_debug = False$/m);
        assert.match(s, /^debug_level = INFO$/m);
        assert.match(s, /^client_bin_path = onedrive$/m, "the rest kept");
        // the line niri runs at login, before OneDriveGUI starts
        const mod = fs.readFileSync(path.join(root, "modules/76-onedrive.sh"), "utf8");
        const line = (mod.match(/autostart_add onedrivegui "([^"]*)"/) || [])[1];
        assert.ok(line, "the autostart line");
        fs.writeFileSync(gs, "[SETTINGS]\nstart_minimized = False\nshow_debug = True\nsave_debug = True\ndebug_level = DEBUG\n");
        // (signed in: the line starts OneDriveGUI only then — audit 10 R4#1)
        fs.mkdirSync(path.join(h, ".config/onedrive"), { recursive: true }); fs.writeFileSync(path.join(h, ".config/onedrive/refresh_token"), "x");
        const r = spawnSync("sh", ["-c", line.replace(/exec onedrivegui$/, "true")], { encoding: "utf8", env: { PATH: process.env.PATH, HOME: h } });
        assert.equal(r.status, 0, r.stderr);
        assert.equal(fs.readFileSync(gs, "utf8"), "[SETTINGS]\nstart_minimized = True\nshow_debug = False\nsave_debug = False\ndebug_level = INFO\n");
    } finally { fs.rmSync(h, { recursive: true }); }
});
