const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const { asUser } = require("./lib/asuser.js");
const Wiz = require("../installer/wizard.js");
const root = path.join(__dirname, "..");
process.env.T_ROOT = root;

const read = f => fs.readFileSync(f, "utf8");
function box(t, tag) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-a13-" + tag + "-"));
    t.after(() => { spawnSync("chmod", ["-R", "u+rwX", d]); fs.rmSync(d, { recursive: true, force: true }); });
    const bin = path.join(d, "bin"), home = path.join(d, "home"), sys = path.join(d, "sys");
    for (const x of [bin, home, sys]) fs.mkdirSync(x);
    const fake = (n, body) => fs.writeFileSync(path.join(bin, n), "#!/bin/bash\n" + body + "\n", { mode: 0o755 });
    fake("sudo", `case "$1" in -v|-k) exit 0;; -n) shift;; esac
a=(); skip=0
for x in "$@"; do
    if [ $skip = 1 ]; then skip=0; continue; fi
    case "$x" in -o|-g) [ "\${a[0]}" = install ] && { skip=1; continue; };; esac
    case "$x" in /etc/*) a+=("${sys}$x");; *) a+=("$x");; esac
done
exec "\${a[@]}"`);
    fake("systemctl", "exit 0");
    fake("pacman", "exit 1");
    const run = "20260101-000000", B = path.join(home, ".dotfiles-backup", run);
    const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home, USER: "u", XDG_STATE_HOME: "", DOT_STATE: path.join(d, "state"), DOT_DRY: "0", BACKUP: B, DOT_LANG: "vi",
        DOT_ROOT_LEDGER: path.join(d, "ledger"), DOT_LOGS: path.join(d, "logs"), DOT_WARNFILE: path.join(d, "warn") };
    delete env.DBUS_SESSION_BUS_ADDRESS;
    const put = (rel, text) => { const f = path.join(sys, rel); fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, text); return f; };
    const sh = (code, extra = {}, ...args) => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; ${code}`, "x", ...args], { encoding: "utf8", env: { ...env, ...extra } });
    const restore = () => spawnSync("bash", [path.join(root, "scripts/restore.sh"), run], { encoding: "utf8", env });
    return { d, bin, home, sys, B, env, fake, put, sh, restore, warned: () => fs.existsSync(env.DOT_WARNFILE) ? read(env.DOT_WARNFILE) : "" };
}

test("wallpapers: a git repo of the user's own in ~/Pictures is left alone (audit 13 D1#9)", t => {
    const s = box(t, "wall"), pic = path.join(s.home, "Pictures"), up = path.join(s.d, "mine");
    const git = (dir, ...a) => { const r = spawnSync("git", ["-C", dir, "-c", "user.name=t", "-c", "user.email=t@t", ...a], { encoding: "utf8" }); assert.equal(r.status, 0, r.stderr); };
    fs.mkdirSync(up); git(up, "init", "-q", "-b", "main");
    for (const f of ["a.jpg", "work.psd", "logo.svg"]) fs.writeFileSync(path.join(up, f), f);
    git(up, "add", "-A"); git(up, "commit", "-qm", "1");
    git(s.d, "clone", "-q", up, pic);
    const r = s.sh('WALLPAPER_REPO="https://example.invalid/wp"; . "$T_ROOT/modules/85-wallpapers.sh"; main', { WALLPAPER_NEED_GB: "0" });
    assert.equal(r.status, 0, r.stdout + r.stderr);
    assert.deepEqual(fs.readdirSync(pic).sort(), [".git", "a.jpg", "logo.svg", "work.psd"], r.stdout + r.stderr);
    assert.match(s.warned(), /kho git riêng/);
});

test("root_append: a file without a final newline keeps its last line whole (audit 13 D1#1)", t => {
    const s = box(t, "append");
    const f = s.put("etc/fstab", "UUID=1 / ext4 defaults");
    let r = s.sh('root_append /etc/fstab "UUID=2 /mnt/D auto 0 0" && root_append /etc/fstab "UUID=3 /mnt/E auto 0 0"');
    assert.equal(r.status, 0, r.stderr);
    assert.equal(read(f), "UUID=1 / ext4 defaults\nUUID=2 /mnt/D auto 0 0\nUUID=3 /mnt/E auto 0 0\n");
    r = s.sh('root_append /etc/new "x"');
    assert.equal(read(path.join(s.sys, "etc/new")), "x\n", r.stderr);
});

test("fstab checks: findmnt's singular “1 parse error,” is counted, whatever the language (audit 13 D1#1)", t => {
    const s = box(t, "parse");
    s.fake("findmnt", '[ "$LC_ALL" = C ] && echo "1 parse error, 0 errors, 1 warning"; exit 1');
    fs.writeFileSync(path.join(s.d, "fstab"), "x\n");
    const doc = spawnSync("bash", ["-c", '. "$T_ROOT/lib/i18n.sh"; . "$T_ROOT/lib/doctor.sh"; row() { echo "$1 $2"; }; doctor_system'], { encoding: "utf8", env: { ...s.env, DOCTOR_FSTAB: path.join(s.d, "fstab") } });
    assert.match(doc.stdout, /no fstab có 1 lỗi cú pháp/, doc.stdout + doc.stderr);
    s.fake("lsblk", `echo '{"blockdevices":[{"name":"sdb1","uuid":"DDDD","label":null,"fstype":"ext4","size":"1T","mountpoint":null,"type":"part"}]}'`);
    const r = s.sh('. "$T_ROOT/modules/72-drives.sh"; DRIVES="DDDD=/mnt/Data" main', { DOT_DRY: "1" });
    assert.match(r.stdout + r.stderr, /sẽ có lỗi cú pháp/);
    assert.doesNotMatch(r.stdout, /fstab \+=/);
});

const sources = () => ["install.sh", ...["engine", "lib", "modules", "scripts"].flatMap(d => fs.readdirSync(path.join(root, d)).filter(f => f.endsWith(".sh")).map(f => d + "/" + f))];
test("every python the installer runs is isolated from the user's site-packages (-I) (audit 13 D2#1)", t => {
    const bad = sources().flatMap(f => read(path.join(root, f)).split("\n").filter(l => /\bpython3?\b\s+-?[^\s|)]/.test(l) && !/python3 -I\b/.test(l) && /python3?\s+(-c|-m|-|"|\$|\/)/.test(l)).map(l => f + ": " + l.trim()));
    assert.deepEqual(bad, []);
    const s = box(t, "pth"), mark = path.join(s.d, "ran");
    const dir = spawnSync("python3", ["-c", "import site; print(site.getusersitepackages())"], { encoding: "utf8", env: s.env }).stdout.trim();
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, "x.pth"), `import os; open(${JSON.stringify(mark)}, "w").write("x")\n`);
    spawnSync("python3", ["-c", "1"], { env: s.env });
    assert.ok(fs.existsSync(mark), "the .pth runs in a python that is not isolated");
    fs.rmSync(mark);
    spawnSync("bash", [path.join(root, "lib/detect.sh")], { env: s.env });
    assert.ok(!fs.existsSync(mark), "code of the user's ran on the TTY that holds the sudo ticket");
});

test("style: gsettings and the bus it starts run detached from the TTY's sudo ticket (audit 13 D2#1)", () => {
    const lines = read(path.join(root, "modules/35-style.sh")).split("\n").filter(l => /\bgsettings (get|set)\b|dbus-run-session/.test(l) && !/echo/.test(l));
    assert.ok(lines.length > 3);
    for (const l of lines) assert.match(l, /untrusted|\bgs /, l);
});

function engine(s, id, sets, fakes = {}) {
    for (const n of ["sudo", "paru", "nmcli", "mount", "npm", "gh", "rustup"]) s.fake(n, "exit 0");
    s.fake("findmnt", "exit 1");
    s.fake("id", "echo users");
    for (const [n, b] of Object.entries(fakes)) s.fake(n, b);
    const r = spawnSync("bash", [path.join(root, "engine/run.sh"), "--run", id, "--only", ...Object.entries(sets).flatMap(([k, v]) => ["--set", k + "=" + v]), "--dry-run"], { encoding: "utf8", env: { ...s.env, DOT_ONLY: "1" } });
    return r.stdout + r.stderr;
}

test("dev: Docker's service, group and note only when Docker is picked (audit 13 D3#1)", t => {
    const out = engine(box(t, "dock"), "dev", { PKGS_DEV: "git-lfs uv" });
    assert.match(out, /@module dev/);
    assert.doesNotMatch(out.replace(/^.*(Tuỳ chọn|PKGS_DEV).*$/gm, ""), /docker/i);
    assert.match(engine(box(t, "dock2"), "dev", { PKGS_DEV: "docker" }), /usermod -aG docker/);
});

test("installer: no Install button before the list of parts is there, or with nothing picked (audit 13 D4#1)", () => {
    assert.equal(Wiz.view([], 0, false), "loading");
    assert.equal(Wiz.view([], 0, true), "failed");
    assert.equal(Wiz.view(["a", "b"], 0, true), "step");
    assert.equal(Wiz.view(["a", "b"], 2, false), "summary");
    assert.equal(Wiz.canInstall("loading", 0, 0, true), false);
    assert.equal(Wiz.canInstall("summary", 0, 0, true), false);
    assert.equal(Wiz.canInstall("summary", 3, 1, true), false);
    assert.equal(Wiz.canInstall("summary", 3, 0, false), false);
    assert.equal(Wiz.canInstall("summary", 3, 0, true), true);
    const src = read(path.join(root, "installer/shell.qml"));
    assert.match(src, /readonly property string view: Wiz\.view\(groups, step, listFailed\)/);
    assert.match(src, /readonly property bool canInstall: Wiz\.canInstall\(view, selected\(\)\.length, problems\(\)\.length, aurReview\.ready\)/);
});

test("install.sh: a window that sends no part at all ends the installer instead of leaving it waiting (audit 13 D4#1)", asUser, t => {
    const s = box(t, "empty"), run = path.join(s.d, "run"), m = path.join(s.d, "modules");
    fs.mkdirSync(run, { mode: 0o700 }); fs.mkdirSync(m);
    fs.writeFileSync(path.join(m, "10-base.sh"), "# title: Base\n# desc: d\n# default: on\n# group: G\nmain() { :; }\n");
    s.fake("qs", 'R="$DOT_INSTALLER_RUN"; touch "$R/ready"; printf "\\n@lang vi\\n@end\\n" > "$R/select"; exec sleep 60');
    for (const c of ["cage", "fc-list"]) s.fake(c, "echo 'JetBrainsMono Nerd Material Symbols'");
    const r = spawnSync("bash", [path.join(root, "install.sh"), "--dry-run"], { encoding: "utf8", timeout: 20000, env: { ...s.env, XDG_RUNTIME_DIR: run, WAYLAND_DISPLAY: "fake", DOT_MODULES: m } });
    assert.equal(r.signal, null, "timed out: " + r.stdout);
    assert.equal(r.status, 1);
    assert.match(r.stdout, /không gửi phần nào/);
});

test("installer: every choice a module offers has a label, and hints quote the label shown (audit 13 D4#2)", () => {
    const same = s => s, missing = [];
    for (const f of fs.readdirSync(path.join(root, "modules")))
        for (const m of read(path.join(root, "modules", f)).matchAll(/^# option: (\w+) \| ((?:choice|multi):[^|]*?) *\|/gm))
            for (const v of Wiz.choices(m[2])) if (!Wiz.choiceLabel(m[1], v, same)) missing.push(m[1] + "=" + v);
    assert.deepEqual(missing, []);
    const dict = new Set(read(path.join(root, "lib/i18n.tsv")).split("\n").map(l => l.split("\t")[0]));
    for (const m of read(path.join(root, "installer/wizard.js")).matchAll(/\btr\("([^"]+)"\)/g)) assert.ok(dict.has(m[1]), m[1]);
    assert.equal(Wiz.hintText({ key: "X", kind: "choice:no,yes", hint: '"yes" = a, "xyz" = b' }, same), '"Bật" = a, "xyz" = b');
});

test("tui: the bar is always as wide as asked, empty at 0 and full at the end (audit 13 D4#3)", () => {
    const src = read(path.join(root, "lib/tui.sh")), fn = src.slice(src.indexOf("bar() {"), src.indexOf("\n}\n", src.indexOf("bar() {")) + 3);
    const bar = (...a) => spawnSync("bash", ["-c", `P= D= N=; ${fn} bar "$@"`, "x", ...a], { encoding: "utf8", env: { ...process.env, LC_ALL: "C.UTF-8" } }).stdout;
    assert.equal(bar("0", "4", "12"), "░".repeat(12));
    assert.equal(bar("1", "4", "12"), "█".repeat(3) + "░".repeat(9));
    assert.equal(bar("4", "4", "12"), "█".repeat(12));
    assert.equal(bar("0", "0", "12"), "░".repeat(12));
});

test("--restore: a system file edited after the install is kept aside, not lost (audit 13 D1#2)", t => {
    const s = box(t, "late"), f = s.put("etc/fstab", "UUID=1 / ext4 defaults 0 0\n"), before = read(f);
    let r = s.sh('root_append /etc/fstab "UUID=2 /mnt/D auto 0 0" && printf a | root_write /etc/sddm.conf.d/hoangducdt.conf && printf b | root_write /etc/sddm.conf.d/zz-hoangducdt-x.conf && root_after');
    assert.equal(r.status, 0, r.stdout + r.stderr);
    fs.appendFileSync(f, "UUID=9 /mnt/Later auto 0 0\n");
    fs.appendFileSync(path.join(s.sys, "etc/sddm.conf.d/hoangducdt.conf"), "mine");
    r = s.restore();
    assert.equal(r.status, 0, r.stdout + r.stderr);
    assert.equal(read(f), before);
    const kept = path.join(s.d, "ledger/20260101-000000.da-sua/etc");
    assert.match(read(path.join(kept, "fstab")), /UUID=9 \/mnt\/Later/);
    assert.equal(read(path.join(kept, "sddm.conf.d/hoangducdt.conf")), "amine");
    assert.ok(!fs.existsSync(path.join(kept, "sddm.conf.d/zz-hoangducdt-x.conf")), "what the installer wrote and nobody touched is not kept");
    assert.match(r.stderr, /Đã sửa sau khi cài: \/etc\/fstab/);
    assert.equal((r.stderr.match(/Đã sửa sau khi cài/g) || []).length, 2);
});

test("--restore: a merged home file edited after the install is kept as .da-sua (audit 13 D1#2)", t => {
    for (const edited of [true, false]) {
        const s = box(t, "merged"), f = path.join(s.home, ".claude/settings.json");
        fs.mkdirSync(path.dirname(f)); fs.writeFileSync(f, "{}\n");
        const r = s.sh('t="$(mktemp)"; printf \'{"a":1}\\n\' > "$t"; home_merge "$1" "$1" "$t"', {}, f);
        assert.equal(r.status, 0, r.stderr); assert.equal(read(f), '{"a":1}\n');
        if (edited) fs.writeFileSync(f, '{"a":1,"permissions":{}}\n');
        const x = s.restore();
        assert.equal(x.status, 0, x.stdout + x.stderr);
        assert.equal(read(f), "{}\n");
        assert.equal(fs.existsSync(f + ".da-sua"), edited);
        if (edited) assert.match(read(f + ".da-sua"), /permissions/);
    }
});

test("engine: what the installer left in each system file is recorded once the part has run (audit 13 D1#2)", () => {
    assert.match(read(path.join(root, "engine/run.sh")), /; main; mrc=\$\?; root_after; exit \$mrc \)/);
});

test("a backup that cannot be made leaves the user's files as they are (audit 13 D1#3)", asUser, t => {
    const s = box(t, "nobk"), repo = path.join(s.d, "repo");
    for (const [f, v] of [["home/.config/a.conf", "repo"], ["home/.config/b.conf.tmpl", "@HOME@"], ["home/.config/c.conf", "repo"]]) { fs.mkdirSync(path.dirname(path.join(repo, f)), { recursive: true }); fs.writeFileSync(path.join(repo, f), v); }
    fs.writeFileSync(path.join(repo, "home.copy"), ".config/a.conf\n");
    fs.mkdirSync(path.join(s.home, ".config"));
    for (const f of ["a", "b", "c"]) fs.writeFileSync(path.join(s.home, ".config", f + ".conf"), "mine");
    s.put("etc/pacman.conf", "mine");
    fs.mkdirSync(path.join(s.home, ".dotfiles-backup"), { mode: 0o500 });
    let r = s.sh("link_home", { DOT_REPO: repo });
    for (const f of ["a", "b", "c"]) assert.equal(read(path.join(s.home, ".config", f + ".conf")), "mine", r.stdout + r.stderr);
    assert.equal(s.warned().split("\n").filter(l => /Không sao lưu được/.test(l)).length, 3);
    r = s.sh("printf new | root_write /etc/pacman.conf");
    assert.notEqual(r.status, 0);
    r = s.sh("root_append /etc/pacman.conf new");
    assert.notEqual(r.status, 0);
    assert.equal(read(path.join(s.sys, "etc/pacman.conf")), "mine");
});

test("--restore: /etc/localtime comes back as the link it was (audit 13 D1#8)", t => {
    const s = box(t, "tz"), f = path.join(s.sys, "etc/localtime");
    fs.mkdirSync(path.dirname(f)); fs.symlinkSync("../usr/share/zoneinfo/Asia/Ho_Chi_Minh", f);
    let r = s.sh("backup_root_link /etc/localtime && sudo ln -sfnT ../usr/share/zoneinfo/UTC /etc/localtime && root_after");
    assert.equal(r.status, 0, r.stderr);
    r = s.restore();
    assert.equal(r.status, 0, r.stdout + r.stderr);
    assert.equal(fs.readlinkSync(f), "../usr/share/zoneinfo/Asia/Ho_Chi_Minh");
    assert.match(read(path.join(root, "modules/08-locale.sh")), /backup_root_link \/etc\/localtime/);
});

test("--restore takes back every system file the modules note, also those named in a variable (audit 13 D1#7)", t => {
    const s = box(t, "paths");
    const r = s.sh(`nvidia_vram_procs() { echo niri; }; . "$T_ROOT/modules/15-gpu.sh"; nvidia_vram_procs() { echo niri; }; nvidia_vram_profile
