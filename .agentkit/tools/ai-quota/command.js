"use strict";
const fs = require("node:fs"), path = require("node:path");

function find(cmd, env = process.env, platform = process.platform) {
    const win = platform === "win32";
    const ends = win ? ["", ...(env.PATHEXT || ".COM;.EXE;.BAT;.CMD").split(";").map(x => x.toLowerCase())] : [""];
    const names = ends.map(x => cmd + x).filter(n => !win || path.extname(n));
    const dirs = /[\\/]/.test(cmd) ? [""] : (env.PATH || env.Path || "").split(win ? ";" : ":").filter(Boolean);
    for (const d of dirs) for (const n of names) {
        const file = d ? path.join(d, n) : n;
        try { fs.accessSync(file, win ? fs.constants.F_OK : fs.constants.X_OK); if (fs.statSync(file).isFile()) return file; } catch { }
    }
    return null;
}

const SHIM_RUN = /^\s*(?:endLocal\s[^"]*&\s*)?("%_prog%"\s+((?:-[\w=:.-]+\s+)*))?"%dp0%\\([^"%]+)"\s+%\*\s*$/i;
function npmShim(text) {
    const lines = text.split(/\r?\n/).filter(l => l.includes("%*") && !/^\s*@?(rem\b|::)/i.test(l)), run = lines.length === 1 && SHIM_RUN.exec(lines[0]);
    if (!run) return null;
    const node = !!run[1], progs = [...text.matchAll(/^\s*SET "_prog=([^"]*)"/gim)].map(m => m[1].replace(/^%dp0%\\/, "").replace(/\.exe$/i, "").toLowerCase());
    if (node ? !progs.length || progs.some(x => x !== "node") : !/\.exe$/i.test(run[3])) return null;
    return { node, flags: (run[2] ?? "").split(/\s+/).filter(Boolean), target: run[3] };
}

function launch(cmd, args, env = process.env, platform = process.platform) {
    if (platform !== "win32") return [cmd, args];
    const file = find(cmd, env, platform) ?? cmd;
    if (/\.[cm]?js$/i.test(file)) return [process.execPath, [file, ...args]];
    if (!/\.(cmd|bat)$/i.test(file)) return [file, args];
    const shim = npmShim(fs.readFileSync(file, "utf8"));
    if (!shim) throw new Error(`không chạy được ${file}: cần tệp .exe hoặc lệnh cài bằng npm`);
    const target = path.join(path.dirname(file), ...shim.target.split("\\"));
    return shim.node ? [process.execPath, [...shim.flags, target, ...args]] : [target, args];
}

module.exports = { find, launch };
