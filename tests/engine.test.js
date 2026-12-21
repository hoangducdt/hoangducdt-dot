const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const { asUser } = require("./lib/asuser.js");
const { escRe } = require("./lib/escre.js");
const root = path.join(__dirname, "..");
// the scripts under test are sourced by "$T_ROOT/…" (shell code never carries the path itself: a
// checkout path with " or $ in it would break out of it — CodeQL js/shell-command-injection-from-environment)
process.env.T_ROOT = root;

function fakeMods() {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-eng-"));
    const m = path.join(d, "modules"); fs.mkdirSync(m);
    const mod = (name, hdr, body) => fs.writeFileSync(path.join(m, name), hdr + "\nmain() {\n" + body + "\n}\n");
    mod("10-base.sh", "# title: Base\n# desc: always\n# default: on\n# group: Hệ thống\n# required: yes", 'echo base-ran; progress 1 2 half');
    mod("20-opt.sh", "# title: Opt\n# desc: optional\n# default: off\n# group: Apps", 'echo opt-ran');
    mod("30-auto.sh", "# title: Auto\n# desc: auto\n# default: auto\n# group: Hệ thống\ndetect() { [ -n \"${FAKE_DETECT:-}\" ]; }", 'echo auto-ran');
    mod("40-bad.sh", "# title: Bad\n# desc: fails\n# default: on\n# group: Apps", 'echo bad; return 3');
    return { d, m, env: { ...process.env, DOT_MODULES: m, HOME: d, DOT_LOGS: path.join(d, "logs") } };
}
const eng = (env, ...a) => spawnSync("bash", [path.join(root, "engine/run.sh"), ...a], { encoding: "utf8", env });

