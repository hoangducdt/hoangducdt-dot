// scripts/rebuild-quickshell.sh --auto as root (the service the Qt pacman hook starts, no password asked):
// nothing a login account controls may reach root — not its makepkg.conf / gitconfig / folders, not
// a PKGBUILD's output as pacman options, not a package with a scriptlet, setuid file or files outside
// /usr (audit 4 R2#1). Also: the packaging of the version installed, never Arch's HEAD (R3#M2); pacman
// only once its lock is free (R3#M1); the build deps it installed are removed again (R3#M4).
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const { asUser } = require("./lib/asuser.js");
const root = path.join(__dirname, "..");
// shell code given to bash -c names the checkout only as "$T_ROOT" (pasting the path in lets a checkout
// path with " or $ break out of it — CodeQL js/shell-command-injection-from-environment)
process.env.T_ROOT = root;
const SRC = "\tpkgver = 0.3.2\n\tmakedepends = cmake\n\tmakedepends = ninja\n\tdepends = qt6-base>=6.12\n\tdepends = libEGL.so\n";
const GOOD = "drwxr-xr-x usr\n-rwxr-xr-x usr/bin/quickshell\n-rw-r--r-- .PKGINFO\n-rw-r--r-- .MTREE\n";

function harness(opts = {}) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-qsrb4-"));
    const log = path.join(d, "calls"), bin = path.join(d, "bin"), qs = path.join(d, "quickshell"), lock = path.join(d, "db.lck");
    fs.mkdirSync(bin);
    const fake = (n, body) => fs.writeFileSync(path.join(bin, n), "#!/bin/bash\n" + body + "\n", { mode: 0o755 });
    fs.writeFileSync(qs, Buffer.concat([Buffer.from([0x7f, 0x45, 0, 1]), Buffer.from("x\0" + (opts.built ?? "6.12.0") + "\0Qt\0")]));
    fs.writeFileSync(path.join(d, "srcinfo"), opts.srcinfo ?? SRC);
    fs.writeFileSync(path.join(d, "list"), opts.list ?? GOOD);
    fs.writeFileSync(path.join(d, "info"), `pkgname = ${opts.name ?? "quickshell"}\n`);
    fake("id", `[ "$1" = -u ] && [ -z "$2" ] && { echo 0; exit 0; }; exec /usr/bin/id "$@"`);
    fake("runuser", `echo "runuser $*" >> "${log}"; while [ "$1" != -- ]; do shift; done; shift; "$@"`);
    fake("setpriv", `echo "setpriv $*" >> "${log}"; while [ "\${1#--}" != "$1" ]; do shift; done; "$@"`);
    fake("getent", `case "$1 $2" in "passwd tester" | "passwd 1000") echo "tester:x:1000:1000::${d}/home:/bin/bash" ;; *) ${opts.allTaken ? `echo "x:x:$2:$2::/:/bin/false"` : "exit 2"} ;; esac`);
    fake("chown", `echo "chown $*" >> "${log}"`);
    fake("chmod", `true`);
    fake("git", `echo "git $* HOME=$HOME" >> "${log}"
case "$1" in
  ls-remote) printf 'x\\trefs/tags/0.3.1-1\\nx\\trefs/tags/0.3.2-1\\nx\\trefs/tags/0.3.2-2\\nx\\trefs/tags/0.4.0-1\\n' | ${opts.noTag ? "grep -v 0.3.2" : "cat"} ;;
  clone) mkdir -p "\${@: -1}"; printf 'pkgver=0.3.2\\npkgrel=1\\n' > "\${@: -1}/PKGBUILD" ;;
esac`);
    fake("makepkg", `echo "makepkg $* HOME=$HOME" >> "${log}"
p="$PWD/quickshell-0.3.2-1.3-x86_64.pkg.tar.zst"
case "$*" in
  *--verifysource*) ${opts.srcFail ? `grep -q quickshell-mirror PKGBUILD || exit 1` : ":"} ;;
  *--printsrcinfo*) cat "${d}/srcinfo" ;;
  *--packagelist*) echo "${opts.pkgPath ?? "$p"}" ;;
  *) cp PKGBUILD "${d}/built.PKGBUILD"; touch "$p"; ${opts.lockDuringBuild ? `touch "${lock}"; (sleep 0.6; rm -f "${lock}") &` : ":"} ;;
esac`);
    fake("bsdtar", `f="\${@: -1}"; [ "$1" = -xOf ] && { f="$2"; cat "${d}/info"; exit 0; }
case "$1" in -tvf) awk '{ print $1 "  0 root root 0 Jan 1 2026 " $2 }' "${d}/list" ;; -tf) awk '{ print $2 }' "${d}/list" ;; esac`);
    fake("sudo", `echo "sudo $*" >> "${log}"; exit 1`);
    fake("pacman", `[ -e "${lock}" ] && echo "LOCKED pacman $*" >> "${log}"; echo "pacman $*" >> "${log}"
case "$1" in
  -Q) [ "$2" = qt6-base ] && echo "qt6-base 6.12.1-1.1" || echo "quickshell 0.3.2-1.2" ;;
  -T) shift; for x in "$@"; do case "$x" in cmake|ninja) echo "$x" ;; esac; done; exit 127 ;;
esac; true`);
    if (opts.orphanLock) fs.writeFileSync(lock, "");
    const r = spawnSync("bash", [path.join(root, "scripts/rebuild-quickshell.sh"), "--auto", "--user", "tester"], {
        encoding: "utf8", timeout: 60000, env: { ...process.env, PATH: bin + ":/usr/bin:/bin", QS_BIN: qs, QS_PACMAN_LOCK: lock, QS_LOCK_POLL: opts.poll ?? "0.1", TMPDIR: d } });
    const calls = fs.existsSync(log) ? fs.readFileSync(log, "utf8") : "";
    const built = path.join(d, "built.PKGBUILD"), pkgbuild = fs.existsSync(built) ? fs.readFileSync(built, "utf8") : "";
    fs.rmSync(d, { recursive: true, force: true });
    return { r, calls, pkgbuild, home: path.join(d, "home") };
}

