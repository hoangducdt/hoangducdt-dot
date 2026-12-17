// dev/vm-cachyos.sh (the clean test VM, 4.22) and dev/vm-tty.py: root never writes through a link in
// the user's VM folder (audit 5 R2#8); `stop` on a VM already off ends cleanly (R1#11), `run` never
// pulls the overlay from under a running VM; ssh takes keys only, root's password locked (R2#13);
// vm-tty.py stops the ssh at its timeout and types non-ASCII keys as they are (R1#12).
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const root = path.join(__dirname, "..");
const VM = path.join(root, "dev/vm-cachyos.sh");

function harness() {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-vm-"));
    const bin = path.join(d, "bin"), vm = path.join(d, "vm"), log = path.join(d, "calls");
    fs.mkdirSync(bin); fs.mkdirSync(vm);
    const fake = (n, body) => fs.writeFileSync(path.join(bin, n), "#!/bin/bash\n" + body + "\n", { mode: 0o755 });
    for (const n of ["truncate", "sgdisk", "losetup", "mkfs.fat", "mkfs.btrfs", "mount", "umount", "pacstrap", "qemu-img", "qemu-system-x86_64", "runuser", "mktemp", "limine"])
        fake(n, `echo "${n} $*" >> "${log}"`);
    fake("sleep", "true");
    fake("socat", "exit 1");   // (no monitor socket: the VM is off)
    const env = { ...process.env, PATH: bin + ":/usr/bin:/bin", VM_DIR: vm };
    delete env.SUDO_USER;
    const calls = () => fs.existsSync(log) ? fs.readFileSync(log, "utf8") : "";
    return { d, bin, vm, env, fake, calls, done: () => fs.rmSync(d, { recursive: true, force: true }) };
}