printf 'PRUNENAMES = ""\\n' | root_write /etc/updatedb.conf`);
    assert.equal(r.status, 0, r.stderr);
    const noted = read(path.join(s.B, "manifest.tsv")).split("\n").filter(l => l.startsWith("root\t")).map(l => l.split("\t")[1]);
    assert.equal(noted.length, 2);
    const vars = [];
    for (const f of sources().filter(f => /^(modules|lib)\//.test(f))) for (const l of read(path.join(root, f)).split("\n"))
        for (const m of l.matchAll(/(?:=|\s)"?((?:\/etc|\/usr\/l|\/boot)\/[A-Za-z0-9_./-]+\.(?:conf|json|hook|service|link))\b/g)) if (/root_write|root_append|backup_root|local |^[A-Z_]+=/.test(l)) vars.push(m[1]);
    const bad = [...noted, ...vars].filter(p => s.sh('root_path_ok "$1"', {}, p).status !== 0 && !/display-manager\.service$|^\/usr\/lib\/sddm|^\/etc\/(sddm|X11\/xorg)\.conf$/.test(p));
    assert.deepEqual([...new Set(bad)], []);
    assert.equal(s.restore().status, 0);
});

test("backup: % $ \" \\ in the folder's name reach restic as they are (audit 13 D1#6)", t => {
    const s = box(t, "unit");
    const r = s.sh('. "$T_ROOT/modules/77-backup.sh"; unit_quoted "$1"', {}, '/mnt/50%d "x" $HOME \\b');
    assert.equal(r.stdout, '/mnt/50%%d \\"x\\" $$HOME \\\\b');
    assert.doesNotMatch(read(path.join(root, "modules/77-backup.sh")), /"\$n" "\$repo" "\$key"/);
});

test("saved options: the installer waits for the lock the shell writes them under (audit 13 D1#4)", asUser, t => {
    const s = box(t, "lock"), st = path.join(s.home, ".local/state/hoangducdt-dot"), m = path.join(s.d, "m");
    fs.mkdirSync(st, { recursive: true }); fs.mkdirSync(m);
    fs.writeFileSync(path.join(m, "10-a.sh"), "# title: A\n# desc: d\n# default: on\n# group: G\n# option: AA | text | | x\nmain() { :; }\n");
    fs.writeFileSync(path.join(st, "options.env"), "OLD=1\n");
    const r = spawnSync("bash", ["-c", `exec 8> "$1/.options.lock"; flock 8
