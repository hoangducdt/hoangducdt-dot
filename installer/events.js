// The engine's lines as the window reads them (engine/run.sh: @log, @module, @progress, @status,
// @done; anything else is log text). Pure functions: used by shell.qml and tests/events.test.js.

// terminal codes (CSI, OSC, charset, keypad), control characters, zero-width marks: a program's last
// output without a newline can leave them in front of the engine's next line
function clean(s) {
    return String(s)
        .replace(/\x1b\][^\x07\x1b]*(\x07|\x1b\\)?/g, "")
        .replace(/\x1b\[[0-9;?]*[ -/]*[@-~]/g, "")
        .replace(/\x1b[()][A-Za-z0-9]/g, "")
        .replace(/\x1b[=>78]/g, "")
        .replace(/[\x00-\x08\x0a-\x1f\x7f\u200b-\u200f\ufeff]/g, "")
        .replace(/\x1b/g, "");
}

function parse(line) {
    const l = clean(line);
    const m = /^@(log|module|progress|status|done)(?: (.*))?$/.exec(l.trim());
    if (!m) return { kind: "text", text: l };
    const rest = m[2] ?? "";
    switch (m[1]) {
    case "log": return { kind: "log", path: rest };
    case "status": return { kind: "status", text: rest };
    case "done": {
        const ok = rest === "ok" || rest.indexOf("ok ") === 0;
        return { kind: "done", ok: ok, failed: ok ? "" : rest.replace(/^fail\s*/, "").trim() };
    }
    case "progress": {
        const p = rest.split(" ");
        return { kind: "progress", a: parseInt(p[0]) || 0, b: parseInt(p[1]) || 0, text: p.slice(2).join(" ") };
    }
    default: {
        const p = rest.split(" ");
        return { kind: "module", id: p[0] ?? "", what: p[1] ?? "", args: p.slice(2) };
    }
    }
}

// A part starts: one still "running" has ended (its result line never came) — "ok" until @done says
// otherwise (the engine's failed list is the truth).
function started(status, id) {
    const st = Object.assign({}, status);
    for (const k in st) if (st[k] === "running") st[k] = "ok";
    st[id] = "running";
    return st;
}

// The run ended with "@done": the failed ids are "fail", a part still "running" (its own line lost)
// ended fine. The run stopped without "@done" (failed "?": the engine was killed): it is "fail".
function finish(status, ok, failed) {
    const st = Object.assign({}, status), list = String(failed || "").split(/[ ,]+/).filter(x => x);
    const stopped = list.indexOf("?") >= 0;
    for (const k in st) if (st[k] === "running") st[k] = stopped ? "fail" : "ok";
    for (const id of list) if (id !== "?") st[id] = "fail";
    return st;
}

// the modules that ended with a part left out ("warn"), in run order
function warned(status) {
    return status ? Object.keys(status).filter(k => status[k] === "warn") : [];
}

// The seconds a part took, from its result line "@module <id> ok|warn|fail <code> <seconds>" (5.7 C7);
// -1 when the line has none (not a result line, or an older engine).
function seconds(e) {
    const s = e && e.kind === "module" && e.what !== "start" ? e.args[1] : undefined;
    return /^\d+$/.test(s ?? "") ? parseInt(s, 10) : -1;
}

// seconds as people read them: 45s, 3m12s, 1h02m — as lib/dur.sh writes the engine's summary
function duration(secs) {
    if (!/^\d+$/.test(String(secs ?? ""))) return "";
    const s = parseInt(secs, 10), two = n => String(n).padStart(2, "0");
    if (s < 60) return s + "s";
    if (s < 3600) return Math.floor(s / 60) + "m" + two(s % 60) + "s";
    return Math.floor(s / 3600) + "h" + two(Math.floor(s % 3600 / 60)) + "m";
}

if (typeof module !== "undefined") module.exports = { clean, parse, started, finish, warned, seconds, duration };
