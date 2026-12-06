const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const { asUser } = require("./lib/asuser.js");
const root = path.join(__dirname, "..");

// install.sh with a fake graphical front-end (`qs`), fake modules, dry-run, isolated HOME/runtime dir
function sandbox(qsBody) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-ins-"));
    const bin = path.join(d, "bin"), m = path.join(d, "modules"), run = path.join(d, "run");
    fs.mkdirSync(bin); fs.mkdirSync(m); fs.mkdirSync(run, { mode: 0o700 });
    fs.writeFileSync(path.join(m, "10-base.sh"), "# title: Base\n# desc: d\n# default: on\n# group: G\n# required: yes\nmain() {\n for i in 1 2 3 4 5 6 7 8 9 10; do echo line-$i; sleep 0.05; done\n}\n");
    fs.writeFileSync(path.join(bin, "qs"), "#!/bin/bash\nR=\"$DOT_INSTALLER_RUN\"\n" + qsBody + "\n", { mode: 0o755 });
    for (const c of ["cage", "fc-list"]) fs.writeFileSync(path.join(bin, c), "#!/bin/sh\necho 'JetBrainsMono Nerd Material Symbols'\n", { mode: 0o755 });
    const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, XDG_RUNTIME_DIR: run, WAYLAND_DISPLAY: "fake", DOT_LANG: "vi", DOT_MODULES: m, DOT_LOGS: path.join(d, "logs") };
    const go = () => spawnSync("bash", [path.join(root, "install.sh"), "--dry-run"], { encoding: "utf8", env, timeout: 20000 });
    return { d, run, go };
}

