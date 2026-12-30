"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path");

test("the keys for terminal, browser and files open the user's default apps, never one fixed program", () => {
    const text = fs.readFileSync(path.join(__dirname, "../home/.config/niri/cfg/keybinds.kdl"), "utf8");
    const line = (key) => text.split("\n").find((l) => l.trim().startsWith(`${key} `));
    assert.match(line("Mod+Return"), /xdg-terminal-exec/);
    assert.match(line("Mod+B"), /xdg-settings get default-web-browser/);
    assert.match(line("Mod+E"), /xdg-open/);
    assert.doesNotMatch(text, /spawn "(nautilus|firefox|kitty)"/);
});
