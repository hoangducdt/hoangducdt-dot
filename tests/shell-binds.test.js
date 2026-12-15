// The shell's niri keys (hoangducdt-sell niri/sell.kdl) must be free in this repo's keybinds: the installer
// puts the two together, and a key both bind is never the shell's (audit 8 R3#M1: the recorder's pause key
// was one keybinds.kdl already used). The keys older than that check niri's own defaults hold too (the
// shell's README says so). Run against the shell checked out beside this repo (CI clones it there).
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path");
const sellDir = path.join(__dirname, "../../hoangducdt-sell");

test("the shell's newer keys are free in our niri keybinds", t => {
    if (!fs.existsSync(path.join(sellDir, "lib/binds.js"))) { t.skip("hoangducdt-sell not beside this repo"); return; }
    const B = require(path.join(sellDir, "lib/binds.js"));
    const sell = fs.readFileSync(path.join(sellDir, "niri/sell.kdl"), "utf8");
    const ours = fs.readFileSync(path.join(__dirname, "../home/.config/niri/cfg/keybinds.kdl"), "utf8");
    const old = ["Mod+Shift+R", "Mod+Comma", "Mod+Ctrl+R"].map(B.normKey);
    const skipped = B.shellBinds(sell, ours).skipped.map(s => B.normKey(s.key)).filter(k => old.indexOf(k) < 0);
    assert.deepEqual(skipped, []);
});