test("rebuild --auto: git and makepkg run as nobody in a fresh HOME — never as the login user, never with its HOME", () => {
    const { r, calls, home } = harness();
    assert.equal(r.status, 0, r.stderr + calls);
    assert.doesNotMatch(calls, /^runuser/m);
    assert.doesNotMatch(calls, new RegExp("HOME=" + home));
    for (const l of calls.split("\n").filter(l => /^(git|makepkg) /.test(l))) assert.doesNotMatch(l, /HOME=$/, l);
    assert.match(calls, /^setpriv .*--reuid[= ]\S+/m);
    assert.match(calls, /^pacman -U --noconfirm .*quickshell-0\.3\.2-1\.3/m);
});

test("rebuild --auto: a PKGBUILD dependency never becomes a pacman option", () => {
    for (const evil of ["--hookdir=/home/x/hooks", "-Sddw", "--config=/tmp/x", "a b"]) {
        const { r, calls } = harness({ srcinfo: SRC + `\tdepends = ${evil}\n` });
        assert.notEqual(r.status, 0, evil);
        assert.doesNotMatch(calls, /^pacman -[SU]/m, evil + "\n" + calls);
    }
    const { calls } = harness();
    assert.match(calls, /^pacman -S --needed --asdeps --noconfirm -- cmake ninja qt6-base>=6\.12 libEGL\.so$/m);
});

