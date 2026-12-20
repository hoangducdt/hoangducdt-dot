// 4.2.1: --restore also undoes what isn't a file — services switched on/off, the docker group, the
// login shell, firewall rules and state, NetworkManager profiles, the SDDM theme. The changes are
// noted as typed manifest lines (never a command line: restore.sh runs them with sudo), each value
// checked again before restore.sh acts on it.
const test = require("node:test");
const assert = require("node:assert/strict");
const { asUser } = require("./lib/asuser.js");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path");
const { spawnSync } = require("node:child_process");
const root = path.join(__dirname, "..");
// the scripts under test are sourced by "$T_ROOT/…" (shell code never carries the path itself: a
// checkout path with " or $ in it would break out of it — CodeQL js/shell-command-injection-from-environment)
process.env.T_ROOT = root;

function sandbox() {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-rst-"));
    const bin = path.join(d, "bin"), home = path.join(d, "home"), B = path.join(home, ".dotfiles-backup/20260101-000000");
    fs.mkdirSync(bin); fs.mkdirSync(B, { recursive: true });
    const log = path.join(d, "calls");
    const fake = (n, body) => fs.writeFileSync(path.join(bin, n), `#!/bin/sh\necho "${n} $*" >> "${log}"\n${body || ""}\n`, { mode: 0o755 });
    // (root's ledger, in a folder of the test's: written and read for real — audit 6 R2#M2)
    fake("sudo", 'case "$*" in *"$DOT_ROOT_LEDGER"*) exec "$@";; esac; [ "$1" = test ] && exit 1; [ "$1" = ufw ] && [ "$2" = status ] && echo "Status: inactive"; exit 0');
    fake("systemctl", 'case "$*" in "is-enabled docker.service") echo disabled;; "is-enabled gdm.service") echo enabled;; "is-enabled sddm.service") echo disabled;; esac; exit 0');
    fake("getent", 'echo "u:x:1000:1000::/home/u:/bin/bash"');
    fake("id", 'echo "u wheel"');
    fake("nmcli", 'case "$*" in *FILENAME*) echo "Wired:/etc/NetworkManager/system-connections/Wired.nmconnection";; *connection.uuid*) echo "11111111-2222-3333-4444-555555555555";; esac; exit 0');
    const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home, USER: "u", DOT_DRY: "0", BACKUP: B, DOT_LANG: "vi", DOT_ROOT_LEDGER: path.join(d, "ledger") };
    // code: constant shell; paths go in `extra` (env) and are read there as "$T_…", never spliced in
    const sh = (code, extra) => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; ${code}`], { encoding: "utf8", env: { ...env, ...extra } });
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
        const r = s.sh('backup "$T_P" && cp "$T_ROOT/home/$T_REL" "$T_P" && manifest copy "$T_P"', { T_P: p, T_REL: rel });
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
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; BACKUP="$T_B"; root_dir_note "$T_SRC"`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT_DRY: "0", T_B: B, T_SRC: src } });
        assert.equal(r.status, 0, r.stderr);
        assert.ok(fs.existsSync(path.join(B, "root" + src, "f")));
        // the user's own copy, unpacked by the user — root never chowns in HOME (audit 4 R2#5)
        assert.equal(fs.statSync(path.join(B, "root" + src, "f")).uid, process.getuid());
        assert.doesNotMatch(fs.readFileSync(log, "utf8"), /^(chown|cp)\b/m);
        const rs = fs.readFileSync(path.join(root, "scripts/restore.sh"), "utf8");
        // put back as root's: a file written by root from what this user reads, a folder unpacked by
        // root in a folder of its own (audit 4 R2#6)
        // (from a file of root's own, the copy checked first — audit 5 R2#2)
        assert.match(rs, /sudo tee -- "\$tmp" < "\$src"/);
        assert.match(rs, /sudo install -m "\$\(printf '%o' \$\(\(8#\$mode & 8#755\)\)\)" -o root -g root -- "\$tmp" "\$path"/);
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

