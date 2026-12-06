// 4.2.1: --restore also undoes what isn't a file — services switched on/off, the docker group, the
// login shell, firewall rules and state, NetworkManager profiles, the SDDM theme. The changes are
// noted as typed manifest lines (never a command line: restore.sh runs them with sudo), each value
// checked again before restore.sh acts on it.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path");
const { spawnSync } = require("node:child_process");
const root = path.join(__dirname, "..");

function sandbox() {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-rst-"));
    const bin = path.join(d, "bin"), home = path.join(d, "home"), B = path.join(home, ".dotfiles-backup/20260101-000000");
    fs.mkdirSync(bin); fs.mkdirSync(B, { recursive: true });
    const log = path.join(d, "calls");
    const fake = (n, body) => fs.writeFileSync(path.join(bin, n), `#!/bin/sh\necho "${n} $*" >> "${log}"\n${body || ""}\n`, { mode: 0o755 });
    fake("sudo", '[ "$1" = test ] && exit 1; [ "$1" = ufw ] && [ "$2" = status ] && echo "Status: inactive"; exit 0');
    fake("systemctl", 'case "$*" in "is-enabled docker.service") echo disabled;; "is-enabled gdm.service") echo enabled;; "is-enabled sddm.service") echo disabled;; esac; exit 0');
    fake("getent", 'echo "u:x:1000:1000::/home/u:/bin/bash"');
    fake("id", 'echo "u wheel"');
    fake("nmcli", 'case "$*" in *FILENAME*) echo "Wired:/etc/NetworkManager/system-connections/Wired.nmconnection";; *connection.uuid*) echo "11111111-2222-3333-4444-555555555555";; esac; exit 0');
    const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home, USER: "u", DOT_DRY: "0", BACKUP: B, DOT_LANG: "vi" };
    const sh = (code) => spawnSync("bash", ["-c", `. "${root}/lib/common.sh"; ${code}`], { encoding: "utf8", env });
    const calls = () => fs.existsSync(log) ? fs.readFileSync(log, "utf8") : "";
    const manifest = () => fs.readFileSync(path.join(B, "manifest.tsv"), "utf8");
    const restore = () => { fs.rmSync(log, { force: true }); return spawnSync("bash", [path.join(root, "scripts/restore.sh"), "20260101-000000"], { encoding: "utf8", env }); };
    return { d, B, sh, calls, manifest, restore };
}