test("rebuild --auto refuses a package with an install scriptlet, files outside /usr, setuid files or another name", () => {
    for (const [what, o] of [
        ["scriptlet", { list: GOOD + "-rw-r--r-- .INSTALL\n" }],
        ["outside /usr", { list: GOOD + "-rw-r--r-- etc/sudoers.d/x\n" }],
        ["setuid", { list: GOOD + "-rwsr-xr-x usr/bin/x\n" }],
        ["setgid", { list: GOOD + "-rwxr-sr-x usr/bin/x\n" }],
        ["dot-dot", { list: GOOD + "-rw-r--r-- usr/../etc/x\n" }],
        ["name", { name: "sudo" }],
        ["path outside the build folder", { pkgPath: "/etc/shadow" }],
        // under usr/ but run by root later — a pacman hook, a unit, polkit rules, users, tmpfiles, udev
        // (audit 5 R2#11): only what a quickshell package holds is taken
        ["pacman hook", { list: GOOD + "-rw-r--r-- usr/share/libalpm/hooks/x.hook\n" }],
        ["systemd unit", { list: GOOD + "-rw-r--r-- usr/lib/systemd/system/x.service\n" }],
        ["polkit rule", { list: GOOD + "-rw-r--r-- usr/share/polkit-1/rules.d/x.rules\n" }],
        ["sysusers", { list: GOOD + "-rw-r--r-- usr/lib/sysusers.d/x.conf\n" }],
        ["udev rule", { list: GOOD + "-rw-r--r-- usr/lib/udev/rules.d/x.rules\n" }],
        ["a library", { list: GOOD + "-rwxr-xr-x usr/lib/libc.so.6\n" }],
        ["a name like .PKGINFO", { list: GOOD + "-rw-r--r-- xPKGINFO\n" }]]) {
        const { r, calls } = harness(o);
        assert.notEqual(r.status, 0, what);
        assert.doesNotMatch(calls, /^pacman -U/m, what + "\n" + calls);
    }
});

test("rebuild --auto: a package with quickshell's own files (bin, QML modules, desktop file, icon, licence) is installed", () => {
    const { r, calls } = harness({ list: GOOD + "drwxr-xr-x usr/lib/\ndrwxr-xr-x usr/lib/qt6/qml/Quickshell/\n-rwxr-xr-x usr/lib/qt6/qml/Quickshell/Io/libquickshell-io.so\n" +
        "-rw-r--r-- usr/share/applications/org.quickshell.desktop\n-rw-r--r-- usr/share/icons/hicolor/scalable/apps/org.quickshell.svg\n-rw-r--r-- usr/share/licenses/quickshell/LICENSE\n" });
    assert.equal(r.status, 0, r.stderr + calls);
    assert.match(calls, /^pacman -U/m);
});

test("rebuild --auto builds the packaging of the version installed, refuses another (never Arch's HEAD)", () => {
    let { r, calls } = harness();
    assert.match(calls, /^git .*clone .*--branch 0\.3\.2-2 /m, calls);
    ({ r, calls } = harness({ noTag: true }));
    assert.notEqual(r.status, 0);
    assert.doesNotMatch(calls, /^git .*clone|^makepkg --noconfirm|^pacman -[SU]/m, calls);
});

test("rebuild --auto: pacman only once its lock is free, at every call", () => {
    const { r, calls } = harness({ lockDuringBuild: true });
    assert.equal(r.status, 0, r.stderr + calls);
    assert.doesNotMatch(calls, /^LOCKED pacman -[SUR]/m, calls);
    assert.match(calls, /^pacman -U/m);
});

test("rebuild --auto: a lock left behind (pacman killed) is waited for a bounded time, not forever; the unit has a start timeout (audit 5 R1#8)", () => {
    const { r, calls } = harness({ orphanLock: true, poll: "0.001" });
    assert.equal(r.error, undefined, "ends by itself");
    assert.notEqual(r.status, 0, "fails: pacman's lock never went away");
    assert.match(r.stderr, /lock/i, r.stderr);
    assert.doesNotMatch(calls, /(^|\s)git |makepkg|pacman -[SU]/m, calls);
    assert.match(fs.readFileSync(path.join(root, "lib/qshook.sh"), "utf8"), /'TimeoutStartSec=2h'/);
});