test("engine --list: headers, defaults (auto via detect), required flag", () => {
    const s = fakeMods();
    try {
        let rows = eng(s.env, "--list").stdout.trim().split("\n").map(l => l.split("\t"));
        assert.deepEqual(rows.map(r => r[0]), ["base", "opt", "auto", "bad"]);
        assert.deepEqual(rows[0], ["base", "Base", "always", "on", "Hệ thống", "yes", "", ""]);
        assert.equal(rows[1][5], "no");
        assert.equal(rows[2][3], "off");
        rows = eng({ ...s.env, FAKE_DETECT: "1" }, "--list").stdout.trim().split("\n").map(l => l.split("\t"));
        assert.equal(rows[2][3], "on");
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("engine --run: required always, chosen in order, progress passed through, a failure reported, log written", () => {
    const s = fakeMods();
    try {
        const r = eng(s.env, "--run", "auto,bad");
        const out = r.stdout;
        assert.notEqual(r.status, 0);
        assert.match(out, /^@log .*install-\d+-\d+\.log$/m);
        assert.match(out, /@module base start 1 3 Base\nbase-ran\n@progress 1 2 half\n@module base ok 0/);
        assert.doesNotMatch(out, /opt-ran/);
        assert.match(out, /@module auto start 2 3 Auto\nauto-ran\n@module auto ok 0/);
        assert.match(out, /@module bad fail 3/);
        assert.match(out, /@done fail bad$/m);
        const log = out.match(/^@log (.*)$/m)[1];
        assert.match(fs.readFileSync(log, "utf8"), /base-ran[\s\S]*auto-ran[\s\S]*bad/);
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("engine --options: one row per '# option:' header; defaults expand config/env values", () => {
    const s = fakeMods();
    try {
        fs.appendFileSync(path.join(s.m, "20-opt.sh"), "# option: OPT_DIR | dir | $HOME/x | Thư mục\n# option: OPT_MODE | choice:a,b | b | Chế độ\n");
        // (not trim(): the last column, "when", is empty)
        const rows = eng(s.env, "--options").stdout.replace(/\n$/, "").split("\n").map(l => l.split("\t"));
        assert.deepEqual(rows, [["opt", "OPT_DIR", "dir", s.d + "/x", "Thư mục", "", ""], ["opt", "OPT_MODE", "choice:a,b", "b", "Chế độ", "", ""]]);
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("engine --run --set KEY=VALUE: modules see the chosen values (over config.env)", () => {
    const s = fakeMods();
    try {
        fs.writeFileSync(path.join(s.m, "20-opt.sh"), "# title: Opt\n# desc: o\n# default: off\n# group: Apps\n# option: OPT_X | text | def | X\nmain() { echo \"x=[$OPT_X]\"; }\n");
        let out = eng(s.env, "--run", "opt", "--set", "OPT_X=it's a b", "--dry-run").stdout;
        assert.match(out, /x=\[it's a b\]/);
        out = eng(s.env, "--run", "opt").stdout;
        assert.match(out, /x=\[def\]/);          // unset → the option's default
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("lib/detect.sh: drives (no system/boot/swap), wired interfaces, GPU vendor", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-det-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        const fake = (n, body) => fs.writeFileSync(path.join(bin, n), "#!/bin/sh\n" + body + "\n", { mode: 0o755 });
        fake("lsblk", `cat <<'J'
{"blockdevices":[
 {"name":"nvme0n1p1","uuid":"AAAA","label":null,"fstype":"vfat","size":"4G","mountpoint":"/boot","type":"part"},
 {"name":"nvme0n1p2","uuid":"BBBB","label":null,"fstype":"btrfs","size":"461,8G","mountpoint":"/","type":"part"},
 {"name":"sda1","uuid":"CCCC","label":"F","fstype":"btrfs","size":"931,5G","mountpoint":null,"type":"part"},
 {"name":"sdb1","uuid":"DDDD","label":"G","fstype":"ntfs","size":"1,8T","mountpoint":"/mnt/G","type":"part"},
 {"name":"sdc1","uuid":"EEEE","label":null,"fstype":"swap","size":"8G","mountpoint":"[SWAP]","type":"part"},
 {"name":"sdd","uuid":null,"label":null,"fstype":null,"size":"1T","mountpoint":null,"type":"disk"}
]}
J`);
        // audit 7 R3#M3: the names of `ip -o link` counted ifb0 as a wired card and kept "@if21" (a veth's
        // peer) — the network module took ifb0 for "Wired" or refused the name. Only a physical Ethernet
        // card (sysfs: a device behind it, type 1, not wireless) is one.
        fake("ip", "printf '1: ifb0: <BROADCAST>\\n2: enp5s0: <BROADCAST>\\n3: wlan0: <BROADCAST>\\n4: enp6s0: <BROADCAST>\\n5: eth0@if21: <BROADCAST>\\n'");
        const sys = path.join(d, "sys"), net = (n, o) => { const x = path.join(sys, "class/net", n); fs.mkdirSync(x, { recursive: true });
            fs.writeFileSync(path.join(x, "type"), (o.type || 1) + "\n"); if (o.dev) fs.mkdirSync(path.join(x, "device")); if (o.wifi) fs.mkdirSync(path.join(x, "wireless")); };
        net("lo", { type: 772 }); net("ifb0", {}); net("wg0", { type: 65534 }); net("tailscale0", { type: 65534 }); net("eth0", {});
        net("enp5s0", { dev: true }); net("wlan0", { dev: true, wifi: true }); net("enp6s0", { dev: true }); net("wwan0", { dev: true, type: 519 });
        fake("lspci", "echo '01:00.0 VGA compatible controller: Advanced Micro Devices, Inc. [AMD/ATI] Navi 31'");
        const r = spawnSync("bash", [path.join(root, "lib/detect.sh")], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT_SYS: sys } });
        const rows = r.stdout.trim().split("\n").map(l => l.split("\t"));
        assert.deepEqual(rows.filter(x => x[0] === "drive"), [["drive", "CCCC", "F", "btrfs", "931,5G", "sda1", ""], ["drive", "DDDD", "G", "ntfs", "1,8T", "sdb1", "/mnt/G"]]);
        assert.deepEqual(rows.filter(x => x[0] === "iface").map(x => x[1]), ["enp5s0", "enp6s0"]);
        assert.deepEqual(rows.filter(x => x[0] === "gpu"), [["gpu", "amd"]]);
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("engine --run: an option with an empty default stays empty (tab-separated fields are not merged)", () => {
    const s = fakeMods();
    try {
        fs.writeFileSync(path.join(s.m, "20-opt.sh"), "# title: Opt\n# desc: o\n# default: off\n# group: Apps\n# option: OPT_E | iface | | Card\nmain() { echo \"e=[$OPT_E]\"; }\n");
        assert.match(eng(s.env, "--run", "opt").stdout, /e=\[\]/);
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("review: detect.sh skips a system partition seen at another subvolume, removable sticks, EFI/recovery; labels can't break lines", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-det-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        const fake = (n, body) => fs.writeFileSync(path.join(bin, n), "#!/bin/sh\n" + body + "\n", { mode: 0o755 });
        fake("lsblk", `cat <<'J'
{"blockdevices":[
 {"name":"nvme0n1p2","uuid":"ROOT","label":null,"fstype":"btrfs","size":"461G","mountpoint":"/var/log","mountpoints":["/var/log","/home","/"],"type":"part","rm":false,"hotplug":false,"parttype":null},
 {"name":"sda1","uuid":"DATA","label":"Data\\nfake","fstype":"ext4","size":"1T","mountpoint":null,"mountpoints":[null],"type":"part","rm":false,"hotplug":false,"parttype":null},
 {"name":"sdb1","uuid":"USB","label":"../etc","fstype":"vfat","size":"8G","mountpoint":null,"mountpoints":[null],"type":"part","rm":true,"hotplug":true,"parttype":null},
 {"name":"sdc1","uuid":"EFI2","label":"SYSTEM","fstype":"vfat","size":"100M","mountpoint":null,"mountpoints":[null],"type":"part","rm":false,"hotplug":false,"parttype":"c12a7328-f81f-11d2-ba4b-00a0c93ec93b"}
]}
J`);
        fake("ip", "true"); fake("lspci", "true");
        const r = spawnSync("bash", [path.join(root, "lib/detect.sh")], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH } });
        const drives = r.stdout.trim().split("\n").filter(l => l.startsWith("drive"));
        assert.deepEqual(drives, ["drive\tDATA\tData fake\text4\t1T\tsda1\t"]);
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("review: GPU maker from the vendor, not 'compatible' (Intel, virtio are not AMD)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-gpu-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        const fake = (n, body) => fs.writeFileSync(path.join(bin, n), "#!/bin/sh\n" + body + "\n", { mode: 0o755 });
        fake("lsblk", "echo '{}'"); fake("ip", "true");
        const gpu = line => { fake("lspci", `echo '${line}'`); return spawnSync("bash", [path.join(root, "lib/detect.sh")], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH } }).stdout.match(/^gpu\t(\w+)/m)[1]; };
        assert.equal(gpu("00:02.0 VGA compatible controller: Intel Corporation UHD Graphics 630"), "intel");
        assert.equal(gpu("00:01.0 VGA compatible controller: Red Hat, Inc. Virtio 1.0 GPU (rev 01)"), "none");
        assert.equal(gpu("03:00.0 VGA compatible controller: Advanced Micro Devices, Inc. [AMD/ATI] Navi 31"), "amd");
        assert.equal(gpu("01:00.0 VGA compatible controller: NVIDIA Corporation AD102"), "nvidia");
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("review: engine --run without a list never takes --dry-run as the list (and refuses unknown ids)", () => {
    const s = fakeMods();
    try {
        let r = eng(s.env, "--run", "--dry-run");
        assert.notEqual(r.status, 0);
        assert.doesNotMatch(r.stdout, /base-ran/);
        r = eng(s.env, "--run", "bogus", "--dry-run");
        assert.notEqual(r.status, 0);
        assert.match(r.stdout + r.stderr, /bogus/);
        r = eng(s.env, "--run", "opt", "--set");
        assert.notEqual(r.status, 0);
        assert.doesNotMatch(r.stdout, /opt-ran/);
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("engine --list: a module's technical detail and its warning (what it removes/overwrites) are columns 7 and 8", () => {
    const s = fakeMods();
    try {
        fs.writeFileSync(path.join(s.m, "50-w.sh"), "# title: W\n# desc: plain\n# detail: tech\n# warn: removes x\n# warn[en]: removes x (en)\n# default: off\n# group: Apps\nmain() { :; }\n");
        const row = eng({ ...s.env, DOT_LANG: "en" }, "--list").stdout.trim().split("\n").map(l => l.split("\t")).find(r => r[0] === "w");
        assert.deepEqual(row, ["w", "W", "plain", "off", "Apps", "no", "tech", "removes x (en)"]);
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("engine --options: '# when: KEY | OTHER=value' (or !=) is column 6 — the option is shown only then", () => {
    const s = fakeMods();
    try {
        fs.appendFileSync(path.join(s.m, "20-opt.sh"), "# option: OPT_P | choice:a,custom | a | P\n# option: OPT_X | text | | X\n# when: OPT_X | OPT_P=custom\n");
        const rows = eng(s.env, "--options").stdout.trim().split("\n").map(l => l.split("\t"));
        assert.equal(rows.find(r => r[1] === "OPT_X")[5], "OPT_P=custom");
        assert.equal(rows.find(r => r[1] === "OPT_P")[5] ?? "", "");
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("engine --options: '# hint: KEY | text' (what it is for, in DOT_LANG) is column 7", () => {
    const s = fakeMods();
    try {
        fs.appendFileSync(path.join(s.m, "20-opt.sh"), "# option: OPT_D | dir | | D\n# hint: OPT_D | Dùng để làm gì\n# hint[en]: OPT_D | What it is for\n");
        const row = l => eng({ ...s.env, DOT_LANG: l }, "--options").stdout.replace(/\n$/, "").split("\n").map(x => x.split("\t")).find(r => r[1] === "OPT_D");
        assert.equal(row("vi")[6], "Dùng để làm gì");
        assert.equal(row("en")[6], "What it is for");
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("engine --options: a default may name a config value ($HOME, ${X}) but never runs code (audit R2#9)", () => {
    const s = fakeMods();
    try {
        const mark = path.join(s.d, "PWNED");
        fs.writeFileSync(path.join(s.m, "50-opt.sh"), `# title: O\n# desc: o\n# default: off\n# group: Apps\n# option: A | text | $(touch ${mark}) | a\n# option: B | dir | $HOME/x | b\n# option: C | text | \`touch ${mark}\` | c\nmain() { :; }\n`);
        const r = eng(s.env, "--options");
        assert.ok(!fs.existsSync(mark), "a default ran code");
        assert.match(r.stdout, new RegExp("\\tB\\tdir\\t" + s.d.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "/x\\t"));
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("engine: a module that finished with a part left out says 'warn' (not ✓, not a failure) (audit R1#8)", () => {
    const s = fakeMods();
    try {
        fs.writeFileSync(path.join(s.m, "60-soft.sh"), "# title: Soft\n# desc: s\n# default: off\n# group: Apps\nmain() { soft_fail 'gói AUR x chưa cài được'; return 0; }\n");
        const r = eng(s.env, "--run", "soft");
        assert.match(r.stdout, /@module soft warn 0/);
        assert.match(r.stdout, /@done ok/);
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("tui: --run without a value doesn't crash on set -u (audit R1#21)", () => {
    const r = spawnSync("bash", [path.join(root, "lib/tui.sh"), "--run"], { encoding: "utf8", env: { ...process.env, DOT_LANG: "vi" }, input: "" , timeout: 5000 });
    assert.doesNotMatch(r.stderr, /unbound variable/);
});

test("engine --only: just the named modules, never the required ones (install.sh --update) (re-audit R1#2, R4)", asUser, () => {
    const s = fakeMods();
    try {
        const r = eng(s.env, "--run", "opt", "--only", "--dry-run");
        assert.match(r.stdout, /opt-ran/);
        assert.doesNotMatch(r.stdout, /base-ran/);
        const u = spawnSync("bash", [path.join(root, "install.sh"), "--update", "--dry-run"], { encoding: "utf8", env: { ...s.env, DOT_LANG: "vi" } });
        assert.match(u.stdout, /\[dry-run\] git -C .* pull --rebase/);
        assert.doesNotMatch(u.stdout + u.stderr, /@module base start/);
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

// git/curl redraw their progress with "\r" and print "\n" only at the end: a long clone (the
// wallpapers: ~20 GB) showed nothing for an hour and looked hung. Such updates become "@status"
// lines (the window shows them in place), colour codes are dropped; the log file keeps the raw output.
test("engine --run: progress redrawn with \\r comes out as @status lines, while it runs", () => {
    const s = fakeMods();
    try {
        fs.writeFileSync(path.join(s.m, "20-opt.sh"), "# title: Opt\n# desc: d\n# default: off\n# group: Apps\nmain() {\n printf 'Cloning…\\n'; printf 'Receiving 10%%\\r'; sleep 0.3; printf 'Receiving 50%%\\r'; sleep 0.3; printf 'Receiving 100%%, done.\\n'; printf '\\033[1;32mgreen\\033[0m\\n'; printf 'tail-no-newline'\n}\n");
        const r = eng(s.env, "--run", "opt");
        assert.equal(r.status, 0, r.stderr);
        assert.match(r.stdout, /@module opt start 2 2 Opt\nCloning…\n@status Receiving 10%\n@status Receiving 50%\nReceiving 100%, done\.\ngreen\ntail-no-newline\n@module opt ok 0/);
        const log = fs.readFileSync(r.stdout.match(/^@log (.*)$/m)[1], "utf8");
        assert.match(log, /Receiving 10%\rReceiving 50%\r/);
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("engine --run: the options picked are kept (and logged) so scripts run later use them, not config.env's defaults", () => {
    const s = fakeMods();
    try {
        fs.writeFileSync(path.join(s.m, "50-od.sh"), "# title: OD\n# desc: d\n# default: off\n# group: Apps\n# option: STEAM_LIBS | dir | $HOME/Steam | Sync\n# option: OD_OTHER | text | x | Other\nmain() { echo od-ran; }\n");
        const state = path.join(s.d, ".local/state/hoangducdt-dot/options.env");
        // dry-run keeps nothing
        eng(s.env, "--run", "od", "--dry-run", "--set", "STEAM_LIBS=/mnt/data/My Sync");
        assert.ok(!fs.existsSync(state));
        const r = eng(s.env, "--run", "od", "--set", "STEAM_LIBS=/mnt/data/My Sync");
        assert.match(r.stdout, /od-ran/);
        const log = fs.readFileSync(r.stdout.match(/^@log (.*)$/m)[1], "utf8");
        assert.match(log, /STEAM_LIBS=\/mnt\/data\/My Sync/);
        // a later run with other picks adds to them, keeps the earlier ones
        eng(s.env, "--run", "od", "--set", "OD_OTHER=y");
        // lib/config.sh: saved pick over config.env; what the caller sets over both
        const cfg = (k, extra = {}) => spawnSync("bash", ["-c", `DOT="$T_ROOT"; . "$T_ROOT/lib/config.sh"; printf %s "$${k}"`],
            { encoding: "utf8", env: { PATH: process.env.PATH, HOME: s.d, T_ROOT: root, ...extra } }).stdout;
        assert.equal(cfg("STEAM_LIBS"), "/mnt/data/My Sync");
        assert.equal(cfg("OD_OTHER"), "y");
        assert.equal(cfg("STEAM_LIBS", { STEAM_LIBS: "/cli" }), "/cli");
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

test("logs go to ${XDG_STATE_HOME:-~/.local/state}/hoangducdt-dot/logs (700), not into the repo (R2#17)", () => {
    const s = fakeMods();
    try {
        const env = { ...s.env }; delete env.DOT_LOGS; delete env.XDG_STATE_HOME;
        const r = eng(env, "--run", "opt");
        const dir = path.join(s.d, ".local/state/hoangducdt-dot/logs");
        assert.match(r.stdout, new RegExp("@log " + dir + "/install-"));
        assert.ok(fs.existsSync(path.join(dir, "install-latest.log")));
        assert.equal(fs.statSync(dir).mode & 0o777, 0o700);
        const x = path.join(s.d, "xdg");
        assert.match(eng({ ...env, XDG_STATE_HOME: x }, "--run", "opt").stdout, new RegExp("@log " + x + "/hoangducdt-dot/logs/install-"));
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

// 4.2.1: --update brings the shell up to date too (pulled, or moved to SELL_REF), with its required
// packages and links — never the optional groups again (those stay as the user picked them)
test("install.sh --update: the shell is updated too, without its optional groups", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-upd-"));
    try {
        const sell = path.join(d, "sell");
        fs.mkdirSync(path.join(sell, "scripts"), { recursive: true });
        spawnSync("git", ["-C", sell, "init", "-q"]);
        fs.writeFileSync(path.join(sell, "scripts/install.sh"), "echo SELL-INSTALL \"$@\"\n", { mode: 0o755 });
        spawnSync("git", ["-C", sell, "-c", "user.name=t", "-c", "user.email=t@t", "add", "-A"]);
        spawnSync("git", ["-C", sell, "-c", "user.name=t", "-c", "user.email=t@t", "commit", "-qm", "1"]);
        const u = spawnSync("bash", [path.join(root, "install.sh"), "--update", "--dry-run"], { encoding: "utf8", env: { ...process.env, HOME: d, DOT_LOGS: path.join(d, "logs"), SELL_DIR: sell, DOT_LANG: "vi" } });
        const out = u.stdout + u.stderr;
        // shown like the text installer (progress, ✓), never the engine's own @ lines; no "reboot"
        assert.doesNotMatch(out, /^@(module|progress|log|done)/m, out);
        assert.match(out, /Shell Hoàng Đức Sell/);
        assert.match(out, /✓/);
        // each part's time beside its ✓ (5.7 C7)
        assert.match(out, /✓ .* · \d+s/);
        assert.doesNotMatch(out, /sudo reboot/);
        // the repo at a release tag → the shell to the same tag; else its latest commit (modules/20-sell.sh)
        const tag = spawnSync("git", ["-C", root, "describe", "--exact-match", "--tags", "HEAD"], { encoding: "utf8" }).stdout.trim();
        if (tag) assert.match(out, new RegExp("git -C \\S+sell checkout -q --detach " + tag.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
        else assert.match(out, /git -C \S+sell pull --ff-only/);
        assert.match(out, /SELL-INSTALL --yes --groups none --no-services/);
        assert.doesNotMatch(out, /--groups all/);
        assert.match(out, /Cấu hình người dùng/);
        assert.doesNotMatch(out, /Hệ thống lõi|Driver GPU|Màn hình đăng nhập|Gỡ yay/, "only sell and home, no other module's warning");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// the shell's Settings → About runs install.sh --update / --restore: it finds the repo through this note
test("engine --run notes where the repo is (state dir dot-dir) for the shell's Settings; not in a dry run", () => {
    const s = fakeMods();
    try {
        const st = path.join(s.d, ".local/state/hoangducdt-dot/dot-dir");
        eng(s.env, "--run", "opt", "--only", "--dry-run");
        assert.ok(!fs.existsSync(st), "dry run: nothing written");
        eng(s.env, "--run", "opt", "--only");
        assert.equal(fs.readFileSync(st, "utf8").trim(), root);
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

// niri validate's DEBUG/INFO lines are noise after an update: shown only when the config is wrong
test("install.sh --update: niri validate prints nothing when the config is valid, its error when not", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-upv-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        fs.mkdirSync(path.join(d, ".config/niri"), { recursive: true }); fs.writeFileSync(path.join(d, ".config/niri/config.kdl"), "");
        const m = path.join(d, "modules"); fs.mkdirSync(m);
        for (const id of ["20-sell", "30-home"]) fs.writeFileSync(path.join(m, id + ".sh"), "# title: X\n# desc: d\n# default: on\n# group: G\nmain() { :; }\n");
        const run = (ok) => {
            fs.writeFileSync(path.join(bin, "niri"), `#!/bin/sh\necho "DEBUG niri_config: loaded"; ${ok ? 'echo "INFO config is valid"; exit 0' : 'echo "Error: bad node"; exit 1'}\n`, { mode: 0o755 });
            return spawnSync("bash", [path.join(root, "install.sh"), "--update", "--dry-run"], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, DOT_MODULES: m, DOT_LOGS: path.join(d, "logs"), DOT_LANG: "vi" } });
        };
        let r = run(true);
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.doesNotMatch(r.stdout + r.stderr, /DEBUG|INFO/);
        r = run(false);
        assert.equal(r.status, 1);
        assert.match(r.stdout + r.stderr, /Error: bad node/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("engine: DOT_BACKUP (set by install.sh --update) is the run's backup dir — its snapshot names that run (5.1)", () => {
    const s = fakeMods();
    try {
        fs.writeFileSync(path.join(s.m, "10-base.sh"), "# title: Base\n# desc: d\n# default: on\n# group: G\n# required: yes\nmain() {\n echo \"$BACKUP\" > \"$HOME/bk\"\n}\n");
        const want = path.join(s.d, ".dotfiles-backup/20000101-000000");
        const r = eng({ ...s.env, DOT_BACKUP: want }, "--run", "base");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.equal(fs.readFileSync(path.join(s.d, "bk"), "utf8").trim(), want);
        // without it: a new one per run, as before
        eng(s.env, "--run", "base");
        assert.match(fs.readFileSync(path.join(s.d, "bk"), "utf8").trim(), /\.dotfiles-backup\/\d{8}-\d{6}$/);
        assert.notEqual(fs.readFileSync(path.join(s.d, "bk"), "utf8").trim(), want);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("README (vi/en/zh): every command install.sh takes is in the command table (audit 3 R4#8)", () => {
    const src = fs.readFileSync(path.join(root, "install.sh"), "utf8");
    const flags = [...src.matchAll(/^\s+(?:-[a-z]\|)?(--[a-z-]+)(?:\|[-a-z]+)*\)/gm)].map(m => m[1]).filter(f => !["--help", "--yes"].includes(f));
    for (const f of ["README.md", "README.En.md", "README.Zh.md"]) {
        const r = fs.readFileSync(path.join(root, f), "utf8");
        const missing = flags.filter(x => !new RegExp("^\\| `install\\.sh " + x + "\\b", "m").test(r));
        assert.deepEqual(missing, [], f);
    }
});

test("--set: only an option the modules / config.env know; a bad or system name is refused; options.env lines with other names are not run (audit 3 R2#11)", () => {
    const s = fakeMods();
    try {
        fs.writeFileSync(path.join(s.m, "50-od.sh"), "# title: OD\n# desc: d\n# default: off\n# group: Apps\n# option: OD_OTHER | text | x | Other\nmain() { echo od-ran; }\n");
        const state = path.join(s.d, ".local/state/hoangducdt-dot/options.env");
        for (const bad of ["A$(touch " + path.join(s.d, "PWNED") + ")=1", "PATH=/nonexistent", "LD_PRELOAD=/x.so", "NOT_AN_OPTION=1"]) {
            const r = eng(s.env, "--run", "od", "--set", bad);
            assert.equal(r.status, 2, bad + " → " + r.stdout + r.stderr);
        }
        assert.ok(!fs.existsSync(state), "nothing saved");
        assert.equal(eng(s.env, "--run", "od", "--set", "OD_OTHER=y").status, 0);
        // a line written by hand / an older version: never run, never PATH
        fs.appendFileSync(state, "A$(touch " + path.join(s.d, "PWNED2") + ")=1\nPATH=/nonexistent\n");
        const out = spawnSync("bash", ["-c", `DOT="$T_ROOT"; . "$T_ROOT/lib/config.sh"; printf '%s|%s' "$OD_OTHER" "$PATH"`], { encoding: "utf8", env: { PATH: process.env.PATH, HOME: s.d, T_ROOT: root }, stdio: ["ignore", "pipe", "pipe"] }).stdout;
        // (stdin not a socket: Debian/Ubuntu bash run with a socket on stdin takes itself for an
        // rsh/ssh command and reads /etc/bash.bashrc, which may change PATH — not what is tested here)
        assert.equal(out, "y|" + process.env.PATH);
        assert.ok(!fs.existsSync(path.join(s.d, "PWNED")) && !fs.existsSync(path.join(s.d, "PWNED2")));
    } finally { s.done ? s.done() : fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("install.sh: one installer at a time — a second one (another TTY, the shell's Update button) stops at once, saying so; --dry-run / --doctor never wait (5.5 A12)", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-lock-"));
    const holder = require("node:child_process").spawn("flock", [path.join(d, "hoangducdt-dot.lock"), "sleep", "20"]);
    try {
        spawnSync("sleep", ["0.3"]);
        const env = { ...process.env, HOME: d, XDG_RUNTIME_DIR: d, DOT_LANG: "vi" };
        let r = spawnSync("bash", [path.join(root, "install.sh"), "--update"], { encoding: "utf8", env, timeout: 20000 });
        assert.equal(r.status, 3, r.stdout + r.stderr);
        assert.match(r.stdout + r.stderr, /đang chạy ở nơi khác/);
        r = spawnSync("bash", [path.join(root, "install.sh"), "--list"], { encoding: "utf8", env, timeout: 20000 });
        assert.equal(r.status, 0, r.stderr);
    } finally { holder.kill(); fs.rmSync(d, { recursive: true, force: true }); }
});

test("install.sh: a lock folder that can't be made is said as it is — never \"already running elsewhere\" (CI 2026-12-11: no XDG_RUNTIME_DIR, state dir not writable)", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-lock-"));
    try {
        const env = { ...process.env, HOME: d, XDG_STATE_HOME: "/nonexistent/hd-state", DOT_LANG: "en" };
        delete env.XDG_RUNTIME_DIR;
        const r = spawnSync("bash", [path.join(root, "install.sh"), "--update"], { encoding: "utf8", env, timeout: 20000 });
        assert.notEqual(r.status, 0);
        assert.doesNotMatch(r.stdout + r.stderr, /already running/);
        assert.match(r.stderr, /Can't make the lock file: \/nonexistent\/hd-state\/hoangducdt-dot/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("engine --run: the package lists before and after the run are kept with its backup (what the install added) (5.5 A5)", () => {
    const s = fakeMods();
    try {
        const bin = path.join(s.d, "pkgbin"); fs.mkdirSync(bin, { recursive: true });
        const state = path.join(s.d, "pkgs"); fs.writeFileSync(state, "a\nb\n");
        fs.writeFileSync(path.join(bin, "pacman"), `#!/bin/sh\ncase "$1" in -Qqe) cat "${state}" ;; -Qqm) echo aurpkg ;; esac\n`, { mode: 0o755 });
        fs.writeFileSync(path.join(s.m, "50-pk.sh"), `# title: P\n# desc: d\n# default: off\n# group: Apps\nmain() { echo c >> "${state}"; }\n`);
        const B = path.join(s.d, "bk");
        const r = eng({ ...s.env, PATH: bin + ":" + s.env.PATH, DOT_BACKUP: B }, "--run", "pk");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.equal(fs.readFileSync(path.join(B, "packages-before.txt"), "utf8"), "a\naurpkg (AUR)\nb\n");
        assert.match(fs.readFileSync(path.join(B, "packages-after.txt"), "utf8"), /^c$/m);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("engine --run: secrets a module prints never reach the log; only the newest 10 install logs are kept (5.5 A11)", () => {
    const s = fakeMods();
    try {
        fs.writeFileSync(path.join(s.m, "50-sec.sh"), "# title: S\n# desc: d\n# default: off\n# group: Apps\nmain() { echo 'nmcli connect X password hunter2'; echo 'psk=abc123 token: zz9 Authorization: Bearer ey.J'; echo 'kept text'; }\n");
        const logs = s.env.DOT_LOGS || path.join(s.d, "logs");
        fs.mkdirSync(logs, { recursive: true });
        for (let i = 0; i < 12; i++) { const f = path.join(logs, `install-2020010${i % 10}-0000${String(i).padStart(2, "0")}.log`); fs.writeFileSync(f, "old"); const t = new Date(Date.UTC(2020, 0, 1, 0, i)); fs.utimesSync(f, t, t); }
        const r = eng({ ...s.env, DOT_LOGS: logs }, "--run", "sec");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        const log = fs.readFileSync(r.stdout.match(/^@log (.*)$/m)[1], "utf8");
        assert.doesNotMatch(log, /hunter2|abc123|zz9|ey\.J/);
        assert.match(log, /kept text/);
        assert.ok(fs.readdirSync(logs).filter(f => /^install-\d/.test(f)).length <= 10);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("engine --run: a btrfs + snapper system gets a snapshot before the modules run, its number kept with the backup; otherwise it is said; never for --update / dry run (5.5 A1)", () => {
    const s = fakeMods();
    try {
        const bin = path.join(s.d, "snapbin"), log = path.join(s.d, "snap.log"); fs.mkdirSync(bin, { recursive: true });
        fs.writeFileSync(path.join(bin, "findmnt"), "#!/bin/sh\necho btrfs\n", { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "snapper"), `#!/bin/sh\necho "$*" >> "${log}"\ncase "$*" in *create*) echo 42 ;; esac\n`, { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "sudo"), "#!/bin/sh\n[ \"$1\" = -n ] && shift\nexec \"$@\"\n", { mode: 0o755 });
        fs.writeFileSync(path.join(s.m, "50-x.sh"), "# title: X\n# desc: d\n# default: off\n# group: Apps\nmain() { echo x-ran; }\n");
        const B = path.join(s.d, "bk"), env = { ...s.env, PATH: bin + ":" + s.env.PATH, DOT_BACKUP: B };
        let r = eng(env, "--run", "x");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.equal(fs.readFileSync(path.join(B, "snapshot"), "utf8"), "42\n");
        assert.match(fs.readFileSync(log, "utf8"), /create -c important -p -d hoangducdt-dot/);
        assert.ok(r.stdout.indexOf("42") < r.stdout.indexOf("x-ran"), "before the modules");
        fs.writeFileSync(log, "");
        eng({ ...env, DOT_UPDATE: "1" }, "--run", "x"); eng(env, "--run", "x", "--dry-run");
        assert.doesNotMatch(fs.readFileSync(log, "utf8"), /create/);
        fs.writeFileSync(path.join(bin, "findmnt"), "#!/bin/sh\necho ext4\n", { mode: 0o755 });
        assert.match(eng(env, "--run", "x").stdout, /không phải btrfs|not btrfs/);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("--resume: the parts of the last install not done — failed or never reached — in order (5.5 A2)", () => {
    const s = fakeMods();
    try {
        fs.writeFileSync(path.join(s.m, "50-a.sh"), "# title: A\n# desc: d\n# default: off\n# group: Apps\nmain() { :; }\n");
        fs.writeFileSync(path.join(s.m, "60-b.sh"), "# title: B\n# desc: d\n# default: off\n# group: Apps\nmain() { return 1; }\n");
        fs.writeFileSync(path.join(s.m, "70-c.sh"), "# title: C\n# desc: d\n# default: off\n# group: Apps\nmain() { :; }\n");
        const env = { ...s.env, XDG_STATE_HOME: path.join(s.d, "state") };
        assert.equal(eng(env, "--resume-list").status, 1, "no install yet");
        eng(env, "--run", "a,b,c");
        // c ran after b failed (b not required); a cut-off run: c never reached
        const lr = path.join(s.d, "state/hoangducdt-dot/last-run");
        fs.writeFileSync(lr, fs.readFileSync(lr, "utf8").replace(/^c done\n/m, ""));
        const left = eng(env, "--resume-list").stdout.trim();
        assert.equal(left, "b,c");
        // a dry run leaves the record alone
        eng(env, "--run", "a", "--dry-run");
        assert.equal(eng(env, "--resume-list").stdout.trim(), "b,c");
        // a part run again (--repair a / --resume: --only) keeps the record of the full install:
        // only its own line changes (audit 5 R1#5)
        eng(env, "--run", "a", "--only");
        assert.equal(eng(env, "--resume-list").stdout.trim(), "b,c");
        fs.writeFileSync(path.join(s.m, "60-b.sh"), "# title: B\n# desc: d\n# default: off\n# group: Apps\nmain() { :; }\n");
        eng(env, "--run", "b", "--only");
        assert.equal(eng(env, "--resume-list").stdout.trim(), "c");
        fs.writeFileSync(path.join(s.m, "60-b.sh"), "# title: B\n# desc: d\n# default: off\n# group: Apps\nmain() { return 1; }\n");
        eng(env, "--run", "b", "--only");
        assert.equal(eng(env, "--resume-list").stdout.trim(), "b,c", "a part done then failed again is left");
        assert.match(fs.readFileSync(path.join(root, "install.sh"), "utf8"), /--resume\) MODE=resume/);
        for (const f of ["README.md", "README.En.md", "README.Zh.md"]) assert.match(fs.readFileSync(path.join(root, f), "utf8"), /\| `install\.sh --resume` \|/);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("install.sh --config FILE: an install without a question — the modules and the options from the file; a bad file is refused (5.6 B3)", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-cfg-"));
    try {
        const f = path.join(d, "my.conf");
        fs.writeFileSync(f, "# my machine\nMODULES=printing,services\nFIREWALL=no\n\n");
        const env = { ...process.env, HOME: d, XDG_STATE_HOME: path.join(d, "state"), DOT_LOGS: path.join(d, "logs"), DOT_LANG: "vi" };
        let r = spawnSync("bash", [path.join(root, "install.sh"), "--lang", "vi", "--config", f, "--dry-run"], { encoding: "utf8", env, input: "", timeout: 60000 });
        const out = r.stdout + r.stderr;
        assert.equal(r.status, 0, out);
        assert.match(out, /cups\.socket/);
        assert.match(out, /Tường lửa: không bật/, "FIREWALL=no from the file");
        fs.writeFileSync(f, "MODULES=printing\nrm -rf /\n");
        r = spawnSync("bash", [path.join(root, "install.sh"), "--config", f, "--dry-run"], { encoding: "utf8", env, input: "", timeout: 60000 });
        assert.equal(r.status, 2, r.stdout + r.stderr);
        fs.writeFileSync(f, "FIREWALL=no\n");
        assert.equal(spawnSync("bash", [path.join(root, "install.sh"), "--config", f, "--dry-run"], { encoding: "utf8", env, input: "" }).status, 2, "no MODULES line");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 11 R3#5: a --config file from before 5.11 still had ONEDRIVE_SYNC_FOLDERS — the whole install stopped
// ("--set: không có tuỳ chọn", then "Không lập được danh sách thay đổi…"). A retired option is skipped with a
// warning; an unknown one still stops, naming the key and the file in the first line.
test("install.sh --config with a retired option (ONEDRIVE_SYNC_FOLDERS) warns and goes on; an unknown one names key and file", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-cfg-"));
    try {
        const f = path.join(d, "old.conf");
        // (sell audit 6.160.8 R3b-H3: ONEDRIVE_DIR is the onedrive part's own option now — kept, not dropped
        // with the retired ONEDRIVE_* ones, or OneDrive went to ~/OneDrive, not the folder chosen)
        fs.writeFileSync(f, "MODULES=printing\nONEDRIVE_SYNC_FOLDERS=Documents\nONEDRIVE_DIR=/mnt/data/OneDrive\nFIREWALL=no\n");
        const env = { ...process.env, HOME: d, XDG_STATE_HOME: path.join(d, "state"), DOT_LOGS: path.join(d, "logs"), DOT_LANG: "vi" };
        let r = spawnSync("bash", [path.join(root, "install.sh"), "--lang", "vi", "--config", f, "--dry-run"], { encoding: "utf8", env, input: "", timeout: 60000 });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.match(r.stdout + r.stderr, /ONEDRIVE_SYNC_FOLDERS.*không còn dùng/);
        assert.doesNotMatch(r.stdout + r.stderr, /ONEDRIVE_DIR.*không còn dùng/);
        fs.writeFileSync(f, "MODULES=printing\nNO_SUCH_THING=1\n");
        r = spawnSync("bash", [path.join(root, "install.sh"), "--lang", "vi", "--config", f, "--dry-run"], { encoding: "utf8", env, input: "", timeout: 60000 });
        assert.equal(r.status, 2, r.stdout + r.stderr);
        assert.match((r.stdout + r.stderr).trim().split("\n")[0], /NO_SUCH_THING.*old\.conf|old\.conf.*NO_SUCH_THING/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("engine --run: how long each part took — seconds on each part's result line, a summary on screen and in the log (5.7 C7)", () => {
    const s = fakeMods();
    try {
        fs.writeFileSync(path.join(s.m, "50-tm.sh"), "# title: T\n# desc: d\n# default: off\n# group: Apps\nmain() { sleep 1; }\n");
        const r = eng({ ...s.env, DOT_LANG: "vi" }, "--run", "tm");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        // "@module <id> ok|warn|fail <code> <seconds>" (the front-ends show it beside the part)
        assert.match(r.stdout, /^@module base ok 0 \d+$/m);
        assert.match(r.stdout, /^@module tm ok 0 [1-9]\d*$/m);
        assert.match(r.stdout, /Thời gian từng phần: base \d+s, tm [1-9]\d*s/);
        assert.match(fs.readFileSync(r.stdout.match(/^@log (.*)$/m)[1], "utf8"), /Thời gian từng phần/);
        // a failed part has its time too; a failed required part (the run stops there) still says the times
        fs.writeFileSync(path.join(s.m, "10-base.sh"), "# title: Base\n# desc: d\n# default: on\n# group: Hệ thống\n# required: yes\nmain() { return 4; }\n");
        const f = eng({ ...s.env, DOT_LANG: "vi" }, "--run", "tm");
        assert.equal(f.status, 1);
        assert.match(f.stdout, /^@module base fail 4 \d+$/m);
        assert.match(f.stdout, /Thời gian từng phần: base \d+s\n@done fail base$/m);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("lib/dur.sh: a duration as people read it (5.7 C7)", () => {
    const d = n => spawnSync("bash", ["-c", '. "$T_ROOT/lib/dur.sh"; dur "$1"', "_", String(n)], { encoding: "utf8" }).stdout;
    assert.deepEqual([0, 45, 59, 60, 192, 3599, 3600, 3725, 90061].map(d), ["0s", "45s", "59s", "1m00s", "3m12s", "59m59s", "1h00m", "1h02m", "25h01m"]);
    assert.equal(d("x"), "0s");
});

test("install.sh --version: the installer's version (tag or commit, date) and the installed shell's; a CHANGELOG with the unreleased changes (5.7 C8)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-ver-"));
    try {
        const r = spawnSync("bash", [path.join(root, "install.sh"), "--version"], { encoding: "utf8", env: { ...process.env, HOME: d } });
        assert.equal(r.status, 0, r.stderr);
        assert.match(r.stdout, /^hoangducdt-dot \S+ \(\d{4}-\d{2}-\d{2}\)$/m);
        assert.match(fs.readFileSync(path.join(root, "CHANGELOG.md"), "utf8"), /^## Chưa phát hành$/m);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("CHANGELOG: every released tag has its section (no tagged change left under \"Chưa phát hành\"); every install.sh command of the README is in it (audit 5 R4#8)", () => {
    const log = fs.readFileSync(path.join(root, "CHANGELOG.md"), "utf8");
    const tags = spawnSync("git", ["-C", root, "tag", "--list", "v*"], { encoding: "utf8" }).stdout.trim().split("\n").filter(Boolean);
    for (const t of tags) assert.match(log, new RegExp("^## " + escRe(t) + " — \\d{4}-\\d{2}-\\d{2}$", "m"), t);
    const readme = fs.readFileSync(path.join(root, "README.md"), "utf8");
    const flags = [...new Set([...readme.matchAll(/^\| `install\.sh (--[a-z-]+)/gm)].map(m => m[1]))];
    assert.ok(flags.length > 10, "the README's command table");
    assert.deepEqual(flags.filter(f => !log.includes(f)), []);
});

test("installer: the finished screen is kept as a picture beside the logs (grim, private), grim bootstrapped with the window (5.7 C9)", () => {
    const q = fs.readFileSync(path.join(root, "installer/shell.qml"), "utf8");
    assert.match(q, /onPageChanged: if \(page === "done" && !demo\) doneShot\.start\(\)/);
    assert.match(q, /grim "\$d\/\$p-done-\$\(date \+%Y%m%d-%H%M%S\)\.png" && chmod 600/);
    assert.match(q, /p=installer; \[ -n "\$\{DOT_INSTALLER_DRY:-\}" \] && p=dry-run;/, "a dry run's picture beside, never as installer-done (audit 5 R4#6)");
    assert.match(fs.readFileSync(path.join(root, "install.sh"), "utf8"), /command -v grim >\/dev\/null \|\| need\+=\(grim\)/);
});

test("install.sh --repair ID: that part alone again (no required parts), with the saved picks; an unknown id or none refused (5.7 C2)", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-rep-"));
    try {
        const env = { ...process.env, HOME: d, XDG_STATE_HOME: path.join(d, "state"), DOT_LOGS: path.join(d, "logs"), DOT_LANG: "vi" };
        let r = spawnSync("bash", [path.join(root, "install.sh"), "--repair", "printing", "--dry-run"], { encoding: "utf8", env, input: "" });
        const out = r.stdout + r.stderr;
        assert.equal(r.status, 0, out);
        assert.match(out, /cups\.socket/);
        assert.doesNotMatch(out, /Hệ thống lõi|pacman -Syu/, "only that part");
        assert.equal(spawnSync("bash", [path.join(root, "install.sh"), "--repair", "nope", "--dry-run"], { encoding: "utf8", env, input: "" }).status, 2);
        assert.equal(spawnSync("bash", [path.join(root, "install.sh"), "--repair", "--dry-run"], { encoding: "utf8", env, input: "" }).status, 2);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 7 R4#F5 / R3#L1 / R3#L3: a wrong part, a missing config file, nothing to resume were said only after
// the sudo password and the network check; --plan with an unknown part said "could not make the list"
test("install.sh: wrong arguments are refused before sudo is asked (audit 7)", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-args-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        const log = path.join(d, "sudo.log");
        fs.writeFileSync(path.join(bin, "sudo"), `#!/bin/sh\necho "$*" >> '${log}'\nexit 1\n`, { mode: 0o755 });
        const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, XDG_STATE_HOME: path.join(d, "state"), DOT_LOGS: path.join(d, "logs"), DOT_LANG: "vi" };
        const run = (...a) => spawnSync("bash", [path.join(root, "install.sh"), ...a], { encoding: "utf8", env, input: "" });
        for (const [args, code, said] of [[["--repair", "nope"], 2, /Không có phần: nope/], [["--repair"], 2, /Cần tên phần/],
            [["--config", path.join(d, "none.conf")], 2, /Không đọc được tệp cấu hình/], [["--resume"], 1, /Chưa có lần cài nào/],
            [["--plan", "nope"], 2, /Không có phần: nope/]]) {
            const r = run(...args);
            assert.equal(r.status, code, args.join(" ") + "\n" + r.stdout + r.stderr);
            assert.match(r.stdout + r.stderr, said, args.join(" "));
        }
        assert.ok(!fs.existsSync(log), "sudo asked: " + (fs.existsSync(log) ? fs.readFileSync(log, "utf8") : ""));
        // --config: KEY=- is an empty value, as in the text installer
        const conf = path.join(d, "a.conf");
        fs.writeFileSync(conf, "MODULES=printing\nDRIVES=-\n");
        const r = run("--config", conf, "--dry-run");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.doesNotMatch(r.stdout + r.stderr, /không hợp lệ: -/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
    assert.match(fs.readFileSync(path.join(root, "install.sh"), "utf8"), /^umask 022$/m);
});

// the step list's status icon spun with a RotationAnimation on `rotation`: stopped when the step
// ended, it left each check / warning tilted where it stopped (they looked like clock faces)
test("installer: a finished step's status icon is upright (the spin never sets rotation itself)", () => {
    const q = fs.readFileSync(path.join(root, "installer/shell.qml"), "utf8");
    assert.doesNotMatch(q, /RotationAnimation on rotation/);
    assert.match(q, /rotation: st === "running" \? spin : 0/);
});

test("another shell: the shell part can be left out — --update then never installs it, login and --doctor skip it", asUser, () => {
    const list = spawnSync("bash", [path.join(root, "engine/run.sh"), "--list"], { encoding: "utf8", env: { ...process.env, DOT_LANG: "vi" } }).stdout;
    const sell = list.split("\n").find(l => l.startsWith("sell\t")).split("\t");
    assert.equal(sell[3], "on", "on by default");
    assert.equal(sell[5], "no", "not required: another shell can be used");
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-noshell-"));
    try {
        const env = { ...process.env, HOME: d, DOT_LOGS: path.join(d, "logs"), SELL_DIR: path.join(d, "nosell"), DOT_LANG: "vi" };
        const out = (r => r.stdout + r.stderr)(spawnSync("bash", [path.join(root, "install.sh"), "--update", "--dry-run"], { encoding: "utf8", env }));
        assert.doesNotMatch(out, /git clone|Shell Hoàng Đức Sell/, "no shell installed by an update");
        assert.match(out, /Cấu hình người dùng/);
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        for (const c of ["qs", "niri"]) fs.writeFileSync(path.join(bin, c), "#!/bin/sh\nexit 0\n", { mode: 0o755 });
        const doc = spawnSync("bash", ["-c", `. "$T_ROOT/lib/i18n.sh"; . "$T_ROOT/lib/doctor.sh"; doctor_main`], { encoding: "utf8", env: { ...env, PATH: bin + ":" + process.env.PATH, DOT: root } });
        assert.match(doc.stdout, /Không cài shell Hoàng Đức Sell/);
        assert.doesNotMatch(doc.stdout, /Shell không chạy/);
        const mod = fs.readFileSync(path.join(root, "modules/40-login.sh"), "utf8");
        assert.match(mod, /soft_fail "\$\(t "Màn hình đăng nhập dùng theme của shell/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// found after audit 5 (on the machine, --repair backup): a part run again without --set got every
// option's DEFAULT exported — over the pick kept in options.env (lib/config.sh keeps what the engine
// exported) — so `--repair backup` said "no backup folder picked" and left the old failing timer.
test("engine --run --only without --set: the modules get the picks kept from the last install, not the defaults", () => {
    const s = fakeMods();
    try {
        fs.writeFileSync(path.join(s.m, "50-od.sh"), "# title: OD\n# desc: d\n# default: off\n# group: Apps\n# option: OD_DIR | dir | | Folder\n# option: OD_N | text | 3 | N\nmain() { echo \"dir=[$OD_DIR] n=[$OD_N]\"; }\n");
        eng(s.env, "--run", "od", "--set", "OD_DIR=/mnt/x y", "--set", "OD_N=5");
        let r = eng(s.env, "--run", "od", "--only");
        assert.match(r.stdout, /dir=\[\/mnt\/x y\] n=\[5\]/);
        // --set still wins over a kept pick; a key never picked gets its default
        r = eng(s.env, "--run", "od", "--only", "--set", "OD_N=7");
        assert.match(r.stdout, /dir=\[\/mnt\/x y\] n=\[7\]/);
        fs.rmSync(path.join(s.d, ".local/state/hoangducdt-dot/options.env"));
        r = eng(s.env, "--run", "od", "--only");
        assert.match(r.stdout, /dir=\[\] n=\[3\]/);
    } finally { fs.rmSync(s.d, { recursive: true }); }
});

// audit 5 R4#12: in a narrow window (~612 px) the footer text was drawn over Cancel / Next (a Text
// in a layout paints past its width) and the title was cut to "H…" by the step pills
test("installer: a narrow window keeps the footer off the buttons (two lines, elided) and the title readable (pills shrink to the current one) (audit 5 R4#12)", () => {
    const q = fs.readFileSync(path.join(root, "installer/shell.qml"), "utf8");
    const footer = q.slice(q.indexOf("// ── footer ──"));
    assert.match(footer.slice(0, 600), /wrapMode: Text\.WordWrap; maximumLineCount: 2; elide: Text\.ElideRight/);
    assert.match(q, /visible: index === at \|\| frame\.width >= 700/);
    assert.match(q, /visible: index === at && frame\.width >= 820; text: modelData\.t/);
});

// found running the suite as root (2026-12-14): the root refusal came after the commands, so
// `install.sh --update` (and --restore, --uninstall, --rollback, --repair…) went on as root — git in
// the user's repo as root, links made in root's home. Now refused before any of them; only the
// commands that change nothing and read no home (--help, --version, --list) answer as root.
test("install.sh as root: every command that touches the system or a home is refused before it starts; --help/--version/--list answer", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-root-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        fs.writeFileSync(path.join(bin, "id"), '#!/bin/sh\n[ "$1" = -u ] && { echo 0; exit 0; }\nexec /usr/bin/id "$@"\n', { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "git"), `#!/bin/sh\necho "$*" >> "${d}/git-calls"\n`, { mode: 0o755 });
        const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, XDG_STATE_HOME: path.join(d, "state"), DOT_LANG: "en" };
        delete env.XDG_RUNTIME_DIR;
        for (const a of [["--update"], ["--update", "--dry-run"], ["--rollback"], ["--uninstall", "--dry-run"], ["--restore"], ["--repair", "printing"], ["--doctor"], ["--all", "--dry-run"]]) {
            const r = spawnSync("bash", [path.join(root, "install.sh"), ...a], { encoding: "utf8", env, input: "", timeout: 20000 });
            assert.equal(r.status, 1, a.join(" ") + ": " + r.stdout + r.stderr);
            assert.match(r.stderr, /Don't run it as root/, a.join(" "));
        }
        assert.ok(!fs.existsSync(path.join(d, "git-calls")), "no git run as root");
        assert.ok(!fs.existsSync(path.join(d, "state")), "no state folder made as root");
        for (const a of [["--help"], ["--list"]]) {
            const r = spawnSync("bash", [path.join(root, "install.sh"), ...a], { encoding: "utf8", env, timeout: 20000 });
            assert.equal(r.status, 0, a.join(" ") + ": " + r.stderr);
        }
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});
