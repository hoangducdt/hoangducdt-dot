// 4.7 giám sát B: home/.config/mimeapps.list must only name .desktop files a package of the
// installer ships — an id an app writes for itself when it first runs (jetbrainsd, the Claude Code
// URL handler, a downloader's own id) does not exist on a fresh install. Apps add those back.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path");
const root = path.join(__dirname, "..");

// desktop id → the package that ships it (/usr/share/applications)
const SHIPPED = {
    "firefox.desktop": "firefox", "org.kde.ark.desktop": "ark", "gnome-disk-image-mounter.desktop": "gnome-disk-utility",
    "gimp.desktop": "gimp", "micro.desktop": "micro", "org.gnome.Nautilus.desktop": "nautilus",
};

test("mimeapps.list names only .desktop files of packages the installer installs", () => {
    const ids = [...new Set(fs.readFileSync(path.join(root, "home/.config/mimeapps.list"), "utf8").match(/[\w.+-]+\.desktop/g))];
    const pkgs = new Set(fs.readdirSync(path.join(root, "packages")).filter(f => f.endsWith(".txt"))
        .flatMap(f => fs.readFileSync(path.join(root, "packages", f), "utf8").split("\n").map(l => l.replace(/#.*/, "").trim().split(/\s+/)[0]).filter(Boolean)));
    for (const id of ids) {
        assert.ok(SHIPPED[id], id + " is not shipped by a known package (add it to SHIPPED with its package, or drop it)");
        assert.ok(pkgs.has(SHIPPED[id]), id + ": package " + SHIPPED[id] + " is not in packages/*.txt");
    }
});

// 5.4: with no inode/directory default, kitty's kitty-open.desktop wins and "open folder" opens a terminal
test("mimeapps.list opens folders in the file manager (not kitty-open)", () => {
    const t = fs.readFileSync(path.join(root, "home/.config/mimeapps.list"), "utf8");
    assert.match(t, /^\[Default Applications\][^[]*^inode\/directory=org\.gnome\.Nautilus\.desktop$/m);
});
