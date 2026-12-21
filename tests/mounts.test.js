// lib/mounts.sh drive_unmounted: a /mnt/* or /media/* path whose drive is not mounted (the folder would be
// made on the root disk). A new folder on a mounted drive was taken for one not mounted: findmnt --target
// fails on a path that does not exist yet, read as "/" (sell audit 6.160.8 R1-11). Real mounts, in a user and
// mount namespace of its own (skipped where the system does not allow one).
const test = require("node:test");
const assert = require("node:assert");
const path = require("node:path");
const { spawnSync } = require("node:child_process");

const lib = path.join(__dirname, "..", "lib", "mounts.sh");
const ns = spawnSync("unshare", ["-rm", "true"]).status === 0;

test("drive_unmounted: a new folder (nested, with spaces) on a mounted drive is on it; an absent drive is refused", { skip: !ns && "no user namespace here" }, () => {
    // (sourced first: the repo may itself be under /mnt, hidden once a tmpfs is mounted there)
    const script = `set -u
. "$1" || exit 8
mount -t tmpfs top /mnt && mkdir /mnt/Data /mnt/Gone && mount -t tmpfs data /mnt/Data && mkdir /mnt/Data/old || exit 9
for p in /mnt/Data /mnt/Data/old "/mnt/Data/Mây mới/Google Drive" /mnt/Data/a/b/c /mnt/Gone /mnt/Gone/Cloud /mnt/Nowhere/x /home/x; do
    if drive_unmounted "$p"; then echo "$p: unmounted"; else echo "$p: ok"; fi
done`;
    const r = spawnSync("unshare", ["-rm", "bash", "-c", script, "bash", lib], { encoding: "utf8" });
    assert.equal(r.status, 0, r.stderr);
    assert.deepEqual(r.stdout.trim().split("\n"), [
        "/mnt/Data: ok", "/mnt/Data/old: ok", "/mnt/Data/Mây mới/Google Drive: ok", "/mnt/Data/a/b/c: ok",
        "/mnt/Gone: unmounted", "/mnt/Gone/Cloud: unmounted", "/mnt/Nowhere/x: unmounted", "/home/x: ok"]);
});
