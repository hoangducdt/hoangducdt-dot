const test = require("node:test");
const assert = require("node:assert");
const path = require("node:path");
const { spawnSync } = require("node:child_process");

const lib = path.join(__dirname, "..", "lib", "mounts.sh");
const ns = spawnSync("unshare", ["-rm", "true"]).status === 0;

test("drive_unmounted: a new folder (nested, with spaces) on a mounted drive is on it; an absent drive is refused", { skip: !ns && "no user namespace here" }, () => {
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

test("drive_unmounted: a disk mounted at /mnt itself counts as mounted, a drive fstab puts under it does not until it is (audit 12 D3#3)", { skip: !ns && "no user namespace here" }, () => {
    const script = `. "$1"; mount --bind "$2" /mnt || exit 9
for p in /mnt/docs /mnt/new/folder "/mnt/My Drive/x"; do if drive_unmounted "$p" <(printf 'UUID=1 /mnt ext4 defaults 0 0\\nUUID=2 /mnt/My\\\\040Drive ext4 defaults 0 0\\n'); then echo no; else echo yes; fi; done`;
    const r = spawnSync("unshare", ["-rm", "bash", "-c", script, "bash", lib, path.join(__dirname, "..")], { encoding: "utf8" });
    assert.equal(r.status, 0, r.stderr);
    assert.deepEqual(r.stdout.trim().split("\n"), ["yes", "yes", "no"]);
});
