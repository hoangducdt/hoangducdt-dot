const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const root = path.join(__dirname, "..");
// the scripts under test are sourced by "$T_ROOT/…" (shell code never carries the path itself: a
// checkout path with " or $ in it would break out of it — CodeQL js/shell-command-injection-from-environment)
process.env.T_ROOT = root;
const E = "\x1b";

// a shell log as `qs log` prints it: colours, the same warning many times
const LOG = [
    `${E}[33m  WARN${E}[0m: ${E}[31mQuickshell was built against Qt 6.12.0 but the system has updated to Qt 6.12.1 without rebuilding the package.`,
    `${E}[32m  INFO${E}[0m: Configuration Loaded`,
    `${E}[33m  WARN${E}[97m qml${E}[0m: Binding loop on width`,
    `${E}[31m ERROR${E}[97m qml${E}[0m: TypeError: x is null`,
    `${E}[33m  WARN${E}[97m qml${E}[0m: Binding loop on width`,
    `${E}[33m  WARN${E}[97m qml${E}[0m: Binding loop on width`,
    `${E}[32m  INFO${E}[97m qml${E}[0m: fine`,
].join("\n") + "\n";

function sandbox({ niri = true, qs = true, sell = true, log = LOG, built = "6.12.0", qt = "6.12.1-1.1" } = {}) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-doc-"));
    // the shell installed (its checkout) — left out: another shell is used (4.24)
    if (sell) { fs.mkdirSync(path.join(d, ".local/share/hoangducdt-sell"), { recursive: true }); fs.writeFileSync(path.join(d, ".local/share/hoangducdt-sell/shell.qml"), ""); }
    const bin = path.join(d, "bin"); fs.mkdirSync(bin);
    fs.mkdirSync(path.join(d, ".config/niri"), { recursive: true }); fs.writeFileSync(path.join(d, ".config/niri/config.kdl"), "");
    fs.writeFileSync(path.join(d, "qs.log"), log);
    // the quickshell binary (the Qt it was built on among its strings) and the qt6-base installed
    fs.writeFileSync(path.join(d, "quickshell"), Buffer.concat([Buffer.from([0x7f, 0x45, 0, 1]), Buffer.from("x\0" + built + "\0Qt\0")]));
    fs.writeFileSync(path.join(bin, "pacman"), `#!/bin/sh\necho "qt6-base ${qt}"\n`, { mode: 0o755 });
    if (qs) fs.writeFileSync(path.join(bin, "qs"), `#!/bin/sh\ncase "$1" in list) echo "  Process ID: 4242" ;; log) cat "$HOME/qs.log" ;; esac\n`, { mode: 0o755 });
    if (niri) fs.writeFileSync(path.join(bin, "niri"), "#!/bin/sh\necho 'DEBUG x'; exit 0\n", { mode: 0o755 });
    // only these commands (and the basic tools): a missing qs / niri really is missing
    for (const c of ["bash", "sh", "sed", "grep", "sort", "uniq", "head", "cut", "awk", "cat", "timeout", "tr", "readlink"]) {
        const p = spawnSync("bash", ["-c", "command -v " + c], { encoding: "utf8" }).stdout.trim();
        if (p) fs.symlinkSync(p, path.join(bin, c));
    }
    const call = fn => spawnSync(path.join(bin, "bash"), ["-c", `. "$T_ROOT/lib/i18n.sh"; . "$T_ROOT/lib/doctor.sh"; ${fn}`], { encoding: "utf8", env: { PATH: bin, HOME: d, DOT: root, T_ROOT: root, DOT_LANG: "vi", DOCTOR_QS_BIN: path.join(d, "quickshell"), DOCTOR_ROOT: path.join(d, "sysroot") } });
    return { d, call, done: () => fs.rmSync(d, { recursive: true, force: true }) };
}

test("doctor_digest: colours gone, WARN/ERROR only, duplicates counted, most frequent first", () => {
    const s = sandbox();
    try {
        const r = s.call(`doctor_digest < "$HOME/qs.log"`);
        assert.equal(r.status, 0, r.stderr);
        const lines = r.stdout.trim().split("\n");
        assert.equal(lines.length, 3, r.stdout);
        assert.match(lines[0], /^\s*3× WARN qml: Binding loop on width$/);
        assert.ok(!r.stdout.includes(E), "no escape codes");
        assert.ok(!/INFO/.test(r.stdout));
    } finally { s.done(); }
});

