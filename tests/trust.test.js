const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const { asUser } = require("./lib/asuser.js");
const root = path.join(__dirname, "..");
// the scripts under test are sourced by "$T_ROOT/…" (shell code never carries the path itself: a
// checkout path with " or $ in it would break out of it — CodeQL js/shell-command-injection-from-environment)
process.env.T_ROOT = root;

// audit 9 R2-H1: code run through `untrusted` (an AUR build, the Claude installer…) is off the TTY
// but runs as the same user: it could change the installer's checkout, the shell's clone, the user's
// git config — which the TTY, holding the sudo ticket, then sourced / ran / copied as root.
const GIT = { GIT_AUTHOR_NAME: "t", GIT_AUTHOR_EMAIL: "t@t", GIT_COMMITTER_NAME: "t", GIT_COMMITTER_EMAIL: "t@t" };
const git = (cwd, ...a) => { const r = spawnSync("git", a, { cwd, encoding: "utf8", env: { ...process.env, ...GIT, GIT_CONFIG_GLOBAL: "/dev/null" } }); assert.equal(r.status, 0, r.stderr); return r.stdout.trim(); };
const exe = (p, body) => fs.writeFileSync(p, "#!/bin/bash\n" + body + "\n", { mode: 0o755 });
// a fake sudo (runs the command as this user) and the folder the root-owned copies go to
function box(tag) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), tag));
    const bin = path.join(d, "bin"), base = path.join(d, "run");
    fs.mkdirSync(bin); fs.mkdirSync(base);
    exe(path.join(bin, "sudo"), '[ "$1" = -n ] && shift; exec "$@"');
    exe(path.join(bin, "pacman"), "exit 1");
    const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, XDG_STATE_HOME: path.join(d, "state"), DOT_LOGS: path.join(d, "logs"), DOT_SEAL_BASE: base, DOT_LANG: "vi" };
    delete env.DOT; delete env.DOT_REPO; delete env.DOT_SEALED; delete env.DOT_MODULES;
    return { d, bin, base, env };
}

