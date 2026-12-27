#!/usr/bin/env node
"use strict";
const { spawnSync } = require("node:child_process");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path");

const candidates = home => [path.join(__dirname, "..", "..", "hoangducdt-sell"), path.join(home, ".local/share/hoangducdt-sell")]
    .map(d => path.join(d, "scripts", "ai-quota.js"));

function main(argv) {
    const real = candidates(os.homedir()).find(f => fs.existsSync(f));
    if (!real) {
        process.stderr.write("ai-quota: không thấy hoangducdt-sell cạnh repo này hay ở ~/.local/share, không rõ hạn mức\n");
        return 2;
    }
    return spawnSync(process.execPath, [real, ...argv], { stdio: "inherit" }).status ?? 2;
}

module.exports = { candidates };
if (require.main === module) process.exitCode = main(process.argv.slice(2));
