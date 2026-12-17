const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync, spawn } = require("node:child_process");
const root = path.join(__dirname, "..");
// the scripts under test are sourced by "$T_ROOT/…" (shell code never carries the path itself: a
// checkout path with " or $ in it would break out of it — CodeQL js/shell-command-injection-from-environment)
process.env.T_ROOT = root;

// lib/update.sh (install.sh --update / --rollback) on throwaway repos: a dot repo and a shell clone,
// each one commit behind its origin; fake qs / niri / sudo; the real installer's update code.
const GIT = { GIT_AUTHOR_NAME: "t", GIT_AUTHOR_EMAIL: "t@t", GIT_COMMITTER_NAME: "t", GIT_COMMITTER_EMAIL: "t@t", GIT_CONFIG_GLOBAL: "/dev/null" };
const git = (cwd, ...a) => { const r = spawnSync("git", a, { cwd, encoding: "utf8", env: { ...process.env, ...GIT } }); assert.equal(r.status, 0, r.stderr); return r.stdout.trim(); };
const sh = (p, body) => fs.writeFileSync(p, "#!/bin/bash\n" + body + "\n", { mode: 0o755 });

function sandbox({ newShell = "ok-2" } = {}) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-upd-"));
    const bin = path.join(d, "bin"); fs.mkdirSync(bin);
    // origins: the shell, the dot repo (its fake re-link step and restore.sh record what they did)
    const so = path.join(d, "shell-origin"), dto = path.join(d, "dot-origin");
    fs.mkdirSync(so); git(so, "init", "-q", "-b", "main");
    fs.writeFileSync(path.join(so, "shell.qml"), "ok-1\n"); git(so, "add", "."); git(so, "commit", "-qm", "1");
    fs.mkdirSync(path.join(dto, "lib"), { recursive: true }); fs.mkdirSync(path.join(dto, "scripts")); git(dto, "init", "-q", "-b", "main");
    sh(path.join(dto, "lib/tui.sh"), 'git -C "$SELL_DIR" pull -q --ff-only; mkdir -p "$DOT_BACKUP"; printf "link\\t%s\\n" "$HOME/x" > "$DOT_BACKUP/manifest.tsv"; echo "$DOT_UPDATE" > "$HOME/tui.ran"; echo "$0" > "$HOME/tui.from"');
    sh(path.join(dto, "scripts/restore.sh"), 'echo "$@" >> "$HOME/restore.calls"');
    fs.writeFileSync(path.join(dto, "v"), "1\n"); git(dto, "add", "."); git(dto, "commit", "-qm", "1");
    const sell = path.join(d, "sell"), dot = path.join(d, "dot");
    git(d, "clone", "-q", so, sell); git(d, "clone", "-q", dto, dot);
    const old = { shell: git(sell, "rev-parse", "HEAD"), dot: git(dot, "rev-parse", "HEAD") };
    fs.writeFileSync(path.join(so, "shell.qml"), newShell + "\n"); git(so, "commit", "-qam", "2");
    fs.writeFileSync(path.join(dto, "v"), "2\n"); git(dto, "commit", "-qam", "2");
    const neu = { shell: git(so, "rev-parse", "HEAD"), dot: git(dto, "rev-parse", "HEAD") };
    // fake commands: qs runs "the shell" (a shell.qml holding "broken" fails to load), lists and kills it
    sh(path.join(bin, "sudo"), 'case "$1" in -v) exit 0 ;; -k) echo k >> "$HOME/sudo-k.log"; exit 0 ;; esac; exec "$@"');
    sh(path.join(bin, "niri"), 'case "$1" in msg) shift 4; setsid "$@" >/dev/null 2>&1 < /dev/null & ;; esac; exit 0');
    sh(path.join(bin, "qs"), [
        'P="$HOME/qs.pid"',
        'case "$1" in',
        '  list) [ -f "$P" ] && kill -0 "$(cat "$P")" 2>/dev/null && echo "  Process ID: $(cat "$P")"; exit 0 ;;',
        '  kill) [ -f "$P" ] && kill "$(cat "$P")" 2>/dev/null; rm -f "$P"; exit 0 ;;',
        'esac',
        'echo "INFO: Launching config"',
        'if grep -q broken "$SELL_DIR/shell.qml"; then echo "ERROR: Failed to load configuration"; exit 255; fi',
        'echo $$ > "$P"; echo "INFO: Configuration Loaded"; echo "$(cat "$SELL_DIR/shell.qml")" >> "$HOME/started"; exec sleep 60',
    ].join("\n"));
    const env = { ...process.env, ...GIT, PATH: bin + ":" + process.env.PATH, HOME: d, XDG_STATE_HOME: path.join(d, "state"), DOT: dot, SELL_DIR: sell, NIRI_SOCKET: path.join(d, "niri.sock"), UPD_WAIT: "8", DOT_LANG: "vi", DOT_SEAL_BASE: path.join(d, "run") };
    fs.mkdirSync(path.join(d, "run"));
    // the shell already running, as in a desktop session
    const running = () => { const p = spawn("sleep", ["60"], { detached: true, stdio: "ignore" }); p.unref(); fs.writeFileSync(path.join(d, "qs.pid"), String(p.pid)); };
    const call = (fn, extra = {}) => spawnSync("bash", ["-c", `. "$T_ROOT/lib/i18n.sh"; . "$T_ROOT/lib/update.sh"; ${fn}`], { encoding: "utf8", env: { ...env, ...extra }, timeout: 60000 });
    const heads = () => ({ shell: git(sell, "rev-parse", "HEAD"), dot: git(dot, "rev-parse", "HEAD") });
    const read = f => { try { return fs.readFileSync(path.join(d, f), "utf8"); } catch { return ""; } };
    const done = () => { const pid = Number(read("qs.pid")); if (pid > 1) try { process.kill(pid); } catch { /* gone */ } fs.rmSync(d, { recursive: true, force: true }); };
    return { d, dto, old, neu, running, call, heads, read, done };
}