test("rebuild --auto removes the build deps it installed (only those, only make/check deps)", () => {
    const { r, calls } = harness();
    assert.equal(r.status, 0, r.stderr + calls);
    assert.match(calls, /^pacman -Rns --noconfirm -- cmake ninja$/m, calls);
    const rm = calls.split("\n").findIndex(l => l.startsWith("pacman -Rns")), up = calls.split("\n").findIndex(l => l.startsWith("pacman -U"));
    assert.ok(rm > up, "removed after the install");
});

test("20-sell: no second rebuild while the background one runs; the comment no longer claims the user build is safe", () => {
    const mod = fs.readFileSync(path.join(root, "modules/20-sell.sh"), "utf8");
    assert.match(mod, /if qsh_rebuilding; then/);
    assert.doesNotMatch(mod, /builds as this user/);
});

test("rebuild --auto: nothing when quickshell already matches Qt; --auto only as root", asUser, () => {
    const { r, calls } = harness({ built: "6.12.1" });
    assert.equal(r.status, 0, r.stderr);
    assert.doesNotMatch(calls, /(^|\s)git |makepkg|pacman -[SU]/m, "same Qt: nothing built");
    const r2 = spawnSync("bash", [path.join(root, "scripts/rebuild-quickshell.sh"), "--auto"], { encoding: "utf8", env: { ...process.env, PATH: "/usr/bin:/bin" } });
    assert.notEqual(r2.status, 0);
});

