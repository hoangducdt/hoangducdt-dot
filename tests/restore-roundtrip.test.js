// 4.26: --restore puts the machine back exactly as it was. A whole system in a folder: a fake sudo
// runs each command with the system's paths (/etc, /usr, /boot) moved into it, and fake systemctl /
// usermod / gpasswd / chsh / ufw keep their state there as files. The install's own helpers
// (lib/common.sh) change files, a folder, services, a group, the login shell and the firewall; the
// tree is then different; scripts/restore.sh must bring every byte and mode back (packages aside:
// they are listed, never removed).
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), crypto = require("node:crypto");
const { spawnSync } = require("node:child_process");
const root = path.join(__dirname, "..");
// the scripts under test are sourced by "$T_ROOT/…" (shell code never carries the path itself: a
// checkout path with " or $ in it would break out of it — CodeQL js/shell-command-injection-from-environment)
process.env.T_ROOT = root;
// a system's own umask (022): restore.sh takes group/others write off a folder it puts back (go-w —
// audit 4 R2#6), so a tree made under a user's 002 (a new user's default on some systems) would come
// back 755 where it was 775 — the folder made here as /usr/share is on a real system
process.umask(0o022);

// every file and folder under d: path, mode, content hash (a symlink: its target)
function snapshot(d) {
    const out = [];
    const walk = (p) => {
        for (const e of fs.readdirSync(p, { withFileTypes: true }).sort((a, b) => a.name < b.name ? -1 : 1)) {
            const f = path.join(p, e.name), st = fs.lstatSync(f), rel = path.relative(d, f);
            if (st.isSymbolicLink()) out.push(`${rel} -> ${fs.readlinkSync(f)}`);
            else if (st.isDirectory()) { out.push(`${rel}/ ${(st.mode & 0o7777).toString(8)}`); walk(f); }
            else out.push(`${rel} ${(st.mode & 0o7777).toString(8)} ${crypto.createHash("sha256").update(fs.readFileSync(f)).digest("hex")}`);
        }
    };
    walk(d);
    return out;
}

