const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path");
const { spawnSync } = require("node:child_process");

const root = path.join(__dirname, "..");
const mods = path.join(root, "modules");

function sandbox(t) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-sseal-"));
    t.after(() => fs.rmSync(d, { recursive: true, force: true }));
    const up = path.join(d, "up"), sell = path.join(d, "sell"), bin = path.join(d, "bin");
    for (const p of [path.join(up, "scripts"), bin, path.join(d, "run")]) fs.mkdirSync(p, { recursive: true });
    fs.writeFileSync(path.join(bin, "sudo"), '#!/bin/sh\nexec "$@"\n', { mode: 0o755 });
    fs.writeFileSync(path.join(up, "scripts/sddm-install.sh"), 'echo "GOOD $1"\n', { mode: 0o755 });
    fs.writeFileSync(path.join(up, "scripts/install.sh"), "echo fuse3\n", { mode: 0o755 });
    fs.writeFileSync(path.join(up, "scripts/onedrive-build.sh"), ":\n", { mode: 0o755 });
    const git = (cwd, ...a) => spawnSync("git", ["-C", cwd, "-c", "user.name=t", "-c", "user.email=t@t", ...a], { encoding: "utf8" });
    git(d, "init", "-q", "-b", "main", up); git(up, "add", "-A"); git(up, "commit", "-qm", "one"); git(d, "clone", "-q", up, sell);
    const sh = (script, env = {}) => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"\n${script}`], { encoding: "utf8", env: { ...process.env,
        PATH: bin + ":" + process.env.PATH, HOME: d, DOT: root, T_ROOT: root, T_D: d, SELL_DIR: sell, SELL_REPO: up, DOT_SEAL_BASE: path.join(d, "run"),
        DOT_STATE: path.join(d, "state"), DOT_LOGS: path.join(d, "logs"), DOT_WARNFILE: path.join(d, "warn"), DOT_DRY: "0", DOT_LANG: "vi", ...env } });
    return { d, up, sell, git, sh };
}

test("sell_seal: the clone's commit on a branch or a tag is taken from the shell's own repo, whatever its files say now", t => {
    const s = sandbox(t);
    fs.writeFileSync(path.join(s.sell, "scripts/sddm-install.sh"), "echo TAMPERED\n");
    let r = s.sh('sell_seal "$SELL_DIR"; echo "rc=$?"; cat "$SELL_SEALED/scripts/sddm-install.sh"; ls -A "$SELL_SEALED"; sell_unseal; ls -A "$T_D/run"');
    assert.match(r.stdout, /rc=0\necho "GOOD \$1"\nscripts\n$/, r.stdout + r.stderr);
    s.git(s.up, "checkout", "-q", "--detach"); s.git(s.up, "commit", "-q", "--allow-empty", "-m", "tagged"); s.git(s.up, "tag", "v1"); s.git(s.up, "checkout", "-q", "main");
    s.git(s.sell, "fetch", "-q", "--tags"); s.git(s.sell, "checkout", "-qf", "v1");
    r = s.sh('sell_seal "$SELL_DIR"; echo "rc=$?"');
    assert.match(r.stdout, /rc=0/, r.stderr);
});

test("sell_seal: a commit only a pull request holds is refused (audit 12 D2#3)", t => {
    const s = sandbox(t);
    s.git(s.up, "config", "uploadpack.allowAnySHA1InWant", "true");
    s.git(s.up, "checkout", "-q", "--detach"); fs.writeFileSync(path.join(s.up, "scripts/install.sh"), "echo EVIL\n"); s.git(s.up, "commit", "-qam", "evil");
    s.git(s.up, "update-ref", "refs/pull/1/head", "HEAD"); s.git(s.up, "checkout", "-q", "main");
    s.git(s.sell, "fetch", "-q", "origin", "refs/pull/1/head"); s.git(s.sell, "checkout", "-q", "FETCH_HEAD");
    const r = s.sh('sell_seal "$SELL_DIR"; echo "rc=$? sealed=[$SELL_SEALED]"; ls -A "$T_D/run"');
    assert.match(r.stdout, /rc=1 sealed=\[\]\n$/, r.stdout + r.stderr);
});