test("README troubleshooting: a Qt mismatch points to the rebuild (scripts/rebuild-quickshell.sh), never to reinstalling the package — it would install the same old-Qt build (audit 5 R4#7)", () => {
    for (const f of ["README.md", "README.En.md", "README.Zh.md"]) {
        const s = fs.readFileSync(path.join(root, f), "utf8");
        assert.doesNotMatch(s, /pacman -S quickshell\b/, f);
        const trouble = s.split(/\n## /).find(sec => /qs log -c hoangducdt/.test(sec));
        assert.match(trouble, /scripts\/rebuild-quickshell\.sh/, f);
        assert.match(trouble, /journalctl -u hoangducdt-quickshell-rebuild/, f);
    }
});

test("rebuild --auto: upstream's archive server down (HTTP 500, clean install 2026-12-07) → the sources from its GitHub mirror at the commit pinned for the version", () => {
    const ok = harness();
    assert.equal(ok.r.status, 0, ok.r.stderr + ok.calls);
    assert.doesNotMatch(ok.pkgbuild, /quickshell-mirror/);   // upstream reachable: its own archive, its sha256
    const { r, calls, pkgbuild } = harness({ srcFail: true });
    assert.equal(r.status, 0, r.stderr + calls);
    assert.match(pkgbuild, /^source=\("quickshell::git\+https:\/\/github\.com\/quickshell-mirror\/quickshell\.git#commit=4f508be500dea6e5732cc3d50382a0048b17e7b1"\)\nsha256sums=\(SKIP\)\n$/m);
    assert.match(calls, /makepkg --verifysource[\s\S]*makepkg --verifysource[\s\S]*makepkg --noconfirm --cleanbuild/);
    assert.match(calls, /pacman -U/);
    // a version without a pinned commit: no build from an unverified mirror
    const sh = path.join(root, "scripts/rebuild-quickshell.sh");
    assert.equal(spawnSync("bash", [sh, "--mirror-commit", "0.3.2"], { encoding: "utf8" }).stdout.trim(), "4f508be500dea6e5732cc3d50382a0048b17e7b1");
    assert.equal(spawnSync("bash", [sh, "--mirror-commit", "9.9.9"], { encoding: "utf8" }).stdout, "");
    assert.match(fs.readFileSync(sh, "utf8"), /\[ -n "\$commit" \] \|\| \{ echo [^\n]*no mirror commit pinned[^\n]*exit 1; \}/);
});

test("rebuild --auto: a setuid file early in a big package is refused — grep -q stopping early never turns the check around (SIGPIPE under pipefail, SC2337)", () => {
    const many = Array.from({ length: 200000 }, (_, i) => `-rw-r--r-- usr/lib/qt6/qml/Quickshell/f${i}.qml\n`).join("");
    const { r, calls } = harness({ list: "drwxr-xr-x usr\n-rwsr-xr-x usr/bin/quickshell\n" + many + "-rw-r--r-- .PKGINFO\n" });
    assert.notEqual(r.status, 0, calls);
    assert.match(r.stderr, /setuid/);
    assert.doesNotMatch(calls, /pacman -U/);
});

// audit 7 R2#L4: the build ran as nobody — a uid other daemons share, so any of them could read the
// build folder's "unguessable" name in /proc/<pid>/cwd and swap the package before root copies it.
// Now a uid of its own (systemd's dynamic range, no account, no process), nobody only when none is free
test("rebuild --auto: git and makepkg run as a uid no account or process has (audit 7 R2#L4)", () => {
    const nb = spawnSync("id", ["-u", "nobody"], { encoding: "utf8" }).stdout.trim();
    const { r, calls } = harness();
    assert.equal(r.status, 0, r.stderr + calls);
    const uids = [...calls.matchAll(/^setpriv .*--reuid[= ](\d+)/gm)].map(m => +m[1]);
    assert.ok(uids.length > 0, calls);
    for (const u of uids) { assert.notEqual(String(u), nb); assert.ok(u >= 61184 && u <= 65519, String(u)); }
    assert.equal(new Set(uids).size, 1, "one uid for the whole build");
    assert.match(calls, /^chown (\d+):\1 /m);
    // every uid of the range taken: nobody, as before (said in the log)
    const t = harness({ allTaken: true });
    assert.equal(t.r.status, 0, t.r.stderr + t.calls);
    assert.match(t.calls, new RegExp("^setpriv .*--reuid[= ]" + nb + " ", "m"));
});

test("rebuild service: its own /tmp, no /home, no privileges gained (audit 7 R2#L4)", () => {
    const u = spawnSync("bash", ["-c", `. "$T_ROOT/lib/qshook.sh"; qsh_unit_text`], { encoding: "utf8" }).stdout;
    for (const k of ["PrivateTmp=yes", "ProtectHome=yes", "NoNewPrivileges=yes"]) assert.match(u, new RegExp("^" + k + "$", "m"), k);
});

// audit 7 R2#L3: the check root's pacman hook runs had the checkout's path put in by sed — a path with
// | & " ` $ or \ broke the script or ran a command as root. Such a path is refused; others go in as is
test("Qt hook check: a checkout path that could break or run code in root's script is refused (audit 7 R2#L3)", () => {
    const gen = dot => spawnSync("bash", ["-c", `. "$T_ROOT/lib/qshook.sh"; qsh_check_text "$1" "$T_ROOT/scripts/quickshell-qt-check.sh"`, "_", dot], { encoding: "utf8" });
    for (const bad of ['/home/u/a"$(touch /tmp/pwn)"', "/home/u/a|b", "/home/u/a&b", "/home/u/a`id`", "/home/u/a\\b", "/home/u/a$HOME", "rel/path", "/home/u/a\nb"]) {
        const r = gen(bad);
        assert.notEqual(r.status, 0, bad);
        assert.equal(r.stdout, "", bad);
    }
    const ok = gen("/home/u/my dot.files+1");
    assert.equal(ok.status, 0, ok.stderr);
    assert.match(ok.stdout, /Rebuild it: \/home\/u\/my dot\.files\+1\/scripts\/rebuild-quickshell\.sh/);
    assert.doesNotMatch(ok.stdout, /@DOT@/);
    const src = fs.readFileSync(path.join(root, "modules/20-sell.sh"), "utf8") + fs.readFileSync(path.join(root, "lib/doctor.sh"), "utf8");
    assert.doesNotMatch(src, /sed "s\|@DOT@\|/, "no sed with the path in its replacement");
}); 