test("install.sh: a front-end that dies before choosing doesn't leave the installer waiting forever", asUser, () => {
    const s = sandbox('touch "$R/ready"; exit 1');
    try {
        const r = s.go();
        assert.notEqual(r.signal, "SIGTERM", "timed out: " + r.stdout);
        assert.match(r.stdout, /Giao diện đã đóng/);
        assert.deepEqual(fs.readdirSync(s.run).filter(f => !f.endsWith(".gui.log")), []);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("install.sh: the install finishes even if the front-end dies mid-way; the result is printed on the TTY", asUser, () => {
    const s = sandbox('touch "$R/ready"; printf "base\\n@end\\n" > "$R/select"; head -n 2 "$R/events" > /dev/null; exit 0');
    try {
        const r = s.go();
        assert.equal(r.status, 0, r.stdout + r.stderr);
        const log = fs.readFileSync(path.join(s.d, "logs/install-latest.log"), "utf8");
        assert.match(log, /line-10/);
        assert.match(r.stdout, /install-latest\.log/);
        assert.match(r.stdout, /Cài xong/);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("install.sh: 'Thử lại phần lỗi' — after the run the window can send the failed parts again; the second run's result counts", asUser, () => {
    const s = sandbox('touch "$R/ready"; printf "base,flaky\\n@end\\n" > "$R/select"; cat "$R/events" > "$R/ev1"; printf "flaky\\n@end\\n" > "$R/select"; cat "$R/events" > "$R/ev2"; cp "$R/ev1" "$R/ev2" "$HOME/"; exit 0');
    try {
        fs.writeFileSync(path.join(s.d, "modules/20-flaky.sh"), '# title: Flaky\n# desc: d\n# default: on\n# group: G\nmain() { [ -e "$HOME/tried" ] && { echo second-ok; return 0; }; touch "$HOME/tried"; echo first-fail; return 1; }\n');
        const r = s.go();
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.match(fs.readFileSync(path.join(s.d, "ev1"), "utf8"), /@module flaky fail 1[\s\S]*@done fail flaky/);
        const ev2 = fs.readFileSync(path.join(s.d, "ev2"), "utf8");
        assert.match(ev2, /second-ok/);
        assert.match(ev2, /@done ok/);
        assert.match(r.stdout, /Có phần bị lỗi: flaky[\s\S]*Cài xong\./);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("preflight: no network is said plainly; a desktop already installed is found (audit R4#1, #3)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-pre-"));
    try {
        fs.writeFileSync(path.join(d, "pacman"), "#!/bin/sh\necho gnome-shell\n", { mode: 0o755 });
        fs.symlinkSync("/usr/lib/systemd/system/gdm.service", path.join(d, "dm"));
        const run = (cmd, env) => spawnSync("bash", ["-c", `. "${root}/lib/preflight.sh"; ${cmd}`], { encoding: "utf8", env: { ...process.env, PATH: d + ":" + process.env.PATH, ...env } });
        assert.equal(run("existing_desktop", { DOT_DM_LINK: path.join(d, "dm") }).stdout.trim(), "gdm.service · gnome-shell");
        assert.equal(run("net_ok && echo up || echo down", { DOT_NET_HOSTS: "http://127.0.0.1:9" }).stdout.trim(), "down");
        const src = fs.readFileSync(path.join(root, "install.sh"), "utf8");
        assert.match(src, /net_ok \|\|/);
        assert.match(src, /existing_desktop/);
        assert.match(src, /pacman -Syu --needed --noconfirm/);
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("preflight: quickshell-git already installed is named before anything is installed — kept, never a stop (R3#5, 4.25)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-pre-"));
    try {
        const run = (pkgs) => {
            fs.writeFileSync(path.join(d, "pacman"), `#!/bin/sh\nfor p in ${pkgs}; do for a in "$@"; do [ "$a" = "$p" ] && echo "$p"; done; done\nexit 0\n`, { mode: 0o755 });
            return spawnSync("bash", ["-c", `. "${root}/lib/preflight.sh"; qs_git`], { encoding: "utf8", env: { ...process.env, PATH: d + ":" + process.env.PATH } }).stdout.trim();
        };
        assert.equal(run("quickshell-git"), "quickshell-git");
        assert.equal(run("quickshell"), "");
        const src = fs.readFileSync(path.join(root, "install.sh"), "utf8");
        assert.match(src, /qs_git/);
        const line = src.split("\n").find(l => /\$qsdev/.test(l) && /say/.test(l));
        assert.ok(line, "said");
        assert.doesNotMatch(line, /exit/, "quickshell-git is supported (QS_BUILD): no stop");
    } finally { fs.rmSync(d, { recursive: true }); }
});

// 4.7 R4: `install.sh --dry-run` on a fresh machine (no quickshell/cage yet: dry-run installs nothing)
// says the graphical installer needs them and goes to the text one — no "could not open" error
test("install.sh --dry-run without quickshell/cage: the text installer, no front-end error", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-ins-"));
    try {
        // a PATH with everything this machine has except the front-end's programs
        const bin = path.join(d, "bin"), run = path.join(d, "run");
        fs.mkdirSync(bin); fs.mkdirSync(run, { mode: 0o700 });
        const skip = new Set(["qs", "quickshell", "cage"]);
        for (const dir of ["/usr/bin", "/bin"]) {
            if (!fs.existsSync(dir)) continue;
            for (const f of fs.readdirSync(dir)) if (!skip.has(f)) try { fs.symlinkSync(path.join(dir, f), path.join(bin, f)); } catch { /* /bin = /usr/bin */ }
        }
        const m = path.join(d, "modules"); fs.mkdirSync(m);
        fs.writeFileSync(path.join(m, "10-base.sh"), "# title: Base\n# desc: d\n# default: on\n# group: G\n# required: yes\nmain() { :; }\n");
        const env = { PATH: bin, HOME: d, XDG_RUNTIME_DIR: run, DOT_LANG: "vi", DOT_MODULES: m, DOT_LOGS: path.join(d, "logs") };
        const r = spawnSync("bash", [path.join(root, "install.sh"), "--dry-run"], { encoding: "utf8", env, input: "q\n", timeout: 20000 });
        assert.notEqual(r.signal, "SIGTERM", "timed out: " + r.stdout);
        assert.doesNotMatch(r.stdout + r.stderr, /không mở được/);
        assert.match(r.stdout, /chạy thử/);
        assert.match(r.stdout, /Đã huỷ/, "the text installer ran: " + r.stdout + r.stderr);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// 4.7 R4: the text installer marks Windows partitions as the graphical one does (mount one only once
// Windows Fast Startup is off), and "auto" says it leaves them out
test("tui: the drive list marks Windows (NTFS) partitions", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-tui-"));
    try {
        const bin = path.join(d, "bin"), m = path.join(d, "modules");
        fs.mkdirSync(bin); fs.mkdirSync(m);
        fs.writeFileSync(path.join(bin, "lsblk"), `#!/bin/sh\ncat <<'J'\n{"blockdevices":[{"name":"sda1","uuid":"AAAA","label":"Win","fstype":"ntfs","size":"200G","mountpoint":null,"type":"part"},\n {"name":"sdb1","uuid":"DDDD","label":"Data","fstype":"ext4","size":"1T","mountpoint":null,"type":"part"}]}\nJ\n`, { mode: 0o755 });
        fs.writeFileSync(path.join(m, "72-drives.sh"), "# title: Drives\n# desc: d\n# default: on\n# group: G\n# option: DRIVES | drives | auto | O can gan\nmain() { :; }\n");
        const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, DOT_LANG: "vi", DOT_MODULES: m, DOT_LOGS: path.join(d, "logs") };
        const r = spawnSync("bash", [path.join(root, "lib/tui.sh"), "--run", "drives", "--dry-run"], { encoding: "utf8", env, input: "-\n", timeout: 20000 });
        const lines = r.stdout.split("\n");
        const win = lines.findIndex(l => l.includes("AAAA")), data = lines.findIndex(l => l.includes("DDDD"));
        assert.ok(win >= 0 && data >= 0, r.stdout + r.stderr);
        assert.match(lines[win] + lines[win + 1], /Windows/);
        assert.doesNotMatch(lines[data], /Windows/);
        assert.match(r.stdout, /trừ phân vùng Windows/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("preflight system_check: not CachyOS / niri too old stop; no linux-cachyos, limine, btrfs, snapper are warned", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-sc-"));
    try {
        const bin = path.join(d, "bin"), osr = path.join(d, "os-release"); fs.mkdirSync(bin);
        const w = (n, b) => fs.writeFileSync(path.join(bin, n), "#!/bin/sh\n" + b + "\n", { mode: 0o755 });
        const set = ({ id = "cachyos", pkgs = "linux-cachyos limine snapper", fs: fst = "btrfs", niri = "26.04-1" }) => {
            fs.writeFileSync(osr, `NAME="X"\nID=${id}\n`);
            w("pacman", `case "$1" in -Qq) printf '%s\\n' ${pkgs};; -Q) [ -n "${niri}" ] && echo "niri ${niri}" || exit 1;; -Si) exit 1;; esac`);
            w("findmnt", `echo ${fst}`);
            w("vercmp", `[ "$1" = "$2" ] && { echo 0; exit; }; [ "$(printf '%s\\n%s\\n' "$1" "$2" | sort -V | head -n1)" = "$1" ] && echo -1 || echo 1`);
        };
        const run = () => spawnSync("bash", ["-c", `. "${root}/lib/preflight.sh"; system_check`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT_OS_RELEASE: osr } }).stdout.trim();
        set({});
        assert.equal(run(), "", "CachyOS No Desktop as expected: nothing");
        set({ id: "arch", pkgs: "", fs: "ext4", niri: "25.08-1" });
        const out = run().split("\n").map(l => l.split("\t"));
        assert.deepEqual(out.map(l => l[0]), ["stop", "warn", "warn", "warn", "stop"], run());
        assert.equal(out[0][2], "arch"); assert.equal(out[3][2], "ext4"); assert.equal(out[4][2], "25.08-1");
        set({ pkgs: "linux-cachyos limine" });
        assert.match(run(), /^warn\tChưa có snapper/);
        const sh = fs.readFileSync(path.join(root, "install.sh"), "utf8");
        assert.match(sh, /DOT_PREFLIGHT:-\}" != warn/, "DOT_PREFLIGHT=warn goes on anyway");
        assert.match(sh, /\[ \$stops = 0 \] \|\| \{ say .*exit 1; \}/, "every stop said, then nothing installed");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("preflight machine_check: too little room stops; low memory, a laptop on battery, BIOS boot are warned (5.5 A6)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-mc-"));
    try {
        const bin = path.join(d, "bin"), proc = path.join(d, "proc"), sys = path.join(d, "sys");
        for (const x of [bin, proc, path.join(sys, "class/power_supply/BAT0"), path.join(sys, "firmware/efi")]) fs.mkdirSync(x, { recursive: true });
        const df = kb => fs.writeFileSync(path.join(bin, "df"), `#!/bin/sh\necho "Filesystem 1024-blocks Used Available Capacity Mounted"\necho "/dev/x 100 1 ${kb} 1% /"\n`, { mode: 0o755 });
        const run = () => spawnSync("bash", ["-c", `. "${root}/lib/preflight.sh"; machine_check`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT_PROC: proc, DOT_SYS: sys } }).stdout;
        fs.writeFileSync(path.join(proc, "meminfo"), "MemTotal: 32000000 kB\n");
        fs.writeFileSync(path.join(sys, "class/power_supply/BAT0/status"), "Charging\n"); fs.writeFileSync(path.join(sys, "class/power_supply/BAT0/capacity"), "20\n");
        df(200 * 1048576);
        assert.equal(run(), "", "a fine machine: nothing");
        df(9 * 1048576);
        fs.writeFileSync(path.join(proc, "meminfo"), "MemTotal: 2000000 kB\n");
        fs.writeFileSync(path.join(sys, "class/power_supply/BAT0/status"), "Discharging\n");
        fs.rmSync(path.join(sys, "firmware/efi"), { recursive: true });
        const out = run().trim().split("\n").map(l => l.split("\t"));
        assert.deepEqual(out.map(l => l[0]), ["stop", "warn", "warn", "warn"]);
        assert.deepEqual(out.map(l => l[2] ?? ""), ["9", "2", "20", ""]);
        assert.match(fs.readFileSync(path.join(root, "install.sh"), "utf8"), /done < <\(machine_check; system_check\)/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("AUR review is asked, not left to be found (4.27): once, on the TTY before the window opens; yes = read now + the option's default; no = kept; answered once → never again", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-aurq-"));
    try {
        const tty = path.join(d, "tty"), mark = path.join(d, "reviewed");
        const ask = (answer, extra = {}) => {
            fs.writeFileSync(tty, answer);
            return spawnSync("bash", ["-c", `. "${root}/lib/i18n.sh"; . "${root}/lib/preflight.sh"; aur_review_ask; echo "AUR_REVIEW=\${AUR_REVIEW-unset}"`],
                { encoding: "utf8", env: { ...process.env, HOME: d, XDG_STATE_HOME: path.join(d, "state"), DOT_LANG: "en", TERM: "xterm", DOT_TTY: tty, AUR_REVIEW_CMD: `touch ${mark}`, ...extra } });
        };
        let r = ask("\n");
        assert.match(r.stdout, /nobody vets[\s\S]*\[Y\/n\][\s\S]*AUR_REVIEW=yes/, "Enter = yes");
        assert.ok(fs.existsSync(mark), "the PKGBUILDs read now");
        fs.rmSync(mark);
        r = ask("n\n");
        assert.match(r.stdout, /AUR_REVIEW=no/);
        assert.ok(!fs.existsSync(mark));
        // answered in an earlier install (options.env): not asked again
        fs.mkdirSync(path.join(d, "state/hoangducdt-dot"), { recursive: true });
        fs.writeFileSync(path.join(d, "state/hoangducdt-dot/options.env"), "AUR_REVIEW=no\n");
        r = ask("y\n");
        assert.doesNotMatch(r.stdout, /\[Y\/n\]/);
        assert.match(r.stdout, /AUR_REVIEW=unset/);
        // given beforehand: not asked
        fs.rmSync(path.join(d, "state"), { recursive: true });
        r = ask("y\n", { AUR_REVIEW: "no" });
        assert.doesNotMatch(r.stdout, /\[Y\/n\]/);
        // the front-ends' default follows the answer; nobody asked (--all, --config) → no
        const def = (e) => spawnSync("bash", [path.join(root, "engine/run.sh"), "--options"], { encoding: "utf8", env: { ...process.env, HOME: d, DOT_LANG: "vi", ...e } }).stdout
            .split("\n").find(l => l.split("\t")[1] === "AUR_REVIEW").split("\t")[3];
        assert.equal(def({ AUR_REVIEW: "yes" }), "yes");
        assert.equal(def({ AUR_REVIEW: "" }), "no");
        // asked in the interactive installs only, before the front-end starts
        const src = fs.readFileSync(path.join(root, "install.sh"), "utf8");
        assert.match(src, /case "\$MODE" in auto\|gui\|tui\) aur_review_ask ;; esac/);
        assert.ok(src.indexOf("aur_review_ask ;;") < src.indexOf('qs -p "$DOT/installer"'));
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});
