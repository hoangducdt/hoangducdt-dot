const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path");
const root = path.join(__dirname, "..");

const SHIPPED = {
    "firefox.desktop": "firefox",
};

const SHELL_APPS = ["files", "edit", "view", "pdf", "play", "get", "disks"].map(a => `dev.hoangducdt.sell.${a}.desktop`);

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

test("mimeapps.list opens every kind of file a shell app can open in that app, and only web pages elsewhere", () => {
    const t = fs.readFileSync(path.join(root, "home/.config/mimeapps.list"), "utf8").split("[Added")[0];
    const at = Object.fromEntries(t.split("\n").filter(l => l.includes("=")).map(l => l.split("=")));
    const want = { "inode/directory": "files", "application/zip": "files", "application/vnd.efi.iso": "files", "application/x-cd-image": "files", "application/x-iso9660-image": "files", "application/x-raw-disk-image": "disks",
        "text/plain": "edit", "text/markdown": "edit", "application/json": "edit", "application/x-shellscript": "edit", "image/jpeg": "view", "application/pdf": "pdf", "video/mp4": "play", "audio/mpeg": "play",
        "application/x-bittorrent": "get", "x-scheme-handler/magnet": "get" };
    for (const [m, a] of Object.entries(want)) assert.equal(at[m], `dev.hoangducdt.sell.${a}.desktop`, m);
    for (const [m, id] of Object.entries(at)) if (!id.startsWith("dev.hoangducdt.sell.")) assert.match(m, /html|x-extension|x-scheme-handler\/(https?|chrome)$/);
});