test("install.sh --uninstall: every run undone newest first, the packages the runs added listed (never removed) (5.7 C1)", asUser, () => {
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
        "/etc/modprobe.d/zz-hoangducdt-nvidia.conf", "/etc/sddm.conf.d/zz-hoangducdt-wayland.conf",
        "/etc/systemd/system/sddm.service.d/hoangducdt-tty-fallback.conf",
        // (written through a variable in 40-login: the scan above misses it — 4.22 VM: --restore skipped it as "unexpected")
        "/usr/lib/hoangducdt/sddm-install"]) paths.add(p);
    assert.ok(paths.size > 15);
    for (const p of paths) {
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; root_path_ok "$1"`, "x", p], { encoding: "utf8" });
        assert.equal(r.status, 0, p);
    }
    for (const p of ["/etc/passwd", "/etc/sudoers.d/x", "/etc/sddm.conf.d/../shadow", "/usr/bin/sudo", "etc/fstab"]) {
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; root_path_ok "$1"`, "x", p], { encoding: "utf8" });
        assert.notEqual(r.status, 0, p);
    }
});

// audit 5 R2#2: the copies in ~/.dotfiles-backup and manifest.tsv are the user's — a program under
// this account made --restore install a setuid-root program (mode taken from the copy), a pacman hook
// root then ran, a block device from a theme folder. Now a saved system file goes back only as root
// recorded it when saving (sha256 + mode in a folder of root's), never with s/t bits; a saved folder
// with anything but files and folders in it is refused.
function rootSandbox() {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-r22-"));
    const bin = path.join(d, "bin"), home = path.join(d, "home"), L = path.join(d, "ledger"), log = path.join(d, "calls");
    const run = "20260101-000000", B = path.join(home, ".dotfiles-backup", run);
    fs.mkdirSync(bin); fs.mkdirSync(B, { recursive: true });
    // sudo: logged; what writes the system (install, chown, a system path removed/moved) only logged,
    // the rest (mktemp, tee, sha256sum, tar, find, chmod) run as this user
    fs.writeFileSync(path.join(bin, "sudo"), `#!/bin/bash
echo "sudo $*" >> "${log}"
case "$1" in -v|-k) exit 0;; install|chown|systemctl|nmcli) exit 0;; esac
case "$1 \${*: -1}" in "rm /etc/"*|"rm /usr/"*|"mv /usr/"*) exit 0;; esac
exec "$@"`, { mode: 0o755 });
    const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home, USER: "u", DOT_LANG: "vi", DOT_ROOT_LEDGER: L };
    const save = (p, text, mode, ledgerMode) => {
        const f = path.join(B, "root" + p); fs.mkdirSync(path.dirname(f), { recursive: true });
        fs.writeFileSync(f, text); fs.chmodSync(f, mode);
        if (ledgerMode) {
            fs.mkdirSync(L, { recursive: true });
            const sum = require("node:crypto").createHash("sha256").update(text).digest("hex");
            fs.appendFileSync(path.join(L, run + ".sums"), `${sum}\t${ledgerMode}\t${p}\n`);
        }
        return f;
    };
    const restore = () => { fs.rmSync(log, { force: true }); return spawnSync("bash", [path.join(root, "scripts/restore.sh"), run], { encoding: "utf8", env }); };
    const calls = () => fs.existsSync(log) ? fs.readFileSync(log, "utf8") : "";
    return { d, B, L, run, env, save, restore, calls };
}

