// 4.26: before anything is installed, the system changes are listed (engine/run.sh --plan → lib/plan.sh:
// the graphical summary, the text installer, install.sh --plan) — made by a dry run of the same parts
// with the same options, each change noted by the helper that would make it (lib/common.sh plan).
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path");
const { spawnSync } = require("node:child_process");
const root = path.join(__dirname, "..");

function bed(main, opts = "") {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-plan-"));
    const m = path.join(d, "modules"); fs.mkdirSync(m);
    fs.writeFileSync(path.join(m, "10-base.sh"), "# title: B\n# desc: d\n# default: on\n# group: G\n# required: yes\nmain() { :; }\n");
    fs.writeFileSync(path.join(m, "50-x.sh"), "# title: X\n# desc: d\n# default: off\n# group: G\n" + opts + "main() {\n" + main + "\n}\n");
    const bin = path.join(d, "bin"); fs.mkdirSync(bin);
    // nothing real may run: sudo / systemctl answer only reads
    fs.writeFileSync(path.join(bin, "sudo"), '#!/bin/sh\necho "REAL sudo $*" >&2; exit 1\n', { mode: 0o755 });
    fs.writeFileSync(path.join(bin, "systemctl"), '#!/bin/sh\n[ "$1" = is-enabled ] && { echo disabled; exit 0; }; echo "REAL systemctl $*" >&2; exit 1\n', { mode: 0o755 });
    const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, DOT_MODULES: m, DOT_LANG: "en", USER: "u" };
    return { d, env };
}

test("engine --plan: each system change the parts would make, once, nothing run, no install log kept", () => {
    const b = bed([
        'printf "x\\n" | root_write /etc/x.conf', 'root_append /etc/fstab "UUID=1 /mnt/D auto 0 0"', 'root_dir_note /usr/share/sddm/themes/t',
        'svc_enable --now a.service', 'svc_disable b.service', 'group_add docker', 'login_shell /usr/bin/fish',
        'ufw_allow 1714:1764/udp', 'ufw_on', 'printf "y\\n" | root_write /etc/x.conf'].join("\n"),
        "# option: OPT_A | choice:a,b | a | A\n");
    try {
        const r = spawnSync("bash", [path.join(root, "engine/run.sh"), "--plan", "x", "--set", "OPT_A=b"], { encoding: "utf8", env: b.env });
        assert.equal(r.status, 0, r.stderr);
        assert.equal(r.stdout, ["file\t/etc/x.conf", "file\t/etc/fstab", "dir\t/usr/share/sddm/themes/t", "svc\ta.service\tenable",
            "svc\tb.service\tdisable", "group\tdocker", "shell\t/usr/bin/fish", "ufw\t1714:1764/udp", "ufw\tenable"].join("\n") + "\n", "first seen first, each once");
        assert.doesNotMatch(r.stderr, /REAL/);
        assert.ok(!fs.existsSync(path.join(b.d, ".local/state/hoangducdt-dot/logs")), "a plan is not an install: no log");
        // a module id that isn't one: refused, said
        const x = spawnSync("bash", [path.join(root, "engine/run.sh"), "--plan", "nope"], { encoding: "utf8", env: b.env });
        assert.equal(x.status, 2);
        assert.match(x.stderr, /Could not list the changes/);
    } finally { fs.rmSync(b.d, { recursive: true, force: true }); }
});

test("plan.sh: the changes as text in the installer's language, grouped (files / the shell's files / services / other)", () => {
    const run = (input, lang) => spawnSync("bash", [path.join(root, "lib/plan.sh"), "--text"], { encoding: "utf8", input, env: { ...process.env, DOT_LANG: lang, TERM: "xterm" } }).stdout;
    const out = run("file\t/etc/x\nmkdir\t/mnt/D\nshellfile\t/usr/lib/hoangducdt/sddm-install\nsvc\ta.service\tenable\nsvc\tb.service\tdisable\ngroup\tdocker\nufw\tenable\nufw\t22/tcp\nnm\tLAN\n", "en");
    assert.match(out, /^System files that will be changed or created \(backed up first — install\.sh --restore puts them back\):\n {2}• \/etc\/x\n {2}• create the folder \/mnt\/D\n/);
    assert.match(out, /The shell's system files[^\n]*\n {2}• \/usr\/lib\/hoangducdt\/sddm-install\n/);
    assert.match(out, /Services[^\n]*\n {2}• enable a\.service\n {2}• disable b\.service\n/);
    assert.match(out, /Other changes[^\n]*\n {2}• add your account to the group docker\n {2}• turn on the ufw firewall\n {2}• open the firewall: 22\/tcp\n {2}• create the network profile LAN\n/);
    assert.match(run("", "vi"), /Không sửa tệp hệ thống nào/);
    assert.match(run("svc\ta\tenable\n", "zh"), /启用 a/);
});

test("the shell's system files listed before it is downloaded are the ones its installer writes (scripts/install.sh --list system)", () => {
    const sell = path.join(root, "..", "hoangducdt-sell", "scripts/install.sh");
    const src = fs.readFileSync(path.join(root, "modules/20-sell.sh"), "utf8");
    const ours = src.match(/^SELL_SYSTEM_FILES="([^"]*)"/m)[1].trim().split("\n");
    if (!fs.existsSync(sell)) return;   // (the shell repo beside this one: CI clones it)
    const theirs = spawnSync("bash", [sell, "--list", "system"], { encoding: "utf8" }).stdout.trim().split("\n");
    assert.deepEqual(ours, theirs);
});

test("the installer shows the plan before installing: graphical summary, text installer, install.sh --plan", () => {
    assert.match(fs.readFileSync(path.join(root, "installer/shell.qml"), "utf8"), /"\/lib\/plan\.sh"/);
    assert.match(fs.readFileSync(path.join(root, "lib/tui.sh"), "utf8"), /lib\/plan\.sh" "\$SEL" "\$\{SETS\[@\]\}"/);
    assert.match(fs.readFileSync(path.join(root, "install.sh"), "utf8"), /--plan\) ids=/);
});
