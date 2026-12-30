const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path");
const root = path.join(__dirname, "..");

const SHIPPED = {
    "firefox.desktop": "firefox", "gnome-disk-image-mounter.desktop": "gnome-disk-utility",
    "micro.desktop": "micro", "org.gnome.Nautilus.desktop": "nautilus",
};

const SHELL_APPS = ["dev.hoangducdt.sell.view.desktop"];

test("mimeapps.list opens pictures in the shell's image viewer, and the shell is installed by default", () => {
    const t = fs.readFileSync(path.join(root, "home/.config/mimeapps.list"), "utf8");
    assert.match(t, /^\[Default Applications\][^[]*^image\/png=dev\.hoangducdt\.sell\.view\.desktop$/m);
    assert.match(fs.readFileSync(path.join(root, "modules/20-sell.sh"), "utf8"), /^# default: on$/m);
});

test("mimeapps.list names only .desktop files of packages the installer installs", () => {
    const ids = [...new Set(fs.readFileSync(path.join(root, "home/.config/mimeapps.list"), "utf8").match(/[\w.+-]+\.desktop/g))];
    const pkgs = new Set(fs.readdirSync(path.join(root, "packages")).filter(f => f.endsWith(".txt"))
        .flatMap(f => fs.readFileSync(path.join(root, "packages", f), "utf8").split("\n").map(l => l.replace(/#.*/, "").trim().split(/\s+/)[0]).filter(Boolean)));
    for (const id of ids) {
        if (SHELL_APPS.includes(id)) continue;
        assert.ok(SHIPPED[id], id + " is not shipped by a known package (add it to SHIPPED with its package, or drop it)");
        assert.ok(pkgs.has(SHIPPED[id]), id + ": package " + SHIPPED[id] + " is not in packages/*.txt");
    }
});

test("mimeapps.list opens folders in the file manager (not kitty-open)", () => {
    const t = fs.readFileSync(path.join(root, "home/.config/mimeapps.list"), "utf8");
    assert.match(t, /^\[Default Applications\][^[]*^inode\/directory=org\.gnome\.Nautilus\.desktop$/m);
});