test("--doctor: shell running and loaded, niri valid; Quickshell built on another Qt → failed, with the fix", () => {
    const s = sandbox();
    try {
        const r = s.call("doctor_main");
        assert.equal(r.status, 1, r.stdout + r.stderr);
        assert.match(r.stdout, /✓ niri validate/);
        assert.match(r.stdout, /✓ .*4242/);
        assert.match(r.stdout, /✓ .*Configuration Loaded/);
        assert.match(r.stdout, /✗ .*Qt[\s\S]*rebuild-quickshell\.sh/);
        assert.match(r.stdout, /3× WARN qml: Binding loop/);
        assert.doesNotMatch(r.stdout, /DEBUG/);
    } finally { s.done(); }
});

// the binary on disk is what counts, not the log of a shell started before quickshell was rebuilt
// (its "built against Qt" line stays until that shell restarts)
test("--doctor: Quickshell rebuilt on the system's Qt (an older shell's log still warns) is ✓", () => {
    const s = sandbox({ built: "6.12.1", log: LOG.split("\n").filter(l => !/ERROR/.test(l)).join("\n") });
    try {
        const r = s.call("doctor_main");
        assert.doesNotMatch(r.stdout, /rebuild-quickshell/, r.stdout);
        assert.match(r.stdout, /✓ .*Qt/);
    } finally { s.done(); }
});

test("--doctor: a clean log is all ✓ (exit 0); no qs / niri is said, not a crash", () => {
    let s = sandbox({ log: `${E}[32m  INFO${E}[0m: Configuration Loaded\n`, built: "6.12.1" });
    try {
        const r = s.call("doctor_main");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.doesNotMatch(r.stdout, /✗/);
    } finally { s.done(); }
    s = sandbox({ niri: false, qs: false });
    try {
        const r = s.call("doctor_main");
        assert.equal(r.status, 1, r.stdout + r.stderr);
        assert.match(r.stdout, /không có niri/);
        assert.match(r.stdout, /không có qs/);
        assert.equal(r.stderr, "");
    } finally { s.done(); }
});

// 4.22 (VM): installed without the shell part (another shell), --doctor said ✗ no qs and ✗ SDDM
// not enabled — both expected then. Without the shell's checkout its rows are left out.
test("--doctor: the shell left out (another shell) — no shell / SDDM rows, nothing failed", () => {
    const s = sandbox({ qs: false, sell: false });
    try {
        fs.writeFileSync(path.join(s.d, "bin/systemctl"), "#!/bin/sh\ncase \"$*\" in *NetworkManager*) exit 0 ;; *is-enabled*) exit 1 ;; esac\nexit 0\n", { mode: 0o755 });
        const r = s.call("doctor_main");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.doesNotMatch(r.stdout, /không có qs|SDDM/);
        assert.match(r.stdout, /Không cài shell Hoàng Đức Sell/);
    } finally { s.done(); }
});

