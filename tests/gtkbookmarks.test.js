// 5.4: Nautilus sidebar pins Downloads / Documents / Music / Pictures / Videos (GTK bookmarks file),
// keeping the person's own bookmarks and never adding one twice.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path");
const { spawnSync } = require("node:child_process");
const script = path.join(__dirname, "..", "scripts/gtk-bookmarks.sh");

function setup() {
    const h = fs.mkdtempSync(path.join(os.tmpdir(), "hd-bm-"));
    const bin = path.join(h, "bin"); fs.mkdirSync(bin);
    const dirs = { DOWNLOAD: "Downloads", DOCUMENTS: "Tài liệu", MUSIC: "Music", PICTURES: "Pictures", VIDEOS: "Videos", DESKTOP: "Desktop" };
    for (const d of Object.values(dirs)) fs.mkdirSync(path.join(h, d));
    fs.rmSync(path.join(h, "Videos"), { recursive: true });   // a missing folder is not pinned
    fs.writeFileSync(path.join(bin, "xdg-user-dir"), "#!/bin/sh\ncase $1 in\n" +
        Object.entries(dirs).map(([k, v]) => `${k}) echo "$HOME/${v}";;`).join("\n") + "\n*) echo \"$HOME\";;\nesac\n", { mode: 0o755 });
    return { h, run: () => spawnSync("bash", [script], { encoding: "utf8", env: { PATH: bin + ":" + process.env.PATH, HOME: h } }) };
}
const bm = h => fs.readFileSync(path.join(h, ".config/gtk-3.0/bookmarks"), "utf8");

test("gtk-bookmarks: pins the XDG folders first (right under Home…), the person's own bookmarks after them, encoded, once", () => {
    const { h, run } = setup();
    try {
        fs.mkdirSync(path.join(h, ".config/gtk-3.0"), { recursive: true });
        fs.writeFileSync(path.join(h, ".config/gtk-3.0/bookmarks"), "file:///mnt/data/OneDriver\n");
        assert.equal(run().status, 0);
        assert.equal(bm(h), ["Downloads", "T%C3%A0i%20li%E1%BB%87u", "Music", "Pictures"].map(d => `file://${h}/${d}`).join("\n") + "\nfile:///mnt/data/OneDriver\n");
        run();
        assert.equal(bm(h).split("\n").filter(Boolean).length, 5, "second run adds nothing");
    } finally { fs.rmSync(h, { recursive: true }); }
});

test("gtk-bookmarks: no bookmarks file yet → created; a folder already pinned (with a label) is kept as is", () => {
    const { h, run } = setup();
    try {
        assert.equal(run().status, 0);
        assert.match(bm(h), /\/Downloads\n/);
        fs.writeFileSync(path.join(h, ".config/gtk-3.0/bookmarks"), `file://${h}/Music Nhạc\n`);
        run();
        assert.equal(bm(h).split("\n").filter(l => l.includes("/Music")).length, 1);
        assert.match(bm(h), /\/Music Nhạc\n/);
    } finally { fs.rmSync(h, { recursive: true }); }
});
