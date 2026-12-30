const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path");
const { spawnSync } = require("node:child_process");
const { asUser } = require("./lib/asuser.js");
const root = path.join(__dirname, "..");
process.env.T_ROOT = root;

function sandbox(files) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-lh-"));
    const dot = path.join(d, "dot"), home = path.join(d, "home");
    fs.mkdirSync(path.join(dot, "lib"), { recursive: true }); fs.mkdirSync(path.join(dot, "scripts")); fs.mkdirSync(home);
    for (const f of ["lib/common.sh", "config.env", "scripts/restore.sh"]) fs.copyFileSync(path.join(root, f), path.join(dot, f));
    if (fs.existsSync(path.join(root, "lib/i18n.sh"))) fs.copyFileSync(path.join(root, "lib/i18n.sh"), path.join(dot, "lib/i18n.sh"));
    for (const [rel, text] of Object.entries(files)) {
        fs.mkdirSync(path.dirname(path.join(dot, "home", rel)), { recursive: true });
        fs.writeFileSync(path.join(dot, "home", rel), text);
    }
    const env = { ...process.env, DOT: dot, HOME: home, DOT_DRY: "0", DOT_WARNFILE: path.join(d, "warn"), BACKUP: path.join(home, ".dotfiles-backup/20260101-000000") };
    const link = () => spawnSync("bash", ["-c", '. "$DOT/lib/common.sh"; link_home'], { encoding: "utf8", env });
    return { d, dot, home, env, link };
}