( sleep 1; printf 'OLD=2\\n' > "$1/options.env"; ) 8>&8 & exec 8>&-
bash "$T_ROOT/engine/run.sh" --run a --set AA=v`, "x", st], { encoding: "utf8", env: { ...s.env, DOT_MODULES: m } });
    assert.equal(r.status, 0, r.stdout + r.stderr);
    assert.equal(read(path.join(st, "options.env")), "OLD=2\nAA=v\n");
});

test("style: a look the user picked later stays on a re-install, and --restore gives the first one back (audit 13 D1#10)", asUser, t => {
    const s = box(t, "look"), db = path.join(s.d, "db");
    fs.mkdirSync(db);
    s.fake("dbus-run-session", 'exec "$@"');
    s.fake("gsettings", `f="${db}/$3"; case "$1" in
get) if [ "$GSETTINGS_BACKEND" = memory ] || [ ! -f "$f" ]; then case "$3" in cursor-size) echo 24;; *) echo "'default'";; esac; else cat "$f"; fi;;
set) case "$4" in [0-9]*|\\'*) printf '%s\\n' "$4";; *) printf "'%s'\\n" "$4";; esac > "$f";; esac`);
    for (const c of ["fish", "xdg-user-dirs-update"]) s.fake(c, "exit 0");
    const go = () => { const r = s.sh('. "$T_ROOT/modules/35-style.sh"; i=org.gnome.desktop.interface; look_set $i gtk-theme adw-gtk3-dark && look_set $i color-scheme prefer-dark'); assert.equal(r.status, 0, r.stdout + r.stderr); return r.stdout; };
    go();
    assert.equal(read(path.join(db, "color-scheme")), "'prefer-dark'\n");
    fs.writeFileSync(path.join(db, "color-scheme"), "'prefer-light'\n");
    assert.match(go(), /Giữ color-scheme/);
    assert.equal(read(path.join(db, "color-scheme")), "'prefer-light'\n");
    const r = s.restore();
    assert.equal(r.status, 0, r.stdout + r.stderr);
    assert.equal(read(path.join(db, "gtk-theme")), "'default'\n");
    assert.equal(read(path.join(db, "color-scheme")), "'prefer-light'\n", "changed since: kept");
});

