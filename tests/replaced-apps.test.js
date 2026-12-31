const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path");
const root = path.join(__dirname, "..");

const REPLACED = ["nautilus", "nautilus-open-any-terminal", "nautilus-python", "gnome-disk-utility", "micro", "cachyos-micro-settings",
    "ark", "meld", "pavucontrol", "mission-center", "vlc", "vlc-plugins-all", "ghost-downloader-git"];
const lists = fs.readdirSync(path.join(root, "packages")).filter(f => f.endsWith(".txt") && !/^(remove|base-reference)\.txt$/.test(f));
const files = dir => fs.readdirSync(dir, { withFileTypes: true }).flatMap(e => e.isDirectory() ? files(path.join(dir, e.name)) : [path.join(dir, e.name)]);

test("an app the shell replaces is in no package list", () => {
    for (const f of lists) {
        const names = fs.readFileSync(path.join(root, "packages", f), "utf8").split("\n").map(l => l.replace(/#.*/, "").trim().split(/\s+/)[0]);
        assert.deepEqual(names.filter(n => REPLACED.includes(n)), [], f);
    }
});

test("nothing the installer copies or says is about an app the shell replaces", () => {
    const about = /nautilus|gnome-disk|cachyos-micro|\bmicro\.desktop|config\/micro\b|\bark\b/i;
    const from = ["home", "modules", "installer"].flatMap(d => files(path.join(root, d))).filter(f => /\.(sh|py|json|js|qml|list|kdl|conf|fish|desktop)$/.test(f));
    assert.deepEqual(from.filter(f => about.test(path.relative(root, f)) || about.test(fs.readFileSync(f, "utf8"))).map(f => path.relative(root, f)), []);
    assert.ok(!fs.existsSync(path.join(root, "home/.config/micro")));
});