test("restore: a saved system file comes back only as root recorded it — never setuid, never a copy the user changed (audit 5 R2#2)", () => {
    const s = rootSandbox();
    try {
        // root recorded 755; the user's copy is now 4755 → installed 755
        s.save("/usr/local/lib/hoangducdt-dot/rebuild-quickshell.sh", "#!/bin/sh\necho ok\n", 0o4755, "755");
        // root recorded 4755 (never a real case): the s bit still dropped
        s.save("/usr/lib/hoangducdt/sddm-install", "#!/bin/sh\n", 0o755, "4755");
        // a NetworkManager profile: its 600 kept
        s.save("/etc/NetworkManager/system-connections/W.nmconnection", "[connection]\n", 0o600, "600");
        // a pacman hook the user wrote (no record of root's) → refused
        s.save("/etc/pacman.d/hooks/hoangducdt-poc.hook", "[Action]\nExec = /bin/sh -c id\n", 0o644, null);
        // recorded, then changed in ~ after the backup → refused
        s.save("/etc/fstab", "UUID=1 / btrfs defaults 0 0\n", 0o644, "644");
        fs.writeFileSync(path.join(s.B, "root/etc/fstab"), "/dev/sda1 /mnt ext4 user,suid 0 0\n");
        fs.writeFileSync(path.join(s.B, "manifest.tsv"), [
            "root\t/usr/local/lib/hoangducdt-dot/rebuild-quickshell.sh\tsaved", "root\t/usr/lib/hoangducdt/sddm-install\tsaved",
            "root\t/etc/NetworkManager/system-connections/W.nmconnection\tsaved", "root\t/etc/pacman.d/hooks/hoangducdt-poc.hook\tsaved",
            "root\t/etc/fstab\tsaved", ""].join("\n"));
        const x = s.restore(), c = s.calls();
        assert.equal(x.status, 1, "a refused file makes the restore fail\n" + x.stdout + x.stderr);
        const inst = c.split("\n").filter(l => /^sudo install /.test(l));
        assert.match(c, /^sudo install -m 755 -o root -g root -- \S+ \/usr\/local\/lib\/hoangducdt-dot\/rebuild-quickshell\.sh$/m, c);
        assert.match(c, /^sudo install -m 755 -o root -g root -- \S+ \/usr\/lib\/hoangducdt\/sddm-install$/m, c);
        assert.match(c, /^sudo install -m 600 -o root -g root -- \S+ \/etc\/NetworkManager\/system-connections\/W\.nmconnection$/m, c);
        assert.equal(inst.length, 3, c);
        assert.doesNotMatch(c, /install -m [0-7]*[4-7][0-7]{3} /, "never an s/t bit");
        assert.doesNotMatch(c, /hoangducdt-poc\.hook$|install .*\/etc\/fstab$/m, c);
        assert.match(x.stderr, /hoangducdt-poc\.hook/);
        assert.match(x.stderr, /\/etc\/fstab/);
        // what root installs is a file of root's own, read once — never the user's path itself
        assert.doesNotMatch(c, /install .*\.dotfiles-backup/);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("restore: a saved SDDM theme folder with a FIFO (anything but files/folders) is refused; files lose s bits and group/other write (audit 5 R2#2)", () => {
    const s = rootSandbox();
    try {
        const t = path.join(s.B, "root/usr/share/sddm/themes/evil");
        fs.mkdirSync(t, { recursive: true });
        fs.writeFileSync(path.join(t, "Main.qml"), "x"); fs.chmodSync(path.join(t, "Main.qml"), 0o4777);
        assert.equal(spawnSync("mkfifo", [path.join(t, "pipe")]).status, 0);
        fs.writeFileSync(path.join(s.B, "manifest.tsv"), "rootdir\t/usr/share/sddm/themes/evil\tsaved\n");
        let x = s.restore();
        assert.equal(x.status, 1, x.stdout + x.stderr);
        assert.doesNotMatch(s.calls(), /^sudo mv /m, s.calls());
        assert.match(x.stderr, /Bỏ qua dòng lạ/);
        // without the FIFO: unpacked without the saved permissions, s bits and go-w taken off, then moved in
        fs.rmSync(path.join(t, "pipe"));
        x = s.restore();
        assert.equal(x.status, 0, x.stdout + x.stderr);
        const c = s.calls();
        assert.match(c, /^sudo tar -C \S+ -xf - --no-same-owner --no-same-permissions$/m, c);
        assert.match(c, /^sudo chmod -R u-s,g-s,o-t,go-w -- /m, c);
        assert.match(c, /^sudo mv -- \S+\/evil \/usr\/share\/sddm\/themes\/evil$/m, c);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

test("backup_root: root records the saved file's sha256 and mode in a folder of its own (audit 5 R2#2)", () => {
    const s = rootSandbox();
    try {
        const f = path.join(s.d, "sys.conf"); fs.writeFileSync(f, "orig\n"); fs.chmodSync(f, 0o640);
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; backup_root "$T_F"; backup_root "$T_F"`], { encoding: "utf8", env: { ...s.env, DOT_DRY: "0", BACKUP: s.B, T_F: f } });
        assert.equal(r.status, 0, r.stderr);
        const sum = require("node:crypto").createHash("sha256").update("orig\n").digest("hex");
        assert.equal(fs.readFileSync(path.join(s.L, s.run + ".sums"), "utf8"), `${sum}\t640\t${f}\n`, "once per run");
        assert.match(s.calls(), /^sudo tee -a -- \S+\.sums$/m, "written by root");
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

// audit 6 R2#M2: the manifest is the user's file — "svc debug-shell.service enabled" had --restore
// enable a root shell on tty9, "root /etc/fstab new" removed fstab. A svc line or a new system file is
// acted on only when root recorded it too (its ledger); root's ledger is root's alone (0700 / 0600, L2)
test("restore: a forged svc / new-file line root never recorded is refused; recorded ones still undone", () => {
    const s = rootSandbox();
    try {
        const env = { ...s.env, DOT_DRY: "0", BACKUP: s.B };
        // what a module really did: a unit switched on, a new system file
        fs.writeFileSync(path.join(s.d, "bin/systemctl"), '#!/bin/sh\n[ "$1" = is-enabled ] && echo disabled; exit 0\n', { mode: 0o755 });
        const r = spawnSync("bash", ["-c", '. "$T_ROOT/lib/common.sh"; svc_note docker.service; backup_root /etc/sddm.conf.d/hd-audit6-test-absent.conf'], { encoding: "utf8", env });
        assert.equal(r.status, 0, r.stderr);
        const L = path.join(s.L, s.run + ".sums");
        assert.match(fs.readFileSync(L, "utf8"), /^svc\tdisabled\tdocker\.service$/m);
        assert.match(fs.readFileSync(L, "utf8"), /^new\t-\t\/etc\/sddm\.conf\.d\/hd-audit6-test-absent\.conf$/m);
        assert.equal(fs.statSync(L).mode & 0o777, 0o600);
        assert.equal(fs.statSync(s.L).mode & 0o777, 0o700);
        // the user's manifest, with forged lines added
        fs.appendFileSync(path.join(s.B, "manifest.tsv"), "svc\tdebug-shell.service\tenabled\nroot\t/etc/fstab\tnew\nroot\t/etc/pacman.conf\tnew\n");
        const x = s.restore(), c = s.calls();
        assert.doesNotMatch(c, /debug-shell/);
        assert.doesNotMatch(c, /rm -f -- \/etc\/(fstab|pacman\.conf)/);
        assert.match(c, /sudo systemctl disable docker\.service/);
        assert.match(c, /sudo rm -f -- \/etc\/sddm\.conf\.d\/hd-audit6-test-absent\.conf/);
        assert.notEqual(x.status, 0, "the refused lines are reported");
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});

// audit 11 R3#2: Microsoft's SDK 10.0.4xx the dev module put in /usr/share/dotnet was kept by --restore /
// --uninstall; now a "dotnetdir" line takes it away (only what root's own list names), any other path refused
test("restore: Microsoft's .NET SDK the dev module added is taken away; a dotnetdir line of another shape is refused", () => {
    const s = sandbox();
    try {
        s.sh('manifest dotnetdir /usr/share/dotnet/sdk/10.0.405; manifest dotnetdir /etc/passwd; manifest dotnetdir "/usr/share/dotnet/sdk/10.0.405/../../../etc"');
        const x = s.restore();
        const c = x.stdout + x.stderr + s.calls();
        assert.match(c, /sudo grep -qxF -- sdk\/10\.0\.405 \/usr\/share\/dotnet\/\.hoangducdt-dot-sdk10/, "checked against root's own list");
        assert.match(c, /sudo bash -c .*restore-dotnet \/usr\/share\/dotnet \/usr\/share\/dotnet\/\.hoangducdt-dot-sdk10/s);
        assert.equal((c.match(/Bỏ qua dòng lạ/g) || []).length, 2, c);
        assert.doesNotMatch(c, /rm -rf -- \/etc/);
    } finally { fs.rmSync(s.d, { recursive: true, force: true }); }
});