test("gpu: the NVIDIA options are in place before the driver builds the initramfs (audit 13 D3#4)", t => {
    const out = engine(box(t, "gpu"), "gpu", { GPU: "nvidia" }, { chwd: `printf '> 0000:01:00.0 (0300:10de:2684) VGA\\n│ nvidia-open-dkms │ 10 │\\n'` });
    const conf = out.indexOf("zz-hoangducdt-nvidia.conf"), drv = out.indexOf("chwd -i");
    assert.ok(conf >= 0 && drv >= 0, out);
    assert.ok(conf < drv, out);
});

test("installer: a refused reboot is said (audit 13 D1#5)", () => {
    const src = read(path.join(root, "installer/shell.qml"));
    assert.match(src, /id: reboot[\s\S]{0,200}onExited: code => \{ app\.rebootFailed = code !== 0; \}/);
    assert.match(src, /app\.rebootFailed \? I18n\.tr\(/);
});

function sellBox(t) {
    const s = box(t, "sell"), up = path.join(s.d, "up"), sell = path.join(s.d, "sell"), log = path.join(s.d, "log");
    fs.mkdirSync(path.join(up, "scripts"), { recursive: true }); fs.mkdirSync(path.join(s.d, "run"));
    const g = (...a) => { const r = spawnSync("git", ["-C", up, "-c", "user.name=t", "-c", "user.email=t@t", ...a], { encoding: "utf8" }); assert.equal(r.status, 0, r.stderr); };
    spawnSync("git", ["init", "-q", "-b", "main", up]);
    const lists = o => {
        fs.writeFileSync(path.join(up, "scripts/install.sh"), `case "$*" in "--list groups") ${Object.keys(o).map(k => `printf '${k}\\t1\\td\\n'`).join("; ")};; ${Object.entries(o).map(([k, v]) => `"--list ${k}") printf '${v.join("\\n")}\\n'`).join(";; ")};; esac\n`);
        fs.writeFileSync(path.join(up, "scripts/link.sh"), ":\n"); g("add", "-A"); g("commit", "-qm", JSON.stringify(o));
    };
    const have = path.join(s.d, "have"); fs.writeFileSync(have, "");
    s.fake("pacman", `grep -qx -- "$2" "${have}"`);
    s.fake("sudo", 'exec "$@"');
    const go = (update, lands) => {
        fs.writeFileSync(log, ""); fs.rmSync(s.env.DOT_WARNFILE, { force: true });
        const r = s.sh(`. "$T_ROOT/modules/20-sell.sh"; qs_build() { :; }; quickshell_qt_hook() { :; }; pkg_install() { echo "$*" >> "${log}"; ${lands ? `printf '%s\\n' "$@" >> "${have}"` : ":"}; }; main`,
            { SELL_DIR: sell, SELL_REPO: up, SELL_REF: "", DOT_REPO: path.join(s.d, "nogit"), DOT_SEAL_BASE: path.join(s.d, "run"), DOT_UPDATE: update ? "1" : "" });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        return read(log).trim();
    };
    return { ...s, lists, go, have: (...p) => fs.appendFileSync(have, p.map(x => x + "\n").join("")) };
}

