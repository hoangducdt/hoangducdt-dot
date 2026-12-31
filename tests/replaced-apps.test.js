const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const root = path.join(__dirname, "..");

const REPLACED = ["nautilus", "nautilus-open-any-terminal", "nautilus-python", "gnome-disk-utility", "micro", "cachyos-micro-settings",
    "ark", "meld", "pavucontrol", "mission-center", "vlc", "vlc-plugins-all", "ghost-downloader-git"];
const lists = fs.readdirSync(path.join(root, "packages")).filter(f => f.endsWith(".txt") && !/^(remove|base-reference)\.txt$/.test(f));
const names = f => fs.readFileSync(f, "utf8").split("\n").map(l => l.replace(/#.*/, "").trim().split(/\s+/)[0]).filter(Boolean);
const files = dir => fs.readdirSync(dir, { withFileTypes: true }).flatMap(e => e.isDirectory() ? files(path.join(dir, e.name)) : [path.join(dir, e.name)]);

test("an app the shell replaces is in no package list", () => {
    for (const f of lists) {
        const all = names(path.join(root, "packages", f));
        assert.deepEqual(all.filter(n => REPLACED.includes(n)), [], f);
    }
});

test("nothing the installer copies or says is about an app the shell replaces", () => {
    const about = /nautilus|gnome-disk|cachyos-micro|\bmicro\.desktop|config\/micro\b|\bark\b/i;
    const from = ["home", "modules", "installer"].flatMap(d => files(path.join(root, d))).filter(f => /\.(sh|py|json|js|qml|list|kdl|conf|fish|desktop)$/.test(f));
    assert.deepEqual(from.filter(f => about.test(path.relative(root, f)) || about.test(fs.readFileSync(f, "utf8"))).map(f => path.relative(root, f)), []);
    assert.ok(!fs.existsSync(path.join(root, "home/.config/micro")));
});

const sync = "/var/lib/pacman/sync", shell = path.join(process.env.SELL_DIR || path.join(root, "../hoangducdt-sell"), "packages");
const noSync = !(fs.existsSync(sync) && fs.readdirSync(sync).some(f => f.endsWith(".db"))) && "no pacman databases";

function comesIn(wanted) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-res-"));
    try {
        fs.mkdirSync(path.join(d, "local")); fs.symlinkSync(sync, path.join(d, "sync"));
        const pacman = (...a) => spawnSync("pacman", [...a.slice(0, 1), "--dbpath", d, ...a.slice(1)], { encoding: "utf8", env: { ...process.env, LC_ALL: "C" }, maxBuffer: 1 << 26 });
        const known = new Set(pacman("-Ssq").stdout.split("\n"));
        const list = wanted.filter(n => known.has(n));
        assert.ok(list.length > wanted.length / 2);
        const r = pacman("-Sp", "--print-format", "%n", "--", ...list);
        assert.equal(r.status, 0, r.stderr);
        return r.stdout.split("\n");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
}

test("no app the shell replaces comes in through what the packages depend on", { skip: noSync }, () => {
    const all = comesIn(["core", "apps", "gaming", "dev"].flatMap(l => names(path.join(root, "packages", l + ".txt"))));
    assert.ok(all.includes("niri"));
    assert.deepEqual(all.filter(n => REPLACED.includes(n)), []);
});

test("nor through what the shell's own packages depend on", { skip: noSync || !fs.existsSync(shell) && "no shell next to this repo" }, () => {
    assert.deepEqual(comesIn(["required", "optional"].flatMap(l => names(path.join(shell, l + ".txt")))).filter(n => REPLACED.includes(n)), []);
});