function machine() {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-rt-"));
    const R = path.join(d, "sys"), bin = path.join(d, "bin"), home = path.join(d, "home");
    const B = path.join(home, ".dotfiles-backup/20260101-000000");
    for (const x of [bin, B, R]) fs.mkdirSync(x, { recursive: true });
    const put = (rel, text, mode = 0o644) => { const f = path.join(R, rel); fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, text); fs.chmodSync(f, mode); };
    // the system before the install
    put("etc/fstab", "UUID=1 / btrfs defaults 0 0\n");
    put("etc/pacman.conf", "[options]\nArchitecture = auto\n");
    put("etc/sddm.conf.d/10-mine.conf", "[Theme]\nCurrent=breeze\n", 0o600);
    put("usr/share/sddm/themes/hoangducdt/Main.qml", "// old theme\n");
    put("usr/share/sddm/themes/hoangducdt/theme.conf", "[General]\n");
    put("state/svc/gdm.service", "enabled\n");
    put("state/svc/sddm.service", "disabled\n");
    put("state/svc/docker.service", "disabled\n");
    put("state/groups", "u wheel\n");
    put("state/shell", "/bin/bash\n");
    put("state/ufw-status", "inactive\n");
    put("state/ufw-rules", "");
    const S = path.join(R, "state");
    const w = (n, body) => fs.writeFileSync(path.join(bin, n), "#!/bin/bash\n" + body + "\n", { mode: 0o755 });
    // sudo: the command run with /etc, /usr, /boot moved under the folder; -o/-g of install and chown
    // dropped (not root here)
    w("sudo", `case "$1" in -v|-k) exit 0;; -n) shift;; esac
a=(); skip=0
for x in "$@"; do
    if [ $skip = 1 ]; then skip=0; continue; fi
    case "$x" in -o|-g) [ "\${a[0]}" = install ] && { skip=1; continue; };; esac
    case "$x" in /etc/*|/usr/*|/boot/*) a+=("${R}$x");; *) a+=("$x");; esac
done
[ "\${a[0]}" = chown ] && exit 0
exec "\${a[@]}"`);
    w("systemctl", `case "$1" in
    is-enabled) cat "${S}/svc/$2" 2>/dev/null || { echo not-found; exit 1; }; exit 0;;
    enable) u="\${@: -1}"; echo enabled > "${S}/svc/$u";;
    disable) echo disabled > "${S}/svc/$2";;
esac
exit 0`);
    w("id", `[ "$1" = -nG ] && { cut -d' ' -f2- "${S}/groups"; exit 0; }; exec /usr/bin/id "$@"`);
    // (state rewritten in place: its mode stays)
    w("usermod", `[ "$1" = -aG ] && { g="$(printf '%s %s\\n' "$(cat "${S}/groups")" "$2" | tr -s ' ')"; printf '%s\\n' "$g" > "${S}/groups"; }; exit 0`);
    w("gpasswd", `[ "$1" = -d ] && { g="$(tr ' ' '\\n' < "${S}/groups" | grep -vx "$3" | paste -sd' ')"; printf '%s\\n' "$g" > "${S}/groups"; }; exit 0`);
    w("getent", `echo "u:x:1000:1000::/home/u:$(cat "${S}/shell")"`);
    w("chsh", `[ "$1" = -s ] && echo "$2" > "${S}/shell"; exit 0`);
    w("ufw", `case "$1" in
    status) echo "Status: $(cat "${S}/ufw-status")";;
    --force) echo active > "${S}/ufw-status";;
    disable) echo inactive > "${S}/ufw-status";;
    allow) shift; echo "$*" >> "${S}/ufw-rules"; echo "Rule added";;
    delete) shift 2; r="$(grep -vxF "$*" "${S}/ufw-rules")"; printf '%s' "\${r:+$r$'\\n'}" > "${S}/ufw-rules";;
esac
exit 0`);
    // (root's record of the saved files — /var/lib/hoangducdt-dot — beside the system folder: audit 5 R2#2)
    const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home, USER: "u", DOT_DRY: "0", BACKUP: B, DOT_LANG: "vi", DOT_ROOT_LEDGER: path.join(d, "ledger") };
    const sh = (code) => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; ${code}`], { encoding: "utf8", env });
    const restore = () => spawnSync("bash", [path.join(root, "scripts/restore.sh"), "20260101-000000"], { encoding: "utf8", env });
    return { d, R, B, sh, restore };
}

test("--restore round trip: files, a folder, services, a group, the login shell and the firewall come back exactly as they were (4.26)", () => {
    const m = machine();
    try {
        const before = snapshot(m.R);
        // what the modules do (the same helpers, the same order of kinds)
        const r = m.sh([
            'root_append /etc/fstab "UUID=2 /mnt/Data auto nofail 0 0"',
            'printf "[options]\\nArchitecture = auto\\nIgnorePkg = quickshell\\n" | root_write /etc/pacman.conf',
            'printf "[zram0]\\n" | root_write /etc/systemd/zram-generator.conf',
            'printf "[Theme]\\nCurrent=hoangducdt\\n" | root_write /etc/sddm.conf.d/hoangducdt.conf',
            'root_dir_note /usr/share/sddm/themes/hoangducdt',
            'sudo rm -rf /usr/share/sddm/themes/hoangducdt && sudo mkdir -p /usr/share/sddm/themes/hoangducdt && echo "// new" | sudo tee /usr/share/sddm/themes/hoangducdt/Main.qml >/dev/null',
            'svc_disable gdm.service', 'svc_enable sddm.service', 'svc_enable --now docker.service',
            'group_add docker', 'login_shell /usr/bin/fish',
            'ufw_allow from 10.0.0.0/8 to any app Steam', 'ufw_on'
        ].join(" && "));
        assert.equal(r.status, 0, r.stdout + r.stderr);
        const during = snapshot(m.R);
        assert.notDeepEqual(during, before, "the install changed the system");
        for (const f of ["etc/systemd/zram-generator.conf", "etc/sddm.conf.d/hoangducdt.conf"]) assert.ok(fs.existsSync(path.join(m.R, f)), f);
        assert.equal(fs.readFileSync(path.join(m.R, "state/ufw-status"), "utf8"), "active\n");
        const x = m.restore();
        assert.equal(x.status, 0, x.stdout + x.stderr);
        assert.deepEqual(snapshot(m.R), before, "every file, mode, folder and state back as before");
        // a second restore changes nothing (audit 3 R1#1)
        const y = m.restore();
        assert.equal(y.status, 0);
        assert.deepEqual(snapshot(m.R), before);
    } finally { fs.rmSync(m.d, { recursive: true, force: true }); }
});

test("--restore round trip: every system helper a module calls is one the round trip covers (a new kind needs its own case here)", () => {
    // the change helpers of lib/common.sh: each one notes something restore.sh undoes
    const src = fs.readFileSync(path.join(root, "lib/common.sh"), "utf8");
    const helpers = ["root_write", "root_append", "root_dir_note", "svc_enable", "svc_disable", "group_add", "login_shell", "ufw_allow", "ufw_on", "nm_note_new", "nm_note_change"];
    for (const h of helpers) assert.match(src, new RegExp("^" + h + "\\(\\)", "m"), h);
    const kinds = [...src.matchAll(/^#\s{3}([a-z]+)<TAB>/gm)].map(m => m[1]);
    const restore = fs.readFileSync(path.join(root, "scripts/restore.sh"), "utf8");
    for (const k of kinds) assert.match(restore, new RegExp("^\\s+" + k + "\\)", "m"), "restore.sh handles " + k);
});