test("link_home: a file it cannot link is a warning of the run (R1#3)", asUser, () => {
    const s = sandbox({ ".config/app/x.conf": "a=1\n", ".config/ok.conf": "b=2\n" });
    try {
        const locked = path.join(s.home, ".config/app");
        fs.mkdirSync(locked, { recursive: true }); fs.chmodSync(locked, 0o555);
        const r = s.link();
        fs.chmodSync(locked, 0o755);
        assert.equal(r.status, 0, r.stderr);
        const warn = fs.existsSync(s.env.DOT_WARNFILE) ? fs.readFileSync(s.env.DOT_WARNFILE, "utf8") : "";
        assert.match(warn, /\.config\/app\/x\.conf/, "the failed file is reported");
        assert.ok(fs.lstatSync(path.join(s.home, ".config/ok.conf")).isSymbolicLink(), "the others still linked");
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("link_home: a rendered *.tmpl is in the manifest; restore removes it and brings the old file back (R1#4)", () => {
    const s = sandbox({ ".config/t.conf.tmpl": "home=@HOME@\n" });
    try {
        const dst = path.join(s.home, ".config/t.conf");
        fs.mkdirSync(path.dirname(dst), { recursive: true }); fs.writeFileSync(dst, "old\n");
        const r = s.link();
        assert.equal(r.status, 0, r.stderr);
        assert.equal(fs.readFileSync(dst, "utf8"), "home=" + s.home + "\n");
        const man = fs.readFileSync(path.join(s.env.BACKUP, "manifest.tsv"), "utf8");
        assert.match(man, new RegExp("^render\\t" + dst.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "\\t", "m"));
        const x = spawnSync("bash", [path.join(s.dot, "scripts/restore.sh"), "20260101-000000"], { encoding: "utf8", env: s.env });
        assert.equal(x.status, 0, x.stdout + x.stderr);
        assert.equal(fs.readFileSync(dst, "utf8"), "old\n", "the file from before the run is back");
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("link_home: a *.tmpl already rendered the same is not rendered again, not in the next run's manifest (5.1)", () => {
    const s = sandbox({ ".config/t.conf.tmpl": "home=@HOME@\n" });
    try {
        const dst = path.join(s.home, ".config/t.conf");
        assert.equal(s.link().status, 0);
        const second = { ...s.env, BACKUP: path.join(s.home, ".dotfiles-backup/20260102-000000") };
        const r = spawnSync("bash", ["-c", '. "$DOT/lib/common.sh"; link_home'], { encoding: "utf8", env: second });
        assert.equal(r.status, 0, r.stderr);
        assert.equal(fs.existsSync(path.join(second.BACKUP, "manifest.tsv")), false, "nothing changed, nothing listed");
        const x = spawnSync("bash", [path.join(s.dot, "scripts/restore.sh"), "20260102-000000"], { encoding: "utf8", env: second });
        assert.notEqual(x.status, 0);
        assert.equal(fs.readFileSync(dst, "utf8"), "home=" + s.home + "\n");
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("restore.sh from --update's rollback (DOT_ROLLBACK): no 'reboot to apply' line at the end (5.1)", () => {
    const s = sandbox({ ".config/t.conf.tmpl": "home=@HOME@\n" });
    try {
        assert.equal(s.link().status, 0);
        const x = spawnSync("bash", [path.join(s.dot, "scripts/restore.sh"), "20260101-000000"], { encoding: "utf8", env: { ...s.env, DOT_ROLLBACK: "1" } });
        assert.equal(x.status, 0, x.stdout + x.stderr);
        assert.doesNotMatch(x.stdout, /daemon-reload/);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("link_home: a copied file whose repo version changed since it was placed is reported once (R1#11)", () => {
    const s = sandbox({ ".config/app/app.conf": "a=1\n" });
    try {
        fs.writeFileSync(path.join(s.dot, "home.copy"), ".config/app/app.conf\n");
        s.env.DOT_STATE = path.join(s.d, "state");
        assert.equal(s.link().status, 0);
        const dst = path.join(s.home, ".config/app/app.conf");
        fs.writeFileSync(dst, "a=1\nmine=1\n");
        assert.doesNotMatch(s.link().stdout, /app\.conf/, "nothing new in the repo: nothing to say");
        fs.writeFileSync(path.join(s.dot, "home/.config/app/app.conf"), "a=2\n");
        const r = s.link();
        assert.match(r.stdout, /\.config\/app\/app\.conf[\s\S]*diff -u/, r.stdout + r.stderr);
        assert.equal(fs.readFileSync(dst, "utf8"), "a=1\nmine=1\n", "the user's file is kept");
        assert.doesNotMatch(s.link().stdout, /app\.conf/, "said once");
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("link_home: a copied file the user never changed follows the repo's new version; a changed one, or one from before the record, is kept (D1)", () => {
    const s = sandbox({ ".config/mimeapps.list": "png=gimp\n", ".config/app/b.conf": "b=1\n" });
    try {
        fs.writeFileSync(path.join(s.dot, "home.copy"), ".config/mimeapps.list\n.config/app/b.conf\n");
        s.env.DOT_STATE = path.join(s.d, "state");
        assert.equal(s.link().status, 0);
        const mime = path.join(s.home, ".config/mimeapps.list"), b = path.join(s.home, ".config/app/b.conf");
        fs.writeFileSync(b, "b=1\nmine=1\n");
        fs.writeFileSync(path.join(s.dot, "home/.config/mimeapps.list"), "png=sell-view\n");
        fs.writeFileSync(path.join(s.dot, "home/.config/app/b.conf"), "b=2\n");
        let r = s.link();
        assert.equal(r.status, 0, r.stderr);
        assert.equal(fs.readFileSync(mime, "utf8"), "png=sell-view\n", "untouched since placed: updated");
        assert.match(r.stdout, /mimeapps\.list/, "the update is said");
        assert.equal(fs.readFileSync(b, "utf8"), "b=1\nmine=1\n", "changed by the user: kept");
        fs.rmSync(path.join(s.d, "state/copied"), { recursive: true, force: true });
        fs.writeFileSync(path.join(s.dot, "home/.config/mimeapps.list"), "png=other\n");
        r = s.link();
        assert.equal(fs.readFileSync(mime, "utf8"), "png=sell-view\n", "no record of what was placed: not proven untouched, kept");
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("link_home twice with the repo's whole home/ tree: the second run changes nothing — no manifest, no backup (5.5 A7)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-idem-"));
    try {
        const home = path.join(d, "home"); fs.mkdirSync(home);
        const env = b => ({ ...process.env, DOT: root, HOME: home, XDG_STATE_HOME: path.join(home, ".local/state"), DOT_DRY: "0", DOT_WARNFILE: path.join(d, "warn"), BACKUP: path.join(home, ".dotfiles-backup", b) });
        const run = b => spawnSync("bash", ["-c", '. "$DOT/lib/common.sh"; link_home'], { encoding: "utf8", env: env(b) });
        let r = run("20260101-000000");
        assert.equal(r.status, 0, r.stderr);
        assert.ok(fs.existsSync(path.join(home, ".dotfiles-backup/20260101-000000/manifest.tsv")), "the first run placed files");
        r = run("20260102-000000");
        assert.equal(r.status, 0, r.stderr);
        const m2 = path.join(home, ".dotfiles-backup/20260102-000000/manifest.tsv");
        assert.equal(fs.existsSync(m2) ? fs.readFileSync(m2, "utf8") : "", "", "the second run changed nothing");
        assert.ok(!fs.existsSync(path.join(d, "warn")) || fs.readFileSync(path.join(d, "warn"), "utf8") === "");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("Claude Code settings: the file before the merge is kept and put back by --restore; written whole; a symlink stays one", () => {
    const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
    const root = path.join(__dirname, "..");
    const h = fs.mkdtempSync(path.join(os.tmpdir(), "hd-cs-"));
    try {
        const real = path.join(h, "dotfiles/claude-settings.json"), dst = path.join(h, ".claude/settings.json");
        fs.mkdirSync(path.dirname(real), { recursive: true }); fs.mkdirSync(path.dirname(dst), { recursive: true });
        fs.writeFileSync(real, '{"mine": 1}\n'); fs.symlinkSync(real, dst);
        const B = path.join(h, ".dotfiles-backup/20991231-235959");
        const run = () => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/30-home.sh"; claude_settings`], { encoding: "utf8", env: { ...process.env, HOME: h, BACKUP: B, DOT_DRY: "0" } });
        let r = run(); r = run();
        assert.equal(r.status, 0, r.stderr);
        assert.ok(fs.lstatSync(dst).isSymbolicLink(), "still a link");
        const merged = JSON.parse(fs.readFileSync(real, "utf8"));
        assert.equal(merged.mine, 1);
        assert.ok(Object.keys(merged).length > 1, "seed merged in");
        assert.equal((fs.readFileSync(path.join(B, "manifest.tsv"), "utf8").match(/^merged\t/gm) || []).length, 1, "noted once");
        assert.equal(fs.readdirSync(path.dirname(real)).filter(f => f.includes(".tmp")).length, 0);
        const rr = spawnSync("bash", [path.join(root, "scripts/restore.sh"), "20991231-235959"], { encoding: "utf8", env: { ...process.env, HOME: h } });
        assert.equal(fs.readFileSync(real, "utf8"), '{"mine": 1}\n', rr.stdout + rr.stderr);
        assert.ok(fs.lstatSync(dst).isSymbolicLink());
    } finally { fs.rmSync(h, { recursive: true, force: true }); }
});

test("Claude Code settings: no jq → a warning, not silence; jq is a core package (audit 7)", () => {
    const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
    const root = path.join(__dirname, "..");
    const h = fs.mkdtempSync(path.join(os.tmpdir(), "hd-csj-"));
    try {
        const bin = path.join(h, "bin"); fs.mkdirSync(bin);
        for (const n of ["bash", "sed", "awk", "cat", "mkdir", "printf", "dirname", "readlink", "env"]) {
            const p = spawnSync("bash", ["-c", "command -v " + n], { encoding: "utf8" }).stdout.trim();
            if (p.startsWith("/")) fs.symlinkSync(p, path.join(bin, n));
        }
        const warn = path.join(h, "warn");
        const r = spawnSync(path.join(bin, "bash"), ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/30-home.sh"; claude_settings; echo "rc=$?"`],
            { encoding: "utf8", env: { HOME: h, PATH: bin, T_ROOT: root, DOT: root, DOT_DRY: "0", DOT_WARNFILE: warn, BACKUP: path.join(h, "B") } });
        assert.match(r.stdout, /rc=0/, r.stderr);
        assert.match(fs.existsSync(warn) ? fs.readFileSync(warn, "utf8") : "", /jq/, r.stderr);
    } finally { fs.rmSync(h, { recursive: true, force: true }); }
    assert.match(fs.readFileSync(path.join(root, "packages/core.txt"), "utf8"), /^jq$/m);
});
