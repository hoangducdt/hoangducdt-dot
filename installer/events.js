// The engine's lines as the window reads them (engine/run.sh: @log, @module, @progress, @status,
// @done; anything else is log text). Pure functions: used by shell.qml and tests/events.test.js.

// terminal codes (CSI, OSC, charset, keypad), control characters, zero-width marks: a program's last
// output without a newline can leave them in front of the engine's next line
function clean(s) {
    return String(s)
        .replace(/\x1b\][^\x07\x1b]*(\x07|\x1b\\)?/g, "")
        .replace(/\x1b\[[0-9;?]*[ -\/]*[@-~]/g, "")
        .replace(/\x1b[()][A-Za-z0-9]/g, "")
        .replace(/\x1b[=>78]/g, "")
        .replace(/[\x00-\x08\x0a-\x1f\x7f​-‏﻿]/g, "")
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

if (typeof module !== "undefined") module.exports = { clean, parse, started, finish, warned };
