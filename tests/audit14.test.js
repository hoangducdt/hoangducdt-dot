const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const root = path.join(__dirname, "..");
process.env.T_ROOT = root;

const read = f => fs.readFileSync(f, "utf8");
function box(t, tag) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-a14-" + tag + "-"));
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

const DOCKER = '. "$T_ROOT/modules/73-docker.sh"; __UNITS__ pkg_install() { :; }; main';
function docker(t, tag) {
    const s = box(t, tag), data = path.join(s.d, "disk/Docker"), lib = path.join(s.d, "lib");
    fs.mkdirSync(path.dirname(data));
    s.fake("chown", "exit 0"); s.fake("gpasswd", "exit 0");
    s.fake("findmnt", `case "$*" in *FSTYPE*) echo ext4;; *) echo "${path.dirname(data)}";; esac`);
    s.fake("usermod", `echo "usermod $*" >> "${s.d}/calls"`);
    s.fake("id", 'case "$*" in -nG) echo u;; *) exec /usr/bin/id "$@";; esac');
    const main = (extra = {}, dir = data) => s.sh(DOCKER.replace("__UNITS__", `DOCKER_UNITS_SEEN="${extra.units || path.join(s.d, "no-units")}"; DOCKER_DIR="${dir}";`), { DOCKER_LIB: lib, DOCKER_ETC: path.join(s.d, "etc"), ...extra });
    return { ...s, data, lib, main, calls: () => fs.existsSync(s.d + "/calls") ? read(s.d + "/calls") : "" };
}
const manifest = s => read(path.join(s.B, "manifest.tsv")).split("\n").filter(Boolean).map(l => l.split("\t"));

test("docker: --restore takes back everything its part wrote, and says where the data is (audit 14 R3#1, R2#5)", t => {
    const s = docker(t, "restore"), units = path.join(s.sys, "etc/systemd/system");
    let r = s.main();
    assert.equal(r.status, 0, r.stdout + r.stderr);
    const noted = manifest(s).filter(l => l[0] === "root").map(l => l[1]);
    assert.equal(noted.length, 4);
    assert.deepEqual(noted.filter(p => s.sh('root_path_ok "$1"', {}, p).status !== 0), []);
    assert.ok(fs.existsSync(path.join(units, "var-lib-docker.mount")));
    fs.appendFileSync(path.join(s.B, "manifest.tsv"), `root\t${s.data}/.hoangducdt-docker\tnew\n`);
    r = s.restore();
    assert.equal(r.status, 0, r.stdout + r.stderr);
    assert.ok(fs.existsSync(path.join(s.B, "restored")));
    assert.deepEqual(noted.filter(p => fs.existsSync(path.join(s.sys, p))), []);
    assert.ok((r.stdout + r.stderr).includes(s.data), "the folder is named");
    assert.ok(fs.existsSync(path.join(s.data, ".hoangducdt-docker")) && fs.existsSync(path.join(s.data, "docker")), "the data stays");
});

test("docker: a marker that is a link, or files that are not ours, stop it before anything is written (audit 14 R2#4)", t => {
    const s = docker(t, "marker"), secret = path.join(s.d, "secret");
    fs.writeFileSync(secret, "secret\n", { mode: 0o600 });
    fs.mkdirSync(s.data); fs.symlinkSync(secret, path.join(s.data, ".hoangducdt-docker"));
    const r = s.main();
    assert.notEqual(r.status, 0);
    assert.equal(read(secret), "secret\n");
    assert.ok(!fs.existsSync(path.join(s.sys, "etc/systemd")));
    assert.equal(spawnSync("grep", ["-r", "secret", s.B]).status === 0, false, "no copy of it");
});

test("backup_root: the copy of a file reached through a link has that file's own mode (audit 14 R2#4)", t => {
    const s = box(t, "mode"), f = s.put("etc/real", "x");
    fs.chmodSync(f, 0o600); fs.symlinkSync("real", path.join(s.sys, "etc/link"));
    const r = s.sh("backup_root /etc/link");
    assert.equal(r.status, 0, r.stderr);
    assert.equal(fs.statSync(path.join(s.B, "root/etc/link")).mode & 0o777, 0o600);
});

test("docker: run again with the same folder says nothing new, also when the data went to its Docker subfolder (audit 14 R3#2)", t => {
    const s = docker(t, "again"), units = path.join(s.sys, "etc/systemd/system");
    fs.mkdirSync(s.data); fs.writeFileSync(path.join(s.data, "mine.txt"), "x");
    assert.equal(s.main().status, 0, s.warned());
    assert.match(read(path.join(units, "var-lib-docker.mount")), new RegExp(`^What=${s.data}/Docker/docker$`, "m"));
    fs.mkdirSync(path.join(s.lib, "docker/x"), { recursive: true });
    assert.equal(s.main({ units }).status, 0);
    assert.equal(s.warned(), "");
});

test("docker: data already there is a warning once, not on every repair (audit 14 R4#11)", t => {
    const s = docker(t, "told");
    fs.mkdirSync(path.join(s.lib, "docker/x"), { recursive: true });
    assert.equal(s.main().status, 0);
    assert.match(s.warned(), /đã có dữ liệu/);
    fs.rmSync(path.join(s.d, "warn"));
    assert.equal(s.main().status, 0);
    assert.equal(s.warned(), "");
    s.main({}, s.data + "2");
    assert.match(s.warned(), /Docker2/, "another folder is asked about again");
});

test("docker: a link to a folder whose name a unit cannot hold is refused (audit 14 R2#13)", t => {
    const s = docker(t, "chars");
    fs.mkdirSync(path.join(s.d, "disk/a%h")); fs.symlinkSync("a%h", s.data);
    assert.notEqual(s.main().status, 0);
    assert.ok(!fs.existsSync(path.join(s.sys, "etc/systemd")));
});

test("docker: the group and the reminder to sign in again come even when the service does not start (audit 14 R3#11)", t => {
    const s = docker(t, "group");
    s.fake("systemctl", 'case "$*" in *enable*) exit 1;; esac; exit 0');
    assert.notEqual(s.main().status, 0);
    assert.match(s.calls(), /usermod -aG docker/);
    assert.match(read(path.join(s.home, ".local/state/hoangducdt-dot/next-steps")), /^docker-relogin$/m);
});