test("--update: the new shell doesn't load → the repo, the shell and the home links go back, the old shell runs again", () => {
    const s = sandbox({ newShell: "broken" });
    try {
        s.running();
        const r = s.call("update_main");
        assert.notEqual(r.status, 0, r.stdout + r.stderr);
        assert.deepEqual(s.heads(), s.old);
        assert.equal(s.read("tui.ran").trim(), "1");
        const run = fs.readdirSync(path.join(s.d, ".dotfiles-backup"))[0];
        assert.equal(s.read("restore.calls").trim(), run);
        assert.match(s.read("started"), /ok-1/);
        assert.match(r.stdout + r.stderr, /quay lại/i);
        assert.match(fs.readFileSync(path.join(s.d, "state/hoangducdt-dot/update-trial.log"), "utf8"), /Configuration Loaded/);
    } finally { s.done(); }
});

test("--update: the new shell loads → it stays, exit 0", () => {
    const s = sandbox();
    try {
        s.running();
        const r = s.call("update_main");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.deepEqual(s.heads(), s.neu);
        assert.equal(s.read("restore.calls"), "");
        assert.match(s.read("started"), /ok-2/);
        // (the parts ran from a root-owned copy of the version pulled, removed after — audit 9 R2-H1)
        assert.ok(s.read("tui.from").startsWith(path.join(s.d, "run", "hoangducdt-dot.")), s.read("tui.from"));
        assert.deepEqual(fs.readdirSync(path.join(s.d, "run")), []);
    } finally { s.done(); }
});

test("--update outside a niri session: no trial, the new version stays; --rollback takes both repos back", () => {
    const s = sandbox({ newShell: "broken" });
    try {
        const r = s.call("update_main", { NIRI_SOCKET: "" });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.deepEqual(s.heads(), s.neu);
        assert.equal(s.read("started"), "");
        assert.match(r.stdout, /--rollback/);
        const b = s.call("update_rollback", { NIRI_SOCKET: "" });
        assert.equal(b.status, 0, b.stdout + b.stderr);
        assert.deepEqual(s.heads(), s.old);
        assert.notEqual(s.read("restore.calls"), "");
    } finally { s.done(); }
});

test("--rollback: a snapshot that isn't commits and a run id is refused, nothing is run", () => {
    const s = sandbox();
    try {
        const st = path.join(s.d, "state/hoangducdt-dot"); fs.mkdirSync(st, { recursive: true });
        for (const bad of [`dot\t--upload-pack=x\nshell\t${s.old.shell}\nbranch\tmain\nrun\t\n`,
                           `dot\t${s.old.dot}\nshell\t${s.old.shell}\nbranch\tmain\nrun\t../../etc\n`,
                           `dot\t${s.old.dot}\nshell\t${s.old.shell}\nbranch\t-x\nrun\t\n`]) {
            fs.writeFileSync(path.join(st, "update-last"), bad);
            const r = s.call("update_rollback");
            assert.notEqual(r.status, 0, bad);
            assert.equal(s.read("restore.calls"), "");
        }
        assert.notEqual(s.call("rm -f \"$XDG_STATE_HOME/hoangducdt-dot/update-last\"; update_rollback").status, 0);
    } finally { s.done(); }
});

test("--update with a local edit that conflicts with the new version: no conflict markers in the files, the edit kept in the stash, said so (audit 3 R1#2)", () => {
    const s = sandbox();
    try {
        fs.writeFileSync(path.join(s.d, "dot/v"), "mine\n");          // upstream changed the same line to "2"
        const r = s.call("update_main", { NIRI_SOCKET: "" });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.equal(fs.readFileSync(path.join(s.d, "dot/v"), "utf8"), "2\n", "the new version, clean");
        assert.equal(git(path.join(s.d, "dot"), "status", "--porcelain", "--untracked-files=no"), "");
        assert.match(git(path.join(s.d, "dot"), "stash", "show", "-p"), /\+mine/);
        assert.match(r.stdout + r.stderr, /stash/);
        // the rollback still works (no merge left half-done)
        assert.equal(s.call("update_rollback 2>&1 || true").stdout.includes("middle of a merge"), false);
    } finally { s.done(); }
});

