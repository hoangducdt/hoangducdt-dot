#!/usr/bin/env node
"use strict";
const { spawnSync } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");
const U = require("./aiusage.js");
const { find, launch } = require("./command.js");

const here = __dirname;
const LANG = (() => { try { return JSON.parse(fs.readFileSync(path.join(here, "../../../.agentkit.json"), "utf8")).lang; } catch { return "vi"; } })();
const t = (vi, en, zh) => ({ en, zh })[LANG] ?? vi;
const cwd = process.env.XDG_RUNTIME_DIR || require("node:os").tmpdir();

function run(argv, timeoutS) {
    let r;
    try { r = spawnSync(...launch(argv[0], argv.slice(1)), { windowsHide: true, cwd, encoding: "utf8", timeout: timeoutS * 1000, stdio: ["ignore", "pipe", "ignore"] }); } catch { return ""; }
    return r.error ? "" : r.stdout || "";
}
function json(text) { try { return JSON.parse(text); } catch (e) { return null; } }
const have = (...a) => find(...a) !== null;
function probe(tool, timeoutS) {
    const script = path.join(here, "ai-usage-probe.sh");
    if (process.platform !== "win32") return run([script, tool], timeoutS);
    const git = run(["git", "--exec-path"], 5).trim();
    return git && run([path.resolve(git, "../../../bin/bash.exe"), script.replace(/\\/g, "/"), tool], timeoutS);
}
function newest(dir, keep, n) {
    let names = [];
    try { names = fs.readdirSync(dir); } catch (e) { return []; }
    return names.map(x => path.join(dir, x)).filter(keep)
        .map(f => { try { return [f, fs.statSync(f).mtimeMs]; } catch (e) { return null; } }).filter(Boolean)
        .sort((a, b) => b[1] - a[1]).slice(0, n).map(x => x[0]);
}
const isDir = f => { try { return fs.statSync(f).isDirectory(); } catch (e) { return false; } };

const READ = {
    claude(now) {
        const u = U.parseClaudeUsage(json(probe("claude", 70)), now);
        return u;
    },
    codex(now) {
        const u = U.parseCodexServer(json(probe("codex", 40)), now);
        if (u) return u;
        const root = path.join(process.env.CODEX_HOME || path.join(require("node:os").homedir(), ".codex"), "sessions");
        const days = [];
        for (const y of newest(root, isDir, 3)) for (const m of newest(y, isDir, 3)) days.push(...newest(m, isDir, 3));
        days.sort((a, b) => fs.statSync(b).mtimeMs - fs.statSync(a).mtimeMs);
        for (const day of days.slice(0, 3)) for (const f of newest(day, x => x.endsWith(".jsonl"), 5)) {
            let lines = [];
            try { lines = fs.readFileSync(f, "utf8").split("\n").filter(l => l.includes('"rate_limits":{')); } catch (e) { continue; }
            if (lines.length) return U.parseCodex(lines[lines.length - 1], now);
        }
        return null;
    },
    agy(now) { return U.parseAgy(json(run(["agy", "usage", "--json"], 30)), now); },
};

function when(ms, now) {
    const l = U.left(ms, now);
    return l ? (l.d ? l.d + "d " : "") + l.h + "h" + String(l.m).padStart(2, "0") : "?";
}

function main(argv) {
    const tool = argv[0], asJson = argv.includes("--json");
    if (!READ[tool]) {
        process.stderr.write(t("dùng", "usage", "用法") + ": ai-quota.js claude|codex|agy [--json]\n");
        return 1;
    }
    const now = Date.now();
    const u = have(tool) ? READ[tool](now) : null;
    const d = U.delegate(u, now);
    if (asJson) process.stdout.write(JSON.stringify({ tool, known: !!d, ok: d ? d.ok : null, usable: d ? d.usable : [], blocked: d ? d.blocked : [],
        windows: u ? U.fresh(u, now).windows : [] }) + "\n");
    if (!d) {
        if (!asJson) process.stdout.write(tool + t(": không rõ hạn mức (", ": quota unknown (", "：额度不清楚（") + (have(tool) ? t("chưa đăng nhập hoặc chưa có số", "not signed in, or no figures yet", "未登录或还没有数据") : t("chưa cài", "not installed", "未安装")) + ")\n");
        return 2;
    }
    if (!asJson) {
        const ws = U.fresh(u, now).windows.map(w => (w.group ? w.group + " " : "") + w.kind + " " + Math.round(w.used) + "%").join(", ");
        process.stdout.write(tool + ": " + (d.ok ? t("gọi được", "available", "可以调用") : t("hết hạn mức", "quota used up", "额度已用完")) + " — " + ws + "\n");
        for (const b of d.blocked) process.stdout.write(t("  chạm ngưỡng: ", "  limit reached: ", "  达到上限：") + (b.group ? b.group + " " : "") + b.kind + " " + b.used + t("%, đặt lại sau ", "%, resets in ", "%，重置剩余时间 ") + when(b.resetsAt, now) + "\n");
        if (d.ok && d.usable.length) process.stdout.write(t("  nhóm model còn dùng được: ", "  model groups still usable: ", "  仍可使用的模型组：") + d.usable.join(", ") + "\n");
    }
    return d.ok ? 0 : 3;
}

module.exports = { have };
if (require.main === module) process.exitCode = main(process.argv.slice(2));