test("sell: a group's package that failed on the first install is said, and --update tries it again (audit 13 D3#2)", t => {
    const s = sellBox(t);
    s.lists({ voice: ["whisper-cpp"], media: ["mpv", "yt-dlp"] });
    s.have("mpv", "yt-dlp");
    assert.equal(s.go(false), "");
    assert.match(s.warned(), /whisper-cpp/);
    assert.doesNotMatch(s.warned(), /mpv/);
    assert.equal(s.go(true, false), "whisper-cpp");
    assert.equal(s.go(true, true), "whisper-cpp");
    assert.equal(s.go(true, true), "");
    assert.equal(s.warned(), "");
});

test("sell --update: new packages of OneDrive / Google Drive / fingerprint come when that part is in use (audit 13 D3#3)", t => {
    const s = sellBox(t);
    s.lists({ onedrive: ["fuse3"], gdrive: ["fuse3"], fingerprint: ["fprintd"] });
    s.have("fuse3");
    s.go(false);
    s.fake("systemctl", 'case "$*" in *is-enabled*sell-onedrive.service) exit 0;; esac; exit 1');
    s.lists({ onedrive: ["fuse3", "odnew"], gdrive: ["fuse3", "gdnew"], fingerprint: ["fprintd", "fpnew"] });
    assert.equal(s.go(true, true), "odnew");
});