test("--doctor: the system rows — login screen, network, failed units, fstab (5.5 A9)", () => {
    const s = sandbox({ qs: true, niri: true });
    try {
        const bin = path.join(s.d, "bin");
        fs.writeFileSync(path.join(bin, "systemctl"), '#!/bin/sh\ncase "$*" in "is-enabled sddm.service") exit 1 ;; "is-enabled NetworkManager.service") exit 0 ;; *--user*--failed*) echo "broken.service loaded failed failed X" ;; *--failed*) ;; *) exit 1 ;; esac\n', { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "findmnt"), '#!/bin/sh\necho "2 parse errors, 0 errors, 0 warnings"\n', { mode: 0o755 });
        for (const c of ["paste"]) { const p = spawnSync("bash", ["-c", "command -v " + c], { encoding: "utf8" }).stdout.trim(); if (p) fs.symlinkSync(p, path.join(bin, c)); }
        fs.writeFileSync(path.join(s.d, "fstab"), "x\n");
        fs.mkdirSync(path.join(s.d, "etc/pacman.d"), { recursive: true }); fs.writeFileSync(path.join(s.d, "etc/pacman.d/mirrorlist.pacnew"), "");
        for (const c of ["find"]) { const p = spawnSync("bash", ["-c", "command -v " + c], { encoding: "utf8" }).stdout.trim(); if (p && !fs.existsSync(path.join(bin, c))) fs.symlinkSync(p, path.join(bin, c)); }
        const r = spawnSync(path.join(bin, "bash"), ["-c", `. "$T_ROOT/lib/i18n.sh"; . "$T_ROOT/lib/doctor.sh"; row() { printf '%s %s\\n' "$1" "$2"; }; doctor_system`], { encoding: "utf8", env: { PATH: bin, HOME: s.d, DOT: root, T_ROOT: root, DOT_LANG: "vi", DOCTOR_FSTAB: path.join(s.d, "fstab"), DOCTOR_ETC: path.join(s.d, "etc") } });
        const out = r.stdout;
        assert.match(out, /^no SDDM chưa bật/m);
        assert.match(out, /^ok Mạng: NetworkManager bật/m);
        assert.match(out, /^ok Không unit hệ thống nào lỗi/m);
        assert.match(out, /^no Unit người dùng lỗi: broken\.service/m);
        assert.match(out, /^no fstab có 2 lỗi cú pháp/m);
        assert.match(out, /^no Tệp cấu hình mới của gói chờ gộp: .*mirrorlist\.pacnew/m);   // 5.6 B2
    } finally { s.done(); }
});

test("--report: host, user, home path, IP / MAC addresses and secrets masked; project names kept (5.6 B4)", () => {
    const text = "desk-7 user alice at /home/alice/x 192.168.1.20 aa:bb:cc:dd:ee:ff password hunter2 alice-dot alice@desk-7\n";
    const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/i18n.sh"; DOT="$T_ROOT"; . "$T_ROOT/lib/report.sh"; report_mask`], { input: text, encoding: "utf8", env: { ...process.env, HOME: "/home/alice", DOT_REPORT_HOST: "desk-7", DOT_REPORT_USER: "alice" } });
    const out = r.stdout;
    for (const leak of ["desk-7 ", "/home/alice", "192.168.1.20", "aa:bb:cc", "hunter2", " alice "]) assert.ok(!out.includes(leak), leak + " in: " + out);
    assert.match(out, /alice-dot/, "a name with the user's word inside stays");
    assert.match(out, /~\/x/);
    assert.match(fs.readFileSync(path.join(root, "install.sh"), "utf8"), /--report\) # shellcheck source=lib\/report\.sh/);
});

// audit 4 R2#8: the report kept the machine-id (in /boot/<machine-id>/… initramfs paths) — "should
// be considered confidential" (machine-id(5)) — and UUIDs, IPv6, monitor serials
test("--report masks machine-id, UUIDs, IPv6 and 0x serials", () => {
    const text = "initrd /boot/0123456789abcdef0123456789abcdef/6.18/initramfs\nUUID=3f2c8a1e-9b7d-4e21-8c3a-5d6f7e8a9b0c /mnt/x\n" +
        "inet6 fe80::aaaa:bbbb:cccc:dddd/64 and 2001:db8::42\nMonitor serial 0x0000A1B2\nproject hoangducdt-sell 4.19 v6.12.1 ok at 2026-12-05 15:30:45\n";
    const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/i18n.sh"; DOT="$T_ROOT"; . "$T_ROOT/lib/report.sh"; report_mask`], { input: text, encoding: "utf8", env: { ...process.env, HOME: "/home/alice", DOT_REPORT_HOST: "desk-7", DOT_REPORT_USER: "alice" } });
    for (const secret of ["0123456789abcdef0123456789abcdef", "3f2c8a1e-9b7d", "fe80::aaaa", "2001:db8::42", "0x0000A1B2"]) assert.ok(!r.stdout.includes(secret), secret + "\n" + r.stdout);
    assert.match(r.stdout, /hoangducdt-sell 4\.19 v6\.12\.1 ok at 2026-12-05 15:30:45/);
});

