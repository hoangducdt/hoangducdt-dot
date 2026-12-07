const test = require("node:test");
const assert = require("node:assert/strict");
const D = require("../installer/drives.js");

test("installer auto drives: Windows left out, same labels numbered, as the module does (audit R4#11, R1#3)", () => {
    const m = D.autoMounts([
        { uuid: "AAAA", label: "New Volume", fstype: "ntfs" },
        { uuid: "BBBB", label: "New Volume", fstype: "ext4" },
        { uuid: "CCCC", label: "New Volume", fstype: "btrfs" },
        { uuid: "DDDD", label: "", fstype: "ext4" },
        { uuid: "EEEE", label: ".x", fstype: "xfs" }]);
    assert.deepEqual(m, { BBBB: "/mnt/New_Volume", CCCC: "/mnt/New_Volume_2", DDDD: "/mnt/DDDD", EEEE: "/mnt/EEEE" });
    assert.ok(D.isWindows({ fstype: "BitLocker" }));
});

// install.sh mounts the not-yet-mounted drives read-only at $RUN/drives/<uuid> BEFORE the window
// detects drives: those must count as not mounted, else a folder picked there is the temporary
// path (a real install put Steam libraries and the Ollama models under /run/user/…/drives/…)
test("installer drives: a browse mount ($RUN/drives/<uuid>) is not a real mount", () => {
    const run = "/run/user/1000/hoangducdt-dot.AbC123";
    const d = D.unbrowse([
        { uuid: "u1", label: "Data", fstype: "ext4", mount: run + "/drives/u1" },
        { uuid: "u2", label: "Games", fstype: "btrfs", mount: "/mnt/Games" },
        { uuid: "u3", label: "Old", fstype: "ext4", mount: "/run/user/1000/hoangducdt-dot.zzz/drives/u3" }], run);
    assert.deepEqual(d.map(x => x.mount), ["", "/mnt/Games", ""]);
    assert.equal(d[1].label, "Games");
});

test("installer drives: a folder on a temporary place or on a drive that won't be mounted is refused", () => {
    const run = "/run/user/1000/hoangducdt-dot.AbC123";
    const drives = [{ uuid: "u1", label: "Data", mount: "" }, { uuid: "u2", label: "Games", mount: "/mnt/Games" }, { uuid: "u3", label: "Media", mount: "" }];
    const future = { u1: "/mnt/Data" };                       // u3 not ticked in "Ổ dữ liệu"
    const issue = p => D.pathIssue(p, drives, future, run);
    assert.equal(issue(""), "");
    assert.equal(issue("/mnt/Data/Ollama"), "");
    assert.equal(issue("/mnt/Data"), "");
    assert.equal(issue("/mnt/Games/Steam"), "");
    assert.equal(issue("/home/me/models"), "");
    assert.equal(issue(run + "/drives/u1/Games/Steam"), "temp");
    assert.equal(issue("/run/user/1000/hoangducdt-dot.old/drives/u1/x"), "temp");
    assert.equal(issue("/mnt/Media/Films"), "unmounted");
    assert.equal(issue("/mnt/DataX/a"), "unmounted");     // a prefix of a name is not that drive
    assert.equal(issue("/media/usb/x"), "unmounted");
    assert.equal(issue("relative/path"), "relative");
});

test("installer drives: a list of folders (\"a;b\") — parsed trimmed, without duplicates", () => {
    assert.deepEqual(D.splitDirs(" /mnt/A/Steam ;/mnt/B/Steam;; /mnt/A/Steam/ "), ["/mnt/A/Steam", "/mnt/B/Steam"]);
    assert.deepEqual(D.splitDirs(""), []);
    assert.equal(D.addDir("/mnt/A", "/mnt/B/"), "/mnt/A;/mnt/B");
    assert.equal(D.addDir("/mnt/A;/mnt/B", "/mnt/A"), "/mnt/A;/mnt/B");
    assert.equal(D.removeDir("/mnt/A;/mnt/B", "/mnt/A"), "/mnt/B");
});

test("installer drives: moving a drive's mount point moves the folders picked on it", () => {
    const opts = [{ key: "OLLAMA_MODELS", kind: "dir" }, { key: "STEAM_LIBS", kind: "dirs" }, { key: "NAME", kind: "text" }];
    const v = { OLLAMA_MODELS: "/mnt/Data/ollama", STEAM_LIBS: "/mnt/Data/Steam;/mnt/Games/Steam", NAME: "/mnt/Data" };
    const n = D.remap(v, opts, { u1: "/mnt/Data", u2: "/mnt/Games" }, { u1: "/mnt/data", u2: "/mnt/Games" });
    assert.deepEqual(n, { OLLAMA_MODELS: "/mnt/data/ollama", STEAM_LIBS: "/mnt/data/Steam;/mnt/Games/Steam", NAME: "/mnt/Data" });
    assert.equal(D.remap(v, opts, { u1: "/mnt/Data" }, { u1: "/mnt/Data" }), null);   // nothing moved
    assert.equal(D.remap(v, opts, { u1: "/mnt/Data" }, {}), null);                     // unticked: refused later, not moved
});
