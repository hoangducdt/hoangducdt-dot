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

function started(status, id) {
    const st = Object.assign({}, status);
    for (const k in st) if (st[k] === "running") st[k] = "ok";
    st[id] = "running";
    return st;
}

function finish(status, ok, failed) {
    const st = Object.assign({}, status), list = String(failed || "").split(/[ ,]+/).filter(x => x);
    const stopped = list.indexOf("?") >= 0;
    for (const k in st) if (st[k] === "running") st[k] = stopped ? "fail" : "ok";
    for (const id of list) if (id !== "?") st[id] = "fail";
    return st;
}

function warned(status) {
    return status ? Object.keys(status).filter(k => status[k] === "warn") : [];
}

function seconds(e) {
    const s = e && e.kind === "module" && e.what !== "start" ? e.args[1] : undefined;
    return /^\d+$/.test(s ?? "") ? parseInt(s, 10) : -1;
}

function duration(secs) {
    if (!/^\d+$/.test(String(secs ?? ""))) return "";
    const s = parseInt(secs, 10), two = n => String(n).padStart(2, "0");
    if (s < 60) return s + "s";
    if (s < 3600) return Math.floor(s / 60) + "m" + two(s % 60) + "s";
    return Math.floor(s / 3600) + "h" + two(Math.floor(s % 3600 / 60)) + "m";
}

if (typeof module !== "undefined") module.exports = { clean, parse, started, finish, warned, seconds, duration };