test("--update with a local edit elsewhere: put back after the pull, nothing left in the stash (audit 3 R1#2)", () => {
    const s = sandbox();
    try {
        fs.writeFileSync(path.join(s.d, "dot/scripts/restore.sh"), fs.readFileSync(path.join(s.d, "dot/scripts/restore.sh"), "utf8") + "# mine\n");
        const r = s.call("update_main", { NIRI_SOCKET: "" });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.equal(fs.readFileSync(path.join(s.d, "dot/v"), "utf8"), "2\n");
        assert.match(fs.readFileSync(path.join(s.d, "dot/scripts/restore.sh"), "utf8"), /# mine/);
        assert.equal(git(path.join(s.d, "dot"), "stash", "list"), "");
    } finally { s.done(); }
});

test("--update: the new shell is started through its own scripts/run.sh when it has one (sell 4.16 M#2)", () => {
    const s = sandbox();
    try {
        // a run.sh in the new version: it marks that it ran, then starts "the shell" as qs does
        const so = path.join(s.d, "shell-origin");
        fs.mkdirSync(path.join(so, "scripts"), { recursive: true });
        sh(path.join(so, "scripts/run.sh"), 'echo via-run >> "$HOME/run.sh.ran"; exec qs "$@"');
        git(so, "add", "-A"); git(so, "commit", "-qm", "run.sh");
        s.running();
        const r = s.call("update_main");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.match(s.read("run.sh.ran"), /via-run/);
    } finally { s.done(); }
});

test("--update drops the sudo ticket when it ends (the tty's ticket would outlive it) (audit 3 R2#12)", () => {
    const s = sandbox();
    try {
        const r = s.call("update_main", { NIRI_SOCKET: "" });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.match(s.read("sudo-k.log"), /k/);
    } finally { s.done(); }
});

test("--restore drops the sudo ticket when it ends (audit 3 R2#12)", () => {
    assert.match(fs.readFileSync(path.join(root, "scripts/restore.sh"), "utf8"), /sudo -v \|\| exit 1\n\s*trap 'sudo -k/);
});

test("--update shows what it brings first — the installer's new commits and how many files — then goes on (no terminal: not asked) (5.6 B1)", () => {
    const s = sandbox();
    try {
        const r = s.call("update_main", { NIRI_SOCKET: "", DOT_LANG: "vi" });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        const out = r.stdout + r.stderr;
        assert.match(out, /Bản mới của bộ cài: 1 thay đổi/);
        assert.match(out, /^\s+[0-9a-f]{7,} 2$/m, "the new commit listed");
        assert.match(out, /1 file changed/);
        assert.deepEqual(s.heads(), s.neu);
        // nothing new: said, the shell and links still updated
        const again = s.call("update_main", { NIRI_SOCKET: "", DOT_LANG: "vi" });
        assert.match(again.stdout + again.stderr, /đã là bản mới nhất/);
    } finally { s.done(); }
});

// a release tag of the installer moved upstream (re-tagged onto a newer commit): the update's fetch
// kept the clone's old copy of the tag, so the installer at the new commit no longer knew it was that
// release (describe --exact-match) and the shell was not pinned to the same tag
test("--update: the installer's release tag moved upstream → its clone has the tag on the new commit", () => {
    const s = sandbox();
    try {
        const dot = path.join(s.d, "dot");
        git(s.dto, "tag", "v1.0.0", "HEAD~1"); git(dot, "fetch", "-q", "--tags");
        git(s.dto, "tag", "-f", "v1.0.0", "HEAD");
        const r = s.call("update_main", { NIRI_SOCKET: "", DOT_LANG: "vi" });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.equal(git(dot, "rev-parse", "v1.0.0^{commit}"), s.neu.dot);
        assert.equal(git(dot, "describe", "--exact-match", "--tags", "HEAD"), "v1.0.0");
    } finally { s.done(); }
});

// 4.22 (VM): the installer's remote out of reach — the update said "updating the shell and the links
// anyway", then pulled all the same and stopped with rc 1. Now the pull is left out: the shell and the
// links are updated, exit 0, the installer stays where it is.
test("--update with the installer's remote out of reach: said, no pull, the shell and the links still updated (exit 0)", () => {
    const s = sandbox();
    try {
        git(path.join(s.d, "dot"), "remote", "set-url", "origin", path.join(s.d, "nowhere"));
        const r = s.call("update_main", { NIRI_SOCKET: "", DOT_LANG: "vi" });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.match(r.stdout + r.stderr, /Không tải được thông tin bản mới/);
        assert.equal(s.heads().dot, s.old.dot, "the installer not moved");
        assert.equal(s.heads().shell, s.neu.shell, "the shell updated");
        assert.match(s.read("tui.ran"), /1/);
    } finally { s.done(); }
});