test("vm-cachyos build (root): a link in the VM folder is refused before anything is written (audit 5 R2#8)", () => {
    const h = harness();
    try {
        h.fake("id", `[ "$1" = -u ] && { echo 0; exit 0; }; exec /usr/bin/id "$@"`);
        const target = path.join(h.d, "shadow");
        fs.writeFileSync(target, "secret\n");
        for (const name of ["pacstrap.log", "cachyos.raw", "key"]) {
            const l = path.join(h.vm, name);
            fs.symlinkSync(target, l);
            const r = spawnSync("bash", [VM, "build"], { encoding: "utf8", env: h.env, timeout: 30000 });
            assert.notEqual(r.status, 0, name);
            assert.match(r.stderr, /link/i, name + ": " + r.stderr);
            assert.doesNotMatch(h.calls(), /^(truncate|sgdisk|pacstrap|mktemp|runuser) /m, name + "\n" + h.calls());
            assert.equal(fs.readFileSync(target, "utf8"), "secret\n");
            fs.unlinkSync(l);
        }
        const src = fs.readFileSync(VM, "utf8");
        // root builds in a folder of its own, the user copies the result into the VM folder
        assert.match(src, /mktemp -d \/var\/tmp\//);
        assert.match(src, /runuser -u "\$owner"/);
        assert.doesNotMatch(src, /> "\$dir\/pacstrap\.log"/);
        assert.doesNotMatch(src, /chown -R "\$owner:" "\$dir"/);
    } finally { h.done(); }
});

test("vm-cachyos stop: a VM already off ends with rc 0 and no qemu.pid left (audit 5 R1#11)", () => {
    const h = harness();
    try {
        const pid = path.join(h.vm, "qemu.pid");
        fs.writeFileSync(pid, "999999\n");
        const r = spawnSync("bash", [VM, "stop"], { encoding: "utf8", env: h.env, timeout: 30000 });
        assert.equal(r.status, 0, r.stderr);
        assert.equal(fs.existsSync(pid), false);
    } finally { h.done(); }
});

test("vm-cachyos run: refused while the VM still runs — the overlay is not removed under it (audit 5 R1#11)", () => {
    const h = harness();
    try {
        fs.writeFileSync(path.join(h.vm, "cachyos.raw"), "");
        fs.writeFileSync(path.join(h.vm, "run.qcow2"), "overlay");
        fs.writeFileSync(path.join(h.vm, "qemu.pid"), String(process.pid) + "\n");
        const r = spawnSync("bash", [VM, "run"], { encoding: "utf8", env: h.env, timeout: 30000 });
        assert.notEqual(r.status, 0);
        assert.equal(fs.readFileSync(path.join(h.vm, "run.qcow2"), "utf8"), "overlay");
        assert.doesNotMatch(h.calls(), /^(qemu-img|qemu-system-x86_64) /m);
    } finally { h.done(); }
});

test("vm-cachyos: ssh takes keys only, root's password is locked (audit 5 R2#13)", () => {
    const src = fs.readFileSync(VM, "utf8");
    assert.doesNotMatch(src, /root:root/);
    assert.match(src, /passwd -l root/);
    assert.match(src, /PasswordAuthentication no/);
    assert.match(src, /KbdInteractiveAuthentication no/);
});

test("vm-tty.py: the ssh is stopped at VM_TTY_TIMEOUT (exit 124, no hang); non-ASCII keys typed as they are (audit 5 R1#12)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-vmtty-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        const tty = path.join(root, "dev/vm-tty.py");
        fs.writeFileSync(path.join(bin, "ssh"), "#!/bin/bash\nexec /usr/bin/sleep 1000\n", { mode: 0o755 });
        let r = spawnSync("python3", [tty, "x"], { encoding: "utf8", timeout: 20000, env: { ...process.env, PATH: bin + ":/usr/bin:/bin", VM_DIR: d, VM_TTY_TIMEOUT: "1" } });
        assert.equal(r.error, undefined, "ends by itself");
        assert.equal(r.status, 124, r.stderr);
        fs.writeFileSync(path.join(bin, "ssh"), "#!/bin/bash\nstty -echo; printf 'name? '; read -r a; printf 'got:%s:\\n' \"$a\"\n", { mode: 0o755 });
        r = spawnSync("python3", [tty, "x", "name\\?=>Đức ữ\\n"], { encoding: "utf8", timeout: 20000, env: { ...process.env, PATH: bin + ":/usr/bin:/bin", VM_DIR: d, VM_TTY_TIMEOUT: "10" } });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.match(r.stdout, /got:Đức ữ:/, r.stdout);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// 2026-12-10 (audit 6): a missing tool / QEMU without its display modules said up front, with the package
test("vm-cachyos run: QEMU without the egl-headless display → the packages to install, nothing started", () => {
    const h = harness();
    try {
        fs.writeFileSync(path.join(h.vm, "cachyos.raw"), "");
        h.fake("qemu-system-x86_64", `[ "$1" = -display ] && { echo "Available display backend types: none"; exit 0; }; echo "qemu-system-x86_64 $*" >> "${path.join(h.d, "calls")}"`);
        const r = spawnSync("bash", [VM, "run"], { encoding: "utf8", env: h.env });
        assert.equal(r.status, 2);
        assert.match(r.stderr, /qemu-ui-egl-headless[\s\S]*virglrenderer/);
        assert.doesNotMatch(h.calls(), /qemu-system-x86_64 -name/);
    } finally { h.done(); }
});

// audit 10 R4#4: `shot` under VM_GL=1 (the default: egl-headless) — the monitor writes no screendump,
// and magick's "unable to open image …/shot.ppm" said nothing of why
test("shot: explains VM_GL=1 instead of a magick error", () => {
    const h = harness();
    try {
        h.fake("socat", "cat > /dev/null; exit 0");      // a monitor that answers, writes nothing
        h.fake("magick", `echo "magick $*" >> "${path.join(h.d, "calls")}"; echo "magick: unable to open image" >&2; exit 1`);
        const r = spawnSync("bash", [VM, "shot", path.join(h.d, "out.png")], { encoding: "utf8", env: h.env, timeout: 30000 });
        assert.equal(r.status, 2, r.stderr);
        assert.match(r.stderr, /VM_GL=1[\s\S]*ssh[\s\S]*grim/, r.stderr);
        assert.doesNotMatch(r.stderr, /magick:/);
    } finally { h.done(); }
});