// audit 4 R3#L1: a machine set up before the background rebuild (dot ccef0dc) kept the old hook and no
// service — --doctor said all was fine. The root copies are compared with this checkout's scripts.
test("--doctor: the Qt hook's root copies older than this checkout → hint --update", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-dqh-"));
    try {
        const lib = path.join(d, "usr/local/lib/hoangducdt-dot"), hooks = path.join(d, "etc/pacman.d/hooks"), units = path.join(d, "etc/systemd/system");
        for (const x of [lib, hooks, units]) fs.mkdirSync(x, { recursive: true });
        fs.writeFileSync(path.join(hooks, "hoangducdt-quickshell-qt.hook"), "[Trigger]\n");
        const fresh = () => {
            fs.writeFileSync(path.join(lib, "rebuild-quickshell.sh"), fs.readFileSync(path.join(root, "scripts/rebuild-quickshell.sh")));
            fs.writeFileSync(path.join(lib, "quickshell-qt-check.sh"), fs.readFileSync(path.join(root, "scripts/quickshell-qt-check.sh"), "utf8").replace(/@DOT@/g, root));
            const gen = f => spawnSync("bash", ["-c", `. "$T_ROOT/lib/qshook.sh"; ${f}`], { encoding: "utf8" }).stdout;
            fs.writeFileSync(path.join(units, "hoangducdt-quickshell-rebuild.service"), gen("qsh_unit_text"));
            fs.writeFileSync(path.join(hooks, "hoangducdt-quickshell-qt.hook"), gen("qsh_hook_text"));
        };
        const call = () => spawnSync("bash", ["-c", `. "$T_ROOT/lib/i18n.sh"; DOT="$T_ROOT"; . "$T_ROOT/lib/doctor.sh"; qs_hook_stale`], { encoding: "utf8", env: { ...process.env, DOCTOR_ROOT: d } }).stdout.trim();
        fresh(); assert.equal(call(), "");
        fs.writeFileSync(path.join(lib, "rebuild-quickshell.sh"), "# old\n"); assert.match(call(), /rebuild-quickshell\.sh/);
        fresh(); fs.rmSync(path.join(units, "hoangducdt-quickshell-rebuild.service")); assert.match(call(), /hoangducdt-quickshell-rebuild\.service/);
        // the hook and the unit themselves, not only the scripts: a hook without "Target = quickshell-git",
        // a unit without the build's limits are stale too (audit 5 R3#13)
        fresh(); fs.writeFileSync(path.join(hooks, "hoangducdt-quickshell-qt.hook"), fs.readFileSync(path.join(hooks, "hoangducdt-quickshell-qt.hook"), "utf8").replace("Target = quickshell-git\n", ""));
        assert.match(call(), /hoangducdt-quickshell-qt\.hook/);
        fresh(); fs.writeFileSync(path.join(units, "hoangducdt-quickshell-rebuild.service"), fs.readFileSync(path.join(units, "hoangducdt-quickshell-rebuild.service"), "utf8").replace("TimeoutStartSec=2h\n", ""));
        assert.match(call(), /hoangducdt-quickshell-rebuild\.service/);
        // audit 6 R3#M4: written from another checkout (~/dotfiles), checked from this one: not stale —
        // only the folder put in for @DOT@ differs; a change elsewhere in it still is
        fresh(); const chk = path.join(lib, "quickshell-qt-check.sh");
        const other = fs.mkdtempSync(path.join(os.tmpdir(), "hd-other-"));
        fs.writeFileSync(chk, fs.readFileSync(path.join(root, "scripts/quickshell-qt-check.sh"), "utf8").replace(/@DOT@/g, other));
        assert.equal(call(), "");
        // audit 10 R1#2: a check naming the root copy the installer ran from (/run/hoangducdt-dot.XXXXXX, gone
        // once it ended) or any folder that is gone: stale — its "Rebuild it:" path leads nowhere
        for (const gone of ["/run/hoangducdt-dot.Ab3xYz", path.join(other, "gone")]) {
            fs.writeFileSync(chk, fs.readFileSync(path.join(root, "scripts/quickshell-qt-check.sh"), "utf8").replace(/@DOT@/g, gone));
            assert.match(call(), /quickshell-qt-check\.sh/, gone);
        }
        fs.rmSync(other, { recursive: true, force: true });
        fs.writeFileSync(chk, fs.readFileSync(path.join(root, "scripts/quickshell-qt-check.sh"), "utf8").replace(/@DOT@/g, "/home/u/dotfiles"));
        fs.writeFileSync(chk, fs.readFileSync(chk, "utf8").replace("Rebuild it:", "Rebuild:"));
        assert.match(call(), /quickshell-qt-check\.sh/);
        fs.rmSync(path.join(hooks, "hoangducdt-quickshell-qt.hook")); assert.equal(call(), "", "no hook (another installer / none): nothing to say");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 10 R1#2: the module wrote root's check (and showed its message) with the root copy's path, gone
// once the install ended — the user's checkout (DOT_REPO) is the one to name
test("20-sell: the Qt check and its message name the user's checkout, not the root copy (audit 10 R1#2)", () => {
    const m = fs.readFileSync(path.join(root, "modules/20-sell.sh"), "utf8");
    assert.match(m, /qsh_check_text "\$\{DOT_REPO:-\$DOT\}"/);
    assert.doesNotMatch(m, /msg="\$\{msg\/\/@DOT@\/"\$DOT"\}"/);
    assert.equal((m.match(/msg="\$\{msg\/\/@DOT@\/"\$\{DOT_REPO:-\$DOT\}"\}"/g) || []).length, 2);
});

// audit 5 R3#6: from a TTY / ssh (no WAYLAND_DISPLAY), `qs list -c` keeps only the instances of this
// display — none: --doctor said "the shell is not running" (and skipped its log) right when the
// desktop is broken and the user is on a TTY. --any-display for list and log (and --update's
// list/kill).
test("--doctor from a TTY (no WAYLAND_DISPLAY): the running shell is found (qs --any-display) (audit 5 R3#6)", () => {
    const s = sandbox({ log: `${E}[32m  INFO${E}[0m: Configuration Loaded\n`, built: "6.12.1" });
    try {
        fs.writeFileSync(path.join(s.d, "bin/qs"), `#!/bin/sh
any=0; for a; do [ "$a" = --any-display ] && any=1; done
[ -n "$WAYLAND_DISPLAY" ] || [ $any = 1 ] || { echo "No running instances"; exit 0; }
case "$1" in list) echo "  Process ID: 4242" ;; log) cat "$HOME/qs.log" ;; esac
`, { mode: 0o755 });
        const r = s.call("doctor_main");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.match(r.stdout, /✓ .*4242/);
        assert.match(r.stdout, /✓ .*Configuration Loaded/);
        const upd = fs.readFileSync(path.join(root, "lib/update.sh"), "utf8");
        assert.match(upd, /qs list --any-display -c "\$UPD_CFG"/);
        assert.match(upd, /qs kill --any-display -c "\$UPD_CFG"/);
    } finally { s.done(); }
});

// audit 11 R4#1: the DNS picked never reached systemd-resolved, and nothing said so — the doctor reads
// resolved's own global servers when the installer's DNS file is there
test("--doctor: the DNS picked is in systemd-resolved, or said not applied", () => {
    const s = sandbox({ qs: true, niri: true });
    try {
        const bin = path.join(s.d, "bin");
        const conf = path.join(s.d, "dns.conf"); fs.writeFileSync(conf, "[Resolve]\nDNS=1.1.1.1#cloudflare-dns.com\n");
        const run = global => {
            fs.writeFileSync(path.join(bin, "resolvectl"), `#!/bin/sh\n[ "$1" = dns ] && printf 'Global:${global}\\nLink 2 (enp5s0):\\n'\n`, { mode: 0o755 });
            return spawnSync(path.join(bin, "bash"), ["-c", `. "$T_ROOT/lib/i18n.sh"; . "$T_ROOT/lib/doctor.sh"; row() { printf '%s %s\\n' "$1" "$2"; }; doctor_system`], { encoding: "utf8", env: { PATH: bin, HOME: s.d, DOT: root, T_ROOT: root, DOT_LANG: "vi", DOCTOR_RESOLVED_DNS: conf, DOCTOR_ETC: path.join(s.d, "etc") } }).stdout;
        };
        assert.match(run(""), /^no DNS đã chọn chưa áp dụng/m);
        assert.match(run(" 1.1.1.1#cloudflare-dns.com 1.0.0.1#cloudflare-dns.com"), /^ok DNS: 1\.1\.1\.1#cloudflare-dns\.com/m);
        fs.rmSync(conf);
        assert.doesNotMatch(run(""), /DNS/, "no DNS of the installer's: no row");
    } finally { s.done(); }
});
