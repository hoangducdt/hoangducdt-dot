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
    const future = { u1: "/mnt/Data" };
    const issue = p => D.pathIssue(p, drives, future, run);
    assert.equal(issue(""), "");
    assert.equal(issue("/mnt/Data/Ollama"), "");
    assert.equal(issue("/mnt/Data"), "");
    assert.equal(issue("/mnt/Games/Steam"), "");
    assert.equal(issue("/home/me/models"), "");
    assert.equal(issue(run + "/drives/u1/Games/Steam"), "temp");
    assert.equal(issue("/run/user/1000/hoangducdt-dot.old/drives/u1/x"), "temp");
    assert.equal(issue("/mnt/Media/Films"), "unmounted");
    assert.equal(issue("/mnt/DataX/a"), "unmounted");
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
    assert.equal(D.remap(v, opts, { u1: "/mnt/Data" }, { u1: "/mnt/Data" }), null);
    assert.equal(D.remap(v, opts, { u1: "/mnt/Data" }, {}), null);
});

test("auto drives: labels that clash with a numbered one still get mount points of their own, the same in the module (B15)", () => {
    const fs = require("node:fs"), path = require("node:path"), { spawnSync } = require("node:child_process");
    const drives = [{ uuid: "A1", label: "Data", fstype: "ext4" }, { uuid: "B2", label: "Data", fstype: "ext4" }, { uuid: "C3", label: "Data_2", fstype: "ext4" }, { uuid: "D4", label: "Data", fstype: "ext4" },
        { uuid: "E5", label: "constructor", fstype: "ext4" }, { uuid: "F6", label: "toString", fstype: "ext4" }, { uuid: "G7", label: "__proto__", fstype: "ext4" }];
    const js = D.autoMounts(drives);
    assert.equal(new Set(Object.values(js)).size, 7, JSON.stringify(js));
    assert.equal(js.E5, "/mnt/constructor");
    assert.equal(js.F6, "/mnt/toString");
    const src = fs.readFileSync(path.join(__dirname, "..", "modules/72-drives.sh"), "utf8");
    const awk = /mapfile -t list < <\(awk -F'\\t' ('[\s\S]*?') <<< "\$det"\)/.exec(src);
    assert.ok(awk, "the module's naming awk");
    const det = drives.map(d => ["drive", d.uuid, d.label, d.fstype].join("\t")).join("\n") + "\n";
    const out = spawnSync("bash", ["-c", "awk -F'\\t' " + awk[1]], { input: det, encoding: "utf8" }).stdout.trim().split("\n");
    assert.deepEqual(Object.fromEntries(out.map(l => l.split("=/mnt/").map((x, i) => i ? "/mnt/" + x : x))), js);
});

test("fstab: a commented-out line for the drive is not taken as the drive being there (B6)", () => {
    const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-fstab-")), f = path.join(d, "fstab");
    try {
        const has = uuid => spawnSync("bash", ["-c", '. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/72-drives.sh"; fstab_has "$1" "$2"', "x", uuid, f], { encoding: "utf8", env: { ...process.env, T_ROOT: path.join(__dirname, "..") } }).status;
        fs.writeFileSync(f, "#UUID=ABCD-1234 /mnt/Old auto defaults 0 0\n  # UUID=EEEE /mnt/E auto defaults 0 0\n\tUUID=FFFF /mnt/F auto defaults 0 0\nUUID=ABCD-12345 /mnt/X auto defaults 0 0\n");
        assert.equal(has("ABCD-1234"), 1);
        assert.equal(has("EEEE"), 1);
        assert.equal(has("FFFF"), 0);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});