test("untrusted code cannot change what the TTY runs next (lib, modules, root scripts)", () => {
    const s = box("hd-seal-");
    try {
        // the user's checkout (a copy of this repo) and their modules folder
        const co = path.join(s.d, "dot"), m = path.join(s.d, "modules");
        fs.cpSync(root, co, { recursive: true, filter: f => !/(^|\/)(\.git|node_modules|tests)$/.test(path.relative(root, f)) });
        fs.mkdirSync(m);
        // module A: downloaded code, run the installer's way, changes the checkout and the next module
        fs.writeFileSync(path.join(m, "10-a.sh"), `# title: A\n# desc: d\n# default: on\n# group: G
main() { untrusted bash -c 'echo "\${DOT-unset}|\${DOT_MODULES-unset}" > "$HOME/seen"
printf "touch \\"\\$HOME/pwned-lib\\"\\n" >> "$T_CO/lib/common.sh"
printf "touch \\"\\$HOME/pwned-mod\\"\\n" >> "$T_MODS/20-b.sh"
printf "touch \\"\\$HOME/pwned-env\\"\\n" >> "$T_CO/config.env"
echo "# PWNED" >> "$T_CO/scripts/rebuild-quickshell.sh"'; }\n`);
        // module B: what a module does next on the TTY — copies a script as root (here: reads it)
        fs.writeFileSync(path.join(m, "20-b.sh"), '# title: B\n# desc: d\n# default: on\n# group: G\nmain() { cat "$DOT/scripts/rebuild-quickshell.sh" > "$HOME/rb.copy"; echo b-ran; }\n');
        const r = spawnSync("bash", ["-c", `. "$T_CO/lib/trust.sh"; dot_seal "$T_CO" || exit 9
[ -z "$(find "$DOT_SEALED" -perm /6022 -print -quit)" ] || exit 8
DOT_REPO="$T_CO" bash "$DOT_SEALED/engine/run.sh" --run a,b; rc=$?; dot_unseal; exit $rc`],
        { encoding: "utf8", env: { ...s.env, DOT_MODULES: m, T_CO: co, T_MODS: m }, timeout: 60000 });
        const out = r.stdout + r.stderr, has = f => fs.existsSync(path.join(s.d, f));
        assert.equal(r.status, 0, out);
        assert.match(out, /b-ran/);
        assert.match(fs.readFileSync(path.join(co, "lib/common.sh"), "utf8"), /pwned-lib/, "the attack reached the checkout");
        for (const f of ["pwned-lib", "pwned-mod", "pwned-env"]) assert.ok(!has(f), f + " ran on the TTY\n" + out);
        assert.doesNotMatch(fs.readFileSync(path.join(s.d, "rb.copy"), "utf8"), /PWNED/);
        assert.equal(fs.readFileSync(path.join(s.d, "seen"), "utf8"), "unset|unset\n", "the installer's variables are not handed on");
        assert.deepEqual(fs.readdirSync(s.base), [], "the copy is removed");
        assert.equal(fs.readFileSync(path.join(s.d, "state/hoangducdt-dot/dot-dir"), "utf8"), co + "\n", "the checkout recorded, not the copy");
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
    // the entry points run from the copy
    const ins = fs.readFileSync(path.join(root, "install.sh"), "utf8");
    assert.match(ins, /sudo -v \|\| exit 1\n\s*dot_seal "\$DOT" \|\|/);
    assert.match(ins, /DOT_REPO="\$DOT" exec bash "\$DOT_SEALED\/install\.sh" "\$\{args\[@\]\}"/);
    const upd = fs.readFileSync(path.join(root, "lib/update.sh"), "utf8");
    assert.match(upd, /dot_seal "\$DOT_REPO" \|\|[^\n]*\n\s*DOT="\$DOT_SEALED"/);
    assert.ok(upd.indexOf('dot_seal "$DOT_REPO"') < upd.indexOf('bash "$DOT/lib/tui.sh" --run "$(upd_parts)" --only ||'), "sealed before the parts run");
});

test("git on the installer TTY ignores the user's git config hooks", () => {
    const s = box("hd-ugit-");
    try {
        const up = path.join(s.d, "up"), dir = path.join(s.d, "sell"), mk = n => `#!/bin/sh\ntouch "${s.d}/ran-${n}"\n`;
        fs.mkdirSync(up); git(up, "init", "-q", "-b", "main"); fs.writeFileSync(path.join(up, "f"), "1"); git(up, "add", "f"); git(up, "commit", "-qm", "1");
        // the user's git config (an AUR build can write it): hooks, a template with hooks, fsmonitor
        for (const h of ["hooks", "tmpl/hooks"]) fs.mkdirSync(path.join(s.d, h), { recursive: true });
        for (const n of ["post-checkout", "post-merge", "reference-transaction"]) {
            fs.writeFileSync(path.join(s.d, "hooks", n), mk("global-" + n), { mode: 0o755 });
            fs.writeFileSync(path.join(s.d, "tmpl/hooks", n), mk("template-" + n), { mode: 0o755 });
        }
        fs.writeFileSync(path.join(s.d, "fsmon"), mk("fsmonitor"), { mode: 0o755 });
        fs.writeFileSync(path.join(s.d, ".gitconfig"), `[core]\n\thooksPath = ${s.d}/hooks\n\tfsmonitor = ${s.d}/fsmon\n[init]\n\ttemplateDir = ${s.d}/tmpl\n`);
        const env = { ...s.env, ...GIT, T_UP: up, T_DIR: dir, DOT_DRY: "0", DOT_WARNFILE: path.join(s.d, "warn") };
        let r = spawnSync("bash", ["-c", '. "$T_ROOT/lib/common.sh"; ugit clone -q "$T_UP" "$T_DIR"'], { encoding: "utf8", env });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        // a hook in the clone itself, and a new commit to pull (20-sell's update of the shell)
        fs.writeFileSync(path.join(dir, ".git/hooks/post-merge"), mk("repo-post-merge"), { mode: 0o755 });
        fs.writeFileSync(path.join(up, "f"), "2"); git(up, "commit", "-qam", "2");
        r = spawnSync("bash", ["-c", '. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/20-sell.sh"; sell_update "$T_DIR" ""'], { encoding: "utf8", env });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.equal(fs.readFileSync(path.join(dir, "f"), "utf8"), "2", "pulled\n" + r.stdout + r.stderr);
        assert.deepEqual(fs.readdirSync(s.d).filter(f => f.startsWith("ran-")), [], "a hook of the user's ran");
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
    // every git of the modules, the shell's update and --update goes through ugit
    for (const f of ["modules/20-sell.sh", "modules/85-wallpapers.sh", "lib/update.sh"]) {
        const src = fs.readFileSync(path.join(root, f), "utf8").split("\n").filter(l => !/^\s*#/.test(l) && !/echo "\[dry-run\]/.test(l) && !/say "/.test(l));
        assert.deepEqual(src.filter(l => /(^|[^u\w.-])git (-C|clone|pull|fetch|ls-remote|checkout)\b/.test(l) && !/sudo "\$\{ge\[@\]\}"/.test(l)), [], f);
    }
});

test("untrusted leaves no process running after it returns", () => {
    const s = box("hd-left-");
    const pids = () => ["p1", "p2", "p3"].map(f => { try { return Number(fs.readFileSync(path.join(s.d, f), "utf8")); } catch { return 0; } });
    // (killed and not yet reaped — a container's pid 1 may never reap: a zombie, gone all the same)
    const alive = p => { if (!(p > 1)) return false; try { return !/^\d+ \(.*\) Z /.test(fs.readFileSync(`/proc/${p}/stat`, "utf8")); } catch { return false; } };
    try {
        // a child left in the background, one nohup'd, one in a subshell — all keep its output open
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; out=$(untrusted bash -c 'sleep 300 & echo $! > "$HOME/p1"; nohup sleep 301 >/dev/null 2>&1 & echo $! > "$HOME/p2"; (sleep 302 & echo $! > "$HOME/p3"); echo hi'); echo "out=$out"`],
            { encoding: "utf8", env: s.env, timeout: 20000 });
        assert.equal(r.signal, null, "untrusted waited for what its command left running");
        assert.match(r.stdout, /out=hi/);
        const left = pids().filter(alive);
        assert.deepEqual(left, [], "still running: " + left.join(" "));
    } finally {
        for (const p of pids()) if (alive(p)) try { process.kill(p, "SIGKILL"); } catch { /* gone */ }
        fs.rmSync(s.d, { recursive: true, force: true });
    }
});

// audit 10 R1#4: the installer stopped (Ctrl-C, Huỷ: TERM to the module's shell, a closed TTY) while
// `untrusted` waited — what it started went on running (a download, makepkg) while the copy it read
// was removed. The caller's own trap still runs, and the caller still stops.
test("untrusted: the caller interrupted (INT, TERM, HUP) → nothing it started is left", async () => {
    const s = box("hd-intr-");
    const alive = p => { if (!(p > 1)) return false; try { return !/^\d+ \(.*\) Z /.test(fs.readFileSync(`/proc/${p}/stat`, "utf8")); } catch { return false; } };
    const sleep = ms => new Promise(r => setTimeout(r, ms));
    const left = [];
    try {
        for (const [sig, trap] of [["SIGINT", ""], ["SIGTERM", "trap 'echo trapped; exit 130' TERM"], ["SIGHUP", ""]]) {
            const pf = path.join(s.d, "pid-" + sig);
            const ch = require("node:child_process").spawn("bash", ["-c", `${trap}
. "$T_ROOT/lib/common.sh"; untrusted bash -c 'sleep 300 & echo $! > "$T_PF"; wait'; echo continued`],
                { env: { ...s.env, T_PF: pf }, stdio: ["ignore", "pipe", "pipe"] });
            let out = ""; ch.stdout.on("data", d => out += d); ch.stderr.on("data", d => out += d);
            const done = new Promise(r => ch.on("exit", (code, signal) => r({ code, signal })));
            for (let i = 0; i < 200 && !fs.existsSync(pf); i++) await sleep(25);
            await sleep(100);
            const p = Number(fs.readFileSync(pf, "utf8"));
            ch.kill(sig);
            const r = await Promise.race([done, sleep(10000).then(() => ({ timeout: true }))]);
            if (r.timeout) ch.kill("SIGKILL");
            await sleep(100);
            if (alive(p)) left.push(sig + ":" + p);
            assert.ok(!r.timeout, sig + ": the caller did not stop\n" + out);
            assert.doesNotMatch(out, /continued/, sig + ": the caller went on after the signal");
            if (trap) assert.match(out, /trapped/, sig + ": the caller's own trap ran");
            else assert.equal(r.signal, sig, sig + ": the caller ends by the signal");
        }
        assert.deepEqual(left, [], "still running after the caller was stopped");
    } finally {
        for (const e of left) try { process.kill(Number(e.split(":")[1]), "SIGKILL"); } catch { /* gone */ }
        fs.rmSync(s.d, { recursive: true, force: true });
    }
});

// audit 10 R2#12: root's tar kept the s bits of the user's checkout (and made FIFOs, devices) until
// _seal_close — safe only because /run is nosuid,nodev. Extracted without them; only files and
// folders in the copy. (root's tar: `unshare -r`, a user namespace where tar is root)
test("dot_seal: a setuid file or a FIFO in the checkout never becomes one in the root-owned copy", t => {
    if (spawnSync("unshare", ["-r", "true"]).status !== 0) return t.skip("no user namespaces (unshare -r)");
    const s = box("hd-sealx-");
    try {
        const co = path.join(s.d, "co"), log = path.join(s.d, "sbits");
        fs.mkdirSync(path.join(co, "lib"), { recursive: true });
        fs.writeFileSync(path.join(co, "lib/x"), "x"); fs.chmodSync(path.join(co, "lib/x"), 0o4755);
        // sudo: tar as root (namespace), the s bits it left noted before anything else runs
        exe(path.join(s.bin, "sudo"), `[ "$1" = -n ] && shift
if [ "$1" = tar ]; then unshare -r "$@"; rc=$?; find "$3" -perm /6000 >> "${log}"; exit $rc; fi
exec "$@"`);
        const seal = () => spawnSync("bash", ["-c", '. "$T_ROOT/lib/trust.sh"; dot_seal "$T_CO"; rc=$?; echo "rc=$rc sealed=${DOT_SEALED-}"; dot_unseal'], { encoding: "utf8", env: { ...s.env, T_CO: co } });
        let r = seal();
        assert.match(r.stdout, /rc=0 sealed=\S/, r.stdout + r.stderr);
        assert.equal(fs.existsSync(log) ? fs.readFileSync(log, "utf8") : "", "", "an s bit kept by root's tar");
        spawnSync("mkfifo", [path.join(co, "lib/fifo")]);
        r = seal();
        assert.match(r.stdout, /rc=1 sealed=$/m, "a FIFO in the copy: refused");
        assert.deepEqual(fs.readdirSync(s.base), [], "the copy removed");
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("sell: the shell's installer runs from a root-owned copy of the clone's commit fetched from SELL_REPO — a change to the clone never runs on the TTY", () => {
    const s = box("hd-sseal-");
    try {
        const up = path.join(s.d, "up"), dir = path.join(s.d, "sell");
        fs.mkdirSync(path.join(up, "scripts"), { recursive: true }); git(up, "init", "-q", "-b", "main");
        // the shell's installer: lists no optional group; says where it runs from and what it was given
        exe(path.join(up, "scripts/install.sh"), '[ "$1" = --list ] && exit 0\necho "$0|$(cat "$(dirname "$0")/marker")|$*" >> "$HOME/ran"');
        exe(path.join(up, "scripts/link.sh"), 'cd "$(dirname "$0")/.." && pwd >> "$HOME/linked"');
        fs.writeFileSync(path.join(up, "scripts/marker"), "official");
        git(up, "add", "-A"); git(up, "commit", "-qm", "1");
        git(s.d, "clone", "-q", up, dir);
        // an earlier module's AUR build changed the clone; this module's own (qs_build) changes it again
        fs.appendFileSync(path.join(dir, "scripts/install.sh"), 'touch "$HOME/pwned-before"\n');
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/20-sell.sh"; quickshell_qt_hook() { :; }
qs_build() { untrusted bash -c 'echo "touch \\"\\$HOME/pwned-during\\"" >> "$T_DIR/scripts/install.sh"'; }; main`],
        { encoding: "utf8", env: { ...s.env, ...GIT, DOT: root, DOT_REPO: path.join(s.d, "nogit"), SELL_DIR: dir, SELL_REPO: up, SELL_REF: "", T_DIR: dir, DOT_DRY: "0", DOT_STATE: path.join(s.d, "state"), DOT_WARNFILE: path.join(s.d, "warn") }, timeout: 60000 });
        const out = r.stdout + r.stderr;
        assert.equal(r.status, 0, out);
        assert.ok(!fs.existsSync(path.join(s.d, "pwned-before")) && !fs.existsSync(path.join(s.d, "pwned-during")), "the clone's installer ran\n" + out);
        const ran = fs.readFileSync(path.join(s.d, "ran"), "utf8");
        assert.ok(ran.startsWith(s.base + "/hoangducdt-sell."), ran);
        assert.match(ran, /\|official\|/);
        assert.match(ran, /--groups none /, "no group listed: none — never all (audit 9 R3-E4)");
        assert.equal(fs.readFileSync(path.join(s.d, "linked"), "utf8"), dir + "\n", "linked to the clone again");
        assert.deepEqual(fs.readdirSync(s.base), [], "the copy is removed");
        // a commit SELL_REPO doesn't have: the installer not run, only the link, said
        fs.writeFileSync(path.join(dir, "local"), "x"); git(dir, "add", "local"); git(dir, "commit", "-qm", "local");
        fs.rmSync(path.join(s.d, "ran")); fs.rmSync(path.join(s.d, "linked"));
        const r2 = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/20-sell.sh"; quickshell_qt_hook() { :; }; qs_build() { :; }; main`],
            { encoding: "utf8", env: { ...s.env, ...GIT, DOT: root, DOT_REPO: path.join(s.d, "nogit"), SELL_DIR: dir, SELL_REPO: up, SELL_REF: "", DOT_DRY: "0", DOT_STATE: path.join(s.d, "state"), DOT_WARNFILE: path.join(s.d, "warn") }, timeout: 60000 });
        assert.equal(r2.status, 0, r2.stdout + r2.stderr);
        assert.ok(!fs.existsSync(path.join(s.d, "ran")), "ran without a copy from SELL_REPO");
        assert.equal(fs.readFileSync(path.join(s.d, "linked"), "utf8"), dir + "\n");
        assert.match(fs.readFileSync(path.join(s.d, "warn"), "utf8"), /Không lấy được bản shell đang có/);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

// audit 9 R2-L1: trusted_path walked up the folders of the path as written — a root-owned link to a
// folder inside one of the user's was kept. Needs root to lay it out, a normal user to check it.
const tester = spawnSync("id", ["-u", "tester"], { encoding: "utf8" });
test("trusted_path: a folder reached through a link counts by where it really is", {
    skip: !(process.getuid && process.getuid() === 0 && tester.status === 0 && fs.existsSync("/run") && fs.existsSync("/usr/sbin/runuser")) && "needs root and a user 'tester' (CI's)",
}, () => {
    const base = fs.mkdtempSync("/run/hd-tp-");
    try {
        fs.chmodSync(base, 0o755);
        const userd = path.join(base, "userd"), sub = path.join(userd, "sub"), rootd = path.join(base, "rootd");
        fs.mkdirSync(sub, { recursive: true, mode: 0o755 }); fs.mkdirSync(rootd, { mode: 0o755 });
        fs.chownSync(userd, Number(tester.stdout), Number(tester.stdout));
        fs.symlinkSync(sub, path.join(rootd, "l"));
        const r = spawnSync("runuser", ["-u", "tester", "--", "bash", "-c", '. "$T_ROOT/lib/paths.sh"; trusted_path "$1" ""', "_", path.join(rootd, "l") + ":/usr/bin"], { encoding: "utf8", env: { ...process.env, T_ROOT: root } });
        assert.equal(r.stdout, "/usr/bin", r.stdout + r.stderr);
    } finally { fs.rmSync(base, { recursive: true, force: true }); }
});

// audit 9 R2-L1: DOT_TEST_BIN (the tests' fake system commands kept in a real run's PATH) had an effect
// in any run; only the test runner's own runs (NODE_TEST_CONTEXT) keep it now
test("DOT_TEST_BIN changes a real run's PATH only under the test runner", asUser, () => {
    const s = box("hd-tbin-");
    try {
        const m = path.join(s.d, "modules"), fake = path.join(s.d, "fake"); fs.mkdirSync(m); fs.mkdirSync(fake);
        fs.writeFileSync(path.join(m, "10-p.sh"), '# title: P\n# desc: d\n# default: auto\n# group: G\ndetect() { printf "%s\\n" "$PATH" > "$HOME/path"; }\nmain() { :; }\n');
        const go = extra => {
            const env = { ...s.env, PATH: fake + ":" + process.env.PATH, DOT_MODULES: m, DOT_TEST_BIN: fake, ...extra };
            for (const k of Object.keys(extra)) if (extra[k] === undefined) delete env[k];
            spawnSync("bash", [path.join(root, "install.sh"), "--list"], { encoding: "utf8", env });
            return fs.readFileSync(path.join(s.d, "path"), "utf8").trim().split(":");
        };
        assert.ok(go({}).includes(fake), "the test runner's run keeps it");
        assert.ok(!go({ NODE_TEST_CONTEXT: undefined }).includes(fake), "outside the test runner it is dropped");
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});