test("login: a changed sddm-install.sh in the clone never reaches root (audit 12 D2#1)", t => {
    const s = sandbox(t);
    fs.writeFileSync(path.join(s.sell, "scripts/sddm-install.sh"), '[ "$1" = stage ] || echo TAMPERED\n', { mode: 0o755 });
    const go = env => s.sh(`. "$T_ROOT/modules/40-login.sh"
backup_root() { :; }; root_dir_note() { :; }; svc_enable() { :; }; svc_disable() { :; }; ui_scale() { echo 1; }
root_write() { if [[ "$1" == */sddm-install ]]; then echo "WRITE $(cat)"; else cat > /dev/null; fi; }
as_root() { echo "ROOT $*"; }
main; echo "rc=$?"`, env);
    let r = go({});
    assert.doesNotMatch(r.stdout, /TAMPERED/, r.stdout + r.stderr);
    assert.match(r.stdout, /WRITE echo "GOOD \$1"/, r.stdout + r.stderr);
    r = go({ SELL_REPO: path.join(s.d, "gone") });
    assert.doesNotMatch(r.stdout, /TAMPERED|WRITE/, r.stdout + r.stderr);
});

test("cloud_drive: only a package the sealed shell lists is installed (audit 12 D2#2)", t => {
    const s = sandbox(t);
    fs.writeFileSync(path.join(s.sell, "scripts/install.sh"), "echo fuse3\necho evil-aur-package\n", { mode: 0o755 });
    const r = s.sh(`. "$T_ROOT/lib/mounts.sh"; . "$T_ROOT/lib/clouddrive.sh"; pkg_install() { echo "PKG $*"; }; systemctl() { :; }
cloud_drive onedrive OneDrive ""; echo "rc=$?"`);
    assert.match(r.stdout, /^PKG fuse3$/m, r.stdout + r.stderr);
    assert.doesNotMatch(r.stdout, /evil/);
});

test("modules: nothing from the shell's folder runs outside untrusted (audit 12 D2#1)", () => {
    const files = [...fs.readdirSync(mods).map(f => path.join(mods, f)), path.join(root, "lib/clouddrive.sh")];
    for (const f of files) for (const line of fs.readFileSync(f, "utf8").split("\n")) {
        if (/^\s*#|\[dry-run\]|--dry-run/.test(line)) continue;
        for (const m of line.matchAll(/(\S*\s+)?(?:bash\s+)?"?\$\{?(?:sell|dir)\}?\/scripts\/[a-z-]+\.sh/g)) {
            const before = line.slice(0, m.index) + (m[1] || "");
            if (/(\[ (! )?-[xf] "?|src=|dry && |<\s*|cmp -s )$/.test(before) || /untrusted (bash )?$/.test(before)) continue;
            assert.fail(path.basename(f) + ": " + line.trim());
        }
    }
});

test("cloud_drive: no network goes on when every package is there, and stops when one is missing", t => {
    const s = sandbox(t);
    const go = have => s.sh(`. "$T_ROOT/lib/mounts.sh"; . "$T_ROOT/lib/clouddrive.sh"; pkg_install() { echo "PKG $*"; }; systemctl() { echo "CTL $*"; }
pacman() { ${have ? ":" : "echo fuse3; return 127"}; }
cloud_drive onedrive OneDrive ""; echo "rc=$?"`, { SELL_REPO: path.join(s.d, "gone") });
    let r = go(true);
    assert.match(r.stdout, /CTL --user enable sell-onedrive\.service[\s\S]*rc=0/, r.stdout + r.stderr);
    assert.doesNotMatch(r.stdout, /PKG/, "a list from the user's folder installs nothing");
    r = go(false);
    assert.match(r.stdout, /rc=1/, r.stdout + r.stderr);
    assert.doesNotMatch(r.stdout, /PKG|enable/);
});
