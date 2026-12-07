// The drive picker's "auto" choice, as modules/72-drives.sh makes it: every data drive at
// /mnt/<label> (a safe folder name, else the UUID), same labels numbered (_2, _3…), Windows
// partitions (NTFS / BitLocker) left out — a hibernated Windows (Fast Startup) can lose data.

function isWindows(d) { return /^(ntfs|ntfs3|bitlocker)$/i.test(String((d && d.fstype) || "")); }

function mountName(d) {
    const n = String((d && d.label) || "").replace(/[^A-Za-z0-9._-]/g, "_");
    return !n || n[0] === "." ? d.uuid : n;
}

function autoMounts(drives) {
    const m = {}, seen = {};
    for (const d of drives || []) {
        if (isWindows(d)) continue;
        let n = mountName(d);
        const k = (seen[n] = (seen[n] || 0) + 1);
        if (k > 1) n += "_" + k;
        m[d.uuid] = "/mnt/" + n;
    }
    return m;
}

// install.sh mounts the drives not mounted yet read-only at $RUN/drives/<uuid> (to browse them)
// before the window detects drives: such a mount is not where the drive lives — it counts as not
// mounted (a run dir of any earlier run too: "…/hoangducdt-dot.XXXXXX/drives/…").
const BROWSE = /\/hoangducdt-dot\.[^/]+\/drives(\/|$)/;
function isBrowse(p, runDir) {
    p = String(p || "");
    return (!!runDir && (p === runDir || p.indexOf(runDir + "/") === 0)) || BROWSE.test(p);
}
function unbrowse(drives, runDir) {
    return (drives || []).map(d => isBrowse(d.mount, runDir) ? Object.assign({}, d, { mount: "" }) : d);
}

const under = (p, m) => !!m && (p === m || p.indexOf(m.replace(/\/+$/, "") + "/") === 0);
// What is wrong with a folder picked for the install:
//   ""          fine
//   "relative"  not an absolute path
//   "temp"      the installer's temporary browse place (gone once the install starts)
//   "unmounted" under /mnt or /media but on no drive that is (or will be) mounted there — the
//               folder would end up on the system drive (or the module refuses it)
function pathIssue(p, drives, future, runDir) {
    p = String(p || "").trim();
    if (!p) return "";
    if (p[0] !== "/") return "relative";
    if (isBrowse(p, runDir)) return "temp";
    if (/^\/(mnt|media|run\/media)\/[^/]/.test(p)) {
        for (const d of drives || []) if (d.mount && !isBrowse(d.mount, runDir) && under(p, d.mount)) return "";
        for (const k in future || {}) if (under(p, future[k])) return "";
        return "unmounted";
    }
    return "";
}

// a list of folders ("a;b;c", e.g. the Steam libraries): trimmed, no trailing "/", no duplicates
function splitDirs(v) {
    const out = [];
    for (let x of String(v || "").split(";")) {
        x = x.trim().replace(/(.)\/+$/, "$1");
        if (x && out.indexOf(x) < 0) out.push(x);
    }
    return out;
}
function addDir(v, p) { return splitDirs(String(v || "") + ";" + p).join(";"); }
function removeDir(v, p) { return splitDirs(v).filter(x => x !== p).join(";"); }

// A drive's mount point changed (the "Ổ dữ liệu" step): the folders (kinds dir / dirs) picked on it
// follow it. Returns the new values, or null when nothing moved.
function remap(values, opts, before, after) {
    const moves = [];
    for (const k in before || {}) if (after && after[k] && after[k] !== before[k]) moves.push([before[k], after[k]]);
    if (!moves.length) return null;
    const one = p => { for (const [a, b] of moves) if (under(p, a)) return b + p.slice(a.replace(/\/+$/, "").length); return p; };
    const n = Object.assign({}, values);
    let changed = false;
    for (const o of opts || []) {
        if (o.kind !== "dir" && o.kind !== "dirs") continue;
        const v = String(n[o.key] ?? "");
        const w = o.kind === "dirs" ? splitDirs(v).map(one).join(";") : (v ? one(v) : v);
        if (w !== v && (o.kind === "dir" || splitDirs(v).join(";") !== w)) { n[o.key] = w; changed = true; }
    }
    return changed ? n : null;
}

if (typeof module !== "undefined") module.exports = { isWindows, mountName, autoMounts, isBrowse, unbrowse, pathIssue, splitDirs, addDir, removeDir, remap };
