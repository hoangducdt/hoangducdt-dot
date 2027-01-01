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

function loginSandbox(t, { check = "", fail = "", on = 0 } = {}) {
    const s = sandbox(t), w = (n, b) => fs.writeFileSync(path.join(s.up, "scripts", n), b, { mode: 0o755 });
    w("install.sh", '[ "$2" = login ] && printf "go\\njq\\n"; echo "INSTALLER ${SELL_LOGIN_SCREEN:-}" >&2\n');
    w("login-ctl.sh", `[ "$1" = status ] && echo "on=$(cat "$T_D/on" 2>/dev/null || echo ${on})"\n`);
    w("login-setup.sh", `case "$1" in --check) echo "${check}"; exit ;; esac\necho "SETUP[$1]"; ${fail ? `echo "${fail}" >&2; exit 1` : 'echo 1 > "$T_D/on"'}\n`);
    s.git(s.up, "add", "-A"); s.git(s.up, "commit", "-qm", "login"); s.git(s.sell, "pull", "-q");
    for (const f of ["login-setup.sh", "login-ctl.sh", "install.sh"]) fs.writeFileSync(path.join(s.sell, "scripts", f), "echo TAMPERED\n", { mode: 0o755 });
    s.login = (env = {}) => s.sh(`. "$T_ROOT/modules/40-login.sh"
pkg_install() { echo "PKG $*"; }; svc_enable() { echo "SVC $*"; }
main; echo "rc=$?"; ls -A "$T_D/run"`, { LOGIN_CTL: path.join(s.d, "ctl"), BACKUP: path.join(s.d, "backup"), DOT_ROOT_LEDGER: path.join(s.d, "ledger"), ...env });
    s.notes = () => { try { return fs.readFileSync(path.join(s.d, "backup/manifest.tsv"), "utf8"); } catch { return ""; } };
    return s;
}

test("login: packages, the helper and the sign-in screen come from the sealed shell, never from the clone (audit 12 D2#1)", t => {
    const s = loginSandbox(t), r = s.login();
    assert.match(r.stdout, /PKG go jq\nSVC getty@tty1\.service\nSETUP\[\]\nrc=0\n$/, r.stdout + r.stderr);
    assert.doesNotMatch(r.stdout + r.stderr, /TAMPERED/);
    assert.doesNotMatch(fs.readFileSync(path.join(s.d, "ctl"), "utf8"), /TAMPERED/);
    assert.match(s.notes(), /^login\tscreen\tnew$/m, "--restore can turn it off");
    assert.match(fs.readFileSync(path.join(s.d, "ledger", "backup.sums"), "utf8"), /^login\tnew\tscreen$/m);
});

test("login: on already — run again, nothing new to restore", t => {
    const s = loginSandbox(t, { on: 1 }), r = s.login();
    assert.match(r.stdout, /rc=0/, r.stdout + r.stderr);
    assert.doesNotMatch(s.notes(), /^login/m);
});

test("login: a failed build is a failed part, says why and how to run it again; nothing is noted", t => {
    const s = loginSandbox(t, { fail: "login-setup: missing go" }), r = s.login();
    assert.match(r.stdout, /rc=1\n$/, r.stdout + r.stderr);
    assert.match(r.stderr, /login-setup: missing go[\s\S]*--repair login/);
    assert.doesNotMatch(s.notes(), /^login/m);
});

test("login: the shell cannot be fetched from its own repo — failed, nothing of the clone runs", t => {
    const s = loginSandbox(t), r = s.login({ SELL_REPO: path.join(s.d, "gone") });
    assert.match(r.stdout, /^rc=1\n$/, r.stdout + r.stderr);
    assert.doesNotMatch(r.stdout + r.stderr, /TAMPERED/);
});

test("login: outside the tests, a variable of the user's cannot name the program root runs", () => {
    const ask = env => spawnSync("bash", ["-c", '. "$1/lib/loginscreen.sh"; echo "$LOGIN_CTL"', "sh", root], { encoding: "utf8", env: { PATH: process.env.PATH, LOGIN_CTL: "/home/x/evil", ...env } }).stdout.trim();
    assert.equal(ask({}), "/usr/lib/hoangducdt/login-ctl");
    assert.equal(ask({ NODE_TEST_CONTEXT: "child-v8" }), "/home/x/evil");
});

test("login: the update of the shell brings a newer sign-in screen, and moves a computer still on SDDM with the old theme", t => {
    const go = (state, fail) => {
        const s = loginSandbox(t, { check: state, fail });
        return s.sh(`. "$T_ROOT/lib/loginscreen.sh"; pkg_install() { echo "PKG $*"; }; svc_enable() { :; }
state="$(login_screen_state "$T_D/up")"; echo "state=$state"
case "$state" in stale) login_screen_update "$T_D/up" ;; move) login_screen "$T_D/up" ;; esac; echo "rc=$?"`, { LOGIN_CTL: path.join(s.d, "ctl"), BACKUP: path.join(s.d, "backup"), DOT_ROOT_LEDGER: path.join(s.d, "ledger") });
    };
    assert.match(go("stale").stdout, /state=stale\nSETUP\[--update\]\nrc=0/);
    const r = go("stale", "no space");
    assert.match(r.stdout, /rc=0/, "a sign-in screen that stays old does not undo the shell's update");
    assert.match(r.stderr, /no space/);
    assert.match(go("move").stdout, /PKG go jq\nSETUP\[\]\nrc=0/);
    assert.match(go("").stdout, /state=\nrc=0/);
    const src = fs.readFileSync(path.join(mods, "20-sell.sh"), "utf8");
    assert.match(src, /SELL_LOGIN_SCREEN=skip SELL_AUR_CMD=/, "the shell's own installer leaves it to this one");
    assert.match(src, /login_screen_state "\$src"/);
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