test("restore: services, group, login shell, firewall come back to how they were", () => {
    const s = sandbox();
    try {
        const r = s.sh('svc_enable --now docker.service; svc_enable --now docker.service; svc_disable gdm.service; svc_enable sddm.service; group_add docker; login_shell /usr/bin/fish; login_shell /usr/bin/fish; ufw_allow from 10.0.0.0/8 to any app Steam; ufw_on');
        assert.equal(r.status, 0, r.stderr);
        const m = s.manifest();
        assert.match(m, /^svc\tdocker\.service\tdisabled$/m);
        assert.equal(m.match(/^svc\tdocker/gm).length, 1, "noted once per run");
        assert.match(m, /^svc\tgdm\.service\tenabled$/m);
        assert.match(m, /^group\tdocker$/m);
        assert.match(m, /^shell\t\/bin\/bash$/m);
        assert.equal(m.match(/^shell/gm).length, 1);
        assert.match(m, /^ufw\tfrom 10\.0\.0\.0\/8 to any app Steam$/m);
        assert.match(m, /^ufwstate\tinactive$/m);
        assert.match(s.calls(), /sudo systemctl enable --now docker\.service/);
        const x = s.restore();
        assert.equal(x.status, 0, x.stdout + x.stderr);
        const c = x.stdout + s.calls();
        // the password asked once, first, with why
        assert.match(x.stdout, /quyền quản trị/);
        assert.match(s.calls(), /^sudo -v\n/);
        assert.match(c, /sudo systemctl disable docker\.service/);
        assert.match(c, /sudo systemctl disable sddm\.service[\s\S]*sudo systemctl enable gdm\.service/, "sddm off before the old one is on");
        assert.match(c, /sudo gpasswd -d u docker/);
        assert.match(c, /sudo chsh -s \/bin\/bash u/);
        assert.match(c, /sudo ufw delete allow from 10\.0\.0\.0\/8 to any app Steam/);
        assert.match(c, /sudo ufw disable/);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("restore: a manifest line with an unexpected value is refused, never run", () => {
    const s = sandbox();
    try {
        fs.writeFileSync(path.join(s.B, "manifest.tsv"), [
            "svc\tx.service; rm -rf /\tdisabled", "group\twheel", "group\t../x", "shell\t/tmp/evil", "ufw\tallow; reboot",
            "nm\tnot-a-uuid", "rootdir\t/etc\tnew", "rootdir\t/usr/share/sddm/themes/../../../etc\tnew", ""].join("\n"));
        const x = s.restore();
        assert.equal(x.status, 1, "refused lines make the restore fail");
        assert.doesNotMatch(s.calls(), /rm -rf|gpasswd|chsh|reboot|nmcli|ufw/, s.calls());
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("restore: NetworkManager profile made → deleted; changed → its file back + reload; SDDM theme new → removed", () => {
    const s = sandbox();
    try {
        const r = s.sh('nm_note_change Wired; nm_note_new Wired; root_dir_note /usr/share/sddm/themes/hoangducdt');
        assert.equal(r.status, 0, r.stderr);
        const m = s.manifest();
        assert.match(m, /^root\t\/etc\/NetworkManager\/system-connections\/Wired\.nmconnection\tnew$/m);
        assert.match(m, /^nm\t11111111-2222-3333-4444-555555555555$/m);
        assert.match(m, /^rootdir\t\/usr\/share\/sddm\/themes\/hoangducdt\tnew$/m);
        const x = s.restore();
        assert.equal(x.status, 0, x.stdout + x.stderr);
        const c = s.calls();
        assert.match(c, /sudo nmcli con delete uuid 11111111-2222-3333-4444-555555555555/);
        assert.match(c, /sudo rm -rf \/usr\/share\/sddm\/themes\/hoangducdt/);
        assert.match(c, /sudo nmcli con reload/);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("modules note what they change for --restore (helpers, not bare systemctl/usermod/chsh/ufw)", () => {
    const bad = [];
    for (const f of fs.readdirSync(path.join(root, "modules"))) {
        fs.readFileSync(path.join(root, "modules", f), "utf8").split("\n").forEach((l, i) => {
            if (/^\s*#/.test(l)) return;
            if (/as_root (systemctl (enable|disable)|usermod|gpasswd|chsh|ufw (allow|--force enable|enable))/.test(l)) bad.push(f + ":" + (i + 1) + " " + l.trim());
        });
    }
    assert.deepEqual(bad, []);
});

// a rule that was already there ("Skipping adding existing rule") is not the run's: never noted, so
// --restore doesn't delete a rule the machine had before
test("ufw_allow: a rule already there is not noted (restore must not delete it)", () => {
    const s = sandbox();
    try {
        fs.writeFileSync(path.join(s.d, "bin/sudo"), `#!/bin/sh\n[ "$1" = ufw ] && [ "$2" = allow ] && [ "$3" = ssh ] && { echo "Skipping adding existing rule"; exit 0; }\n[ "$1" = ufw ] && [ "$2" = allow ] && { echo "Rule added"; exit 0; }\nexit 0\n`, { mode: 0o755 });
        const r = s.sh("ufw_allow ssh; ufw_allow from 10.0.0.0/8 to any app Steam; echo > /dev/null");
        assert.equal(r.status, 0, r.stderr);
        const m = fs.existsSync(path.join(s.B, "manifest.tsv")) ? s.manifest() : "";
        assert.doesNotMatch(m, /^ufw\tssh$/m);
        assert.match(m, /^ufw\tfrom 10\.0\.0\.0\/8 to any app Steam$/m);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

// audit 3 R1#1: a second --restore of the same run (pressed again, or --rollback after a failure)
// took the user's ORIGINAL, put back by the first one, for "changed since install" and moved it to
// .da-sua — gone from its real path, exit 0. Now a run restored in full says so and does nothing;
// a file whose backup was already put back is never touched again.
test("restore twice: the original put back by the first run stays where it is", () => {
    const s = sandbox();
    try {
        const home = path.dirname(path.dirname(s.B)), rel = ".config/kitty/kitty.conf", p = path.join(home, rel);
        fs.mkdirSync(path.dirname(p), { recursive: true });
        fs.writeFileSync(p, "MY OWN CONFIG\n");
        const r = s.sh(`backup "${p}" && cp "${root}/home/${rel}" "${p}" && manifest copy "${p}"`);
        assert.equal(r.status, 0, r.stderr);
        let x = s.restore();
        assert.equal(x.status, 0, x.stdout + x.stderr);
        assert.equal(fs.readFileSync(p, "utf8"), "MY OWN CONFIG\n", "first restore puts the original back");
        x = s.restore();
        assert.equal(x.status, 0, x.stdout + x.stderr);
        assert.equal(fs.readFileSync(p, "utf8"), "MY OWN CONFIG\n", "second restore leaves it there");
        assert.ok(!fs.existsSync(p + ".da-sua"));
        assert.match(x.stdout, /đã được khôi phục/);
        // a partial rerun (marker gone): still nothing moved aside
        fs.rmSync(path.join(s.B, "restored"), { force: true });
        x = s.restore();
        assert.equal(fs.readFileSync(p, "utf8"), "MY OWN CONFIG\n");
        assert.ok(!fs.existsSync(p + ".da-sua"));
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("root_dir_note: the copy of a system folder in ~/.dotfiles-backup belongs to the user; restoring gives it back to root (audit 3 R2#13)", () => {
    const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
    const root = path.join(__dirname, "..");
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-rdn-"));
    try {
        const bin = path.join(d, "bin"), log = path.join(d, "sudo.log"), B = path.join(d, "backup"), src = path.join(d, "sys/theme");
        fs.mkdirSync(bin); fs.mkdirSync(src, { recursive: true }); fs.writeFileSync(path.join(src, "f"), "x");
        fs.writeFileSync(path.join(bin, "sudo"), `#!/bin/sh\necho "$*" >> "${log}"\nexec "$@"\n`, { mode: 0o755 });
        const r = spawnSync("bash", ["-c", `. "${root}/lib/common.sh"; BACKUP="${B}"; root_dir_note "${src}"`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT_DRY: "0" } });
        assert.equal(r.status, 0, r.stderr);
        assert.ok(fs.existsSync(path.join(B, "root" + src, "f")));
        // the user's own copy, unpacked by the user — root never chowns in HOME (audit 4 R2#5)
        assert.equal(fs.statSync(path.join(B, "root" + src, "f")).uid, process.getuid());
        assert.doesNotMatch(fs.readFileSync(log, "utf8"), /^(chown|cp)\b/m);
        const rs = fs.readFileSync(path.join(root, "scripts/restore.sh"), "utf8");
        // put back as root's: a file written by root from what this user reads, a folder unpacked by
        // root in a folder of its own (audit 4 R2#6)
        assert.match(rs, /sudo install -m "\$mode" -o root -g root \/dev\/stdin "\$path" < "\$src"/);
        assert.match(rs, /sudo chown -R root:root -- "\$path"/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("system writes go through the backed-up helpers; a mount point the install made is removed by --restore when empty (5.5 A3)", () => {
    const fs = require("node:fs"), path = require("node:path");
    const root = path.join(__dirname, "..");
    for (const f of fs.readdirSync(path.join(root, "modules")).filter(f => f.endsWith(".sh"))) {
        const src = fs.readFileSync(path.join(root, "modules", f), "utf8").split("\n").filter(l => !/^\s*#/.test(l)).join("\n");
        assert.doesNotMatch(src, /\b(as_root|sudo)\s+(tee|cp|mv|install|sed\s+-i|ln)\b/, f + ": use root_write / root_append / backup_root");
    }
    assert.match(fs.readFileSync(path.join(root, "modules/72-drives.sh"), "utf8"), /\[ -d "\$mp" \] \|\| \{ plan mkdir "\$mp"; manifest mkdir "\$mp"; \}/);
    const rs = fs.readFileSync(path.join(root, "scripts/restore.sh"), "utf8");
    assert.match(rs, /mkdir\) if \[\[ "\$path" =~ \^\/\(mnt\|media\)/);
    assert.match(rs, /sudo rmdir --ignore-fail-on-non-empty/);
});

test("install.sh --uninstall: every run undone newest first, the packages the runs added listed (never removed) (5.7 C1)", () => {
    const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
    const root = path.join(__dirname, "..");
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-un-"));
    try {
        const home = path.join(d, "home"), b = path.join(home, ".dotfiles-backup");
        for (const [r, before, after] of [["20260101-000000", "a\n", "a\nbig-pkg\n"], ["20260102-000000", "a\nbig-pkg\n", "a\nbig-pkg\nlittle (AUR)\n"]]) {
            fs.mkdirSync(path.join(b, r), { recursive: true });
            fs.writeFileSync(path.join(b, r, "manifest.tsv"), `link\t${home}/.x\n`);
            fs.writeFileSync(path.join(b, r, "packages-before.txt"), before); fs.writeFileSync(path.join(b, r, "packages-after.txt"), after);
        }
        const r = spawnSync("bash", [path.join(root, "install.sh"), "--uninstall", "--dry-run"], { encoding: "utf8", env: { ...process.env, HOME: home, DOT_LANG: "vi", SELL_DIR: path.join(d, "nosell") } });
        const out = r.stdout + r.stderr;
        assert.equal(r.status, 0, out);
        assert.ok(out.indexOf("20260102-000000") < out.indexOf("20260101-000000"), "newest first");
        assert.match(out, /Gói các lần cài đã thêm .*big-pkg little/);
        assert.doesNotMatch(out, /pacman -Rns big-pkg/, "listed, not removed");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 4 R2#6: manifest.tsv is a file of the user's — a "root" line naming any path made --restore
// (with sudo) delete /etc/passwd or drop a sudoers file in; a saved copy swapped for a symlink was
// copied as a link. Only the paths the modules write, a plain file, written as root from what the
// user can read.
test("restore: a root line outside the paths the modules write is refused; a saved symlink is refused", () => {
    const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
    const root = path.join(__dirname, "..");
    const h = fs.mkdtempSync(path.join(os.tmpdir(), "hd-rr-"));
    try {
        const B = path.join(h, ".dotfiles-backup/20991231-235959");
        fs.mkdirSync(path.join(B, "root/etc/sudoers.d"), { recursive: true });
        fs.writeFileSync(path.join(B, "root/etc/sudoers.d/zz-any"), "u ALL=(ALL) NOPASSWD: ALL\n");
        fs.mkdirSync(path.join(B, "root/etc"), { recursive: true });
        fs.symlinkSync("/etc/hostname", path.join(B, "root/etc/fstab"));
        fs.writeFileSync(path.join(B, "manifest.tsv"), "root\t/etc/sudoers.d/zz-any\tsaved\nroot\t/etc/passwd\tnew\nroot\t/etc/fstab\tsaved\nroot\t/etc/sddm.conf.d/../sudoers\tnew\n");
        const r = spawnSync("bash", [path.join(root, "scripts/restore.sh"), "20991231-235959", "--dry-run"], { encoding: "utf8", env: { ...process.env, HOME: h, LANG: "vi_VN.UTF-8", LC_ALL: "", LC_MESSAGES: "" } });
        const out = r.stdout + r.stderr;
        assert.doesNotMatch(out, /^\[dry-run\].*(sudoers|passwd|fstab)/m, out);
        assert.equal((out.match(/Bỏ qua dòng lạ/g) || []).length, 4, out);
    } finally { fs.rmSync(h, { recursive: true, force: true }); }
});

test("restore: every system path a module writes is one restore.sh accepts (root_path_ok)", () => {
    const fs = require("node:fs"), path = require("node:path"), { spawnSync } = require("node:child_process");
    const root = path.join(__dirname, "..");
    const paths = new Set();
    for (const f of fs.readdirSync(path.join(root, "modules")))
        for (const m of fs.readFileSync(path.join(root, "modules", f), "utf8").matchAll(/(?:root_write|root_append|backup_root)\s+"?(\/[^\s"|;)]+)/g)) paths.add(m[1]);
    for (const p of ["/etc/locale.gen", "/etc/pacman.conf", "/etc/pacman.d/mirrorlist", "/etc/NetworkManager/system-connections/x.nmconnection",
        "/usr/local/lib/hoangducdt-dot/rebuild-quickshell.sh", "/etc/pacman.d/hooks/hoangducdt-quickshell-qt.hook", "/etc/systemd/system/hoangducdt-quickshell-rebuild.service",
        "/etc/modprobe.d/zz-hoangducdt-nvidia.conf", "/etc/sddm.conf.d/zz-hoangducdt-wayland.conf"]) paths.add(p);
    assert.ok(paths.size > 15);
    for (const p of paths) {
        const r = spawnSync("bash", ["-c", `. "${root}/lib/common.sh"; root_path_ok "$1"`, "x", p], { encoding: "utf8" });
        assert.equal(r.status, 0, p);
    }
    for (const p of ["/etc/passwd", "/etc/sudoers.d/x", "/etc/sddm.conf.d/../shadow", "/usr/bin/sudo", "etc/fstab"]) {
        const r = spawnSync("bash", ["-c", `. "${root}/lib/common.sh"; root_path_ok "$1"`, "x", p], { encoding: "utf8" });
        assert.notEqual(r.status, 0, p);
    }
});
