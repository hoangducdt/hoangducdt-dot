const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path"), { spawnSync } = require("node:child_process");
const { asUser } = require("./lib/asuser.js");
const root = path.join(__dirname, "..");
const LANGS = ["en", "zh"];

// lib/i18n.tsv: "Vietnamese<TAB>English<TAB>中文" — the one dictionary of the installer (QML + bash)
function dict() {
    const rows = fs.readFileSync(path.join(root, "lib/i18n.tsv"), "utf8").split("\n").filter(l => l && !l.startsWith("#"));
    const d = new Map();
    for (const l of rows) {
        const f = l.split("\t");
        assert.equal(f.length, 3, "3 columns: " + l);
        assert.ok(f.every(x => x.trim()), "no empty translation: " + l);
        assert.ok(!d.has(f[0]), "duplicate: " + f[0]);
        // the same %1 %2 … placeholders in every language
        const ph = s => (s.match(/%\d/g) || []).sort().join();
        assert.equal(ph(f[1]), ph(f[0]), "placeholders (en): " + l);
        assert.equal(ph(f[2]), ph(f[0]), "placeholders (zh): " + l);
        d.set(f[0], f.slice(1));
    }
    return d;
}
const env = (lang, extra) => ({ ...process.env, PATH: "/usr/bin:/bin", DOT_LANG: lang, ...extra });
const eng = (e, ...a) => spawnSync("bash", [path.join(root, "engine/run.sh"), ...a], { encoding: "utf8", env: e });

test("i18n: every string the installer shows (QML I18n.tr, bash t) has English and Chinese", () => {
    const d = dict(), missing = [];
    const scan = (file, re) => { for (const m of fs.readFileSync(path.join(root, file), "utf8").matchAll(re)) { const k = m[1].replace(/\\(.)/g, "$1"); if (!d.has(k)) missing.push(file + ": " + k); } };
    for (const f of fs.readdirSync(path.join(root, "installer")).filter(f => f.endsWith(".qml"))) scan("installer/" + f, /I18n\.tr\("((?:[^"\\]|\\.)*)"\)/g);
    for (const f of ["install.sh", "lib/tui.sh", "engine/run.sh", "scripts/restore.sh", "lib/common.sh", "lib/update.sh", "lib/doctor.sh", "lib/plan.sh", "lib/preflight.sh"]) scan(f, /\b(?:t|say) "((?:[^"\\$]|\\.)*)"/g);
    assert.deepEqual(missing, []);
});

test("i18n: no Vietnamese text left outside I18n.tr in the installer's QML", () => {
    const vi = /[ăâđêôơưĂÂĐÊÔƠƯàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ]/i;
    const bad = [];
    for (const f of fs.readdirSync(path.join(root, "installer")).filter(f => f.endsWith(".qml") && f !== "I18n.qml")) {
        fs.readFileSync(path.join(root, "installer", f), "utf8").split("\n").forEach((l, i) => {
            const code = l.replace(/\/\/.*$/, "").replace(/I18n\.tr\("(?:[^"\\]|\\.)*"\)/g, "");
            for (const s of code.matchAll(/"((?:[^"\\]|\\.)*)"/g)) if (vi.test(s[1])) bad.push(f + ":" + (i + 1) + " " + s[1]);
        });
    }
    assert.deepEqual(bad, []);
});

test("i18n: every module's title, description and option labels exist in English and Chinese; groups are in the dictionary", () => {
    const d = dict(), vi = eng(env("vi"), "--list").stdout.trim().split("\n").map(l => l.split("\t"));
    const viOpts = eng(env("vi"), "--options").stdout.trim().split("\n").map(l => l.split("\t"));
    for (const g of new Set(vi.map(r => r[4]))) assert.ok(d.has(g), "group " + g);
    for (const lang of LANGS) {
        const rows = eng(env(lang), "--list").stdout.trim().split("\n").map(l => l.split("\t"));
        assert.equal(rows.length, vi.length);
        // (a translation may equal the Vietnamese one — a list of names — so look for the header itself)
        const file = id => fs.readFileSync(path.join(root, "modules", fs.readdirSync(path.join(root, "modules")).find(f => f.replace(/^\d+-|\.sh$/g, "") === id)), "utf8");
        const hdr = (id, h) => (file(id).match(new RegExp("^# " + h.replace(/[[\]]/g, "\\$&") + ":[ \t]*(.*)$", "m")) || [])[1];
        rows.forEach((r, i) => {
            assert.ok(hdr(r[0], `title[${lang}]`), lang + " title of " + r[0]);
            assert.ok(hdr(r[0], `desc[${lang}]`), lang + " desc of " + r[0]);
            assert.ok(hdr(r[0], `detail[${lang}]`), lang + " detail of " + r[0]);
            if (hdr(r[0], "warn")) assert.ok(hdr(r[0], `warn[${lang}]`), lang + " warning of " + r[0]);
            assert.equal(r[1], hdr(r[0], `title[${lang}]`));
            assert.equal(r[2], hdr(r[0], `desc[${lang}]`));
            assert.equal(r[4], vi[i][4], "the group stays the (Vietnamese) key");
        });
        const opts = eng(env(lang), "--options").stdout.trim().split("\n").map(l => l.split("\t"));
        assert.equal(opts.length, viOpts.length);
        opts.forEach((o, i) => {
            assert.match(file(o[0]), new RegExp("^# label\\[" + lang + "\\]: *" + o[1] + " *\\|", "m"), lang + " label of " + o[1]);
            assert.deepEqual(o.slice(0, 4), viOpts[i].slice(0, 4));
        });
    }
});

test("i18n: the language follows DOT_LANG, else LANG; unknown → Vietnamese; Chinese on a bare console → English", () => {
    const lib = path.join(root, "lib/i18n.sh");
    const sh = (e, code) => spawnSync("bash", ["-c", `. "${lib}"; ${code}`], { encoding: "utf8", env: { PATH: "/usr/bin:/bin", DOT: root, ...e } }).stdout;
    assert.equal(sh({ LANG: "zh_CN.UTF-8", TERM: "xterm" }, "echo $DOT_TLANG"), "zh\n");
    assert.equal(sh({ LANG: "en_US.UTF-8", DOT_LANG: "vi" }, "echo $DOT_TLANG"), "vi\n");
    assert.equal(sh({ LANG: "C" }, "echo $DOT_TLANG"), "vi\n");
    assert.equal(sh({ DOT_LANG: "zh", TERM: "linux" }, "echo $DOT_TLANG"), "en\n");
    assert.equal(sh({ DOT_LANG: "zh", TERM: "linux" }, "dot_lang"), "zh\n");      // (the graphical one can show it)
    assert.equal(sh({ DOT_LANG: "en" }, 't "Đã huỷ."'), "Cancelled.");
    assert.equal(sh({ DOT_LANG: "en" }, 't "Không có trong từ điển %1" "a&b"'), "Không có trong từ điển a&b");
    assert.equal(sh({ DOT_LANG: "en" }, 't "Không có module: %1" "x&y"'), "No such module: x&y");
    // one pass: an argument holding "%2" stays as it is; t "" says nothing on stderr
    assert.equal(sh({ DOT_LANG: "en" }, 't "Log: %1 (tiến trình: %2)" "/a%2b" "/c"'), "Log: /a%2b (progress: /c)");
    const empty = spawnSync("bash", ["-c", `. "${lib}"; t ""`], { encoding: "utf8", env: { PATH: "/usr/bin:/bin", DOT: root, DOT_LANG: "en" } });
    assert.equal(empty.stdout + empty.stderr, "");
});

test("i18n: the text installer and install.sh speak the chosen language", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-i18n-"));
    try {
        const m = path.join(d, "modules"); fs.mkdirSync(m);
        fs.writeFileSync(path.join(m, "10-base.sh"), "# title: Gốc\n# title[en]: Base\n# title[zh]: 基础\n# desc: d\n# default: on\n# group: Hệ thống\n# required: yes\nmain() { :; }\n");
        const e = env("en", { HOME: d, DOT_MODULES: m, DOT_LOGS: path.join(d, "logs"), DOT_TUI_DEFAULTS: "1", TERM: "xterm" });
        const r = spawnSync("bash", [path.join(root, "lib/tui.sh"), "--run", "base", "--dry-run"], { encoding: "utf8", env: e });
        assert.equal(r.status, 0, r.stderr);
        assert.match(r.stdout, /\[1\/1\] Base/);
        assert.match(r.stdout, /Done\./);
        const h = spawnSync("bash", [path.join(root, "install.sh"), "--bogus"], { encoding: "utf8", env: e });
        assert.match(h.stderr, /Unknown option: --bogus/);
        const z = spawnSync("bash", [path.join(root, "install.sh"), "--lang", "zh", "--bogus"], { encoding: "utf8", env: e });
        assert.match(z.stderr, /未知选项/);
        // --lang is read before anything else; a bad or missing value is refused
        assert.match(spawnSync("bash", [path.join(root, "install.sh"), "--bogus", "--lang", "zh"], { encoding: "utf8", env: e }).stderr, /未知选项/);
        const fr = spawnSync("bash", [path.join(root, "install.sh"), "--lang", "fr"], { encoding: "utf8", env: e });
        assert.equal(fr.status, 2); assert.match(fr.stderr, /vi, en, zh/);
        assert.equal(spawnSync("bash", [path.join(root, "install.sh"), "--lang"], { encoding: "utf8", env: e }).status, 2);
        assert.match(spawnSync("bash", [path.join(root, "install.sh"), "--list", "--lang", "en"], { encoding: "utf8", env: e }).stdout, /\tBase\t/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("install.sh: the language picked in the window ('@lang') is used for the install and the TTY messages, also on cancel", asUser, () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-lang-"));
    try {
        const bin = path.join(d, "bin"), m = path.join(d, "modules"), run = path.join(d, "run");
        fs.mkdirSync(bin); fs.mkdirSync(m); fs.mkdirSync(run, { mode: 0o700 });
        fs.writeFileSync(path.join(m, "10-base.sh"), "# title: Gốc\n# title[en]: Base\n# desc: d\n# default: on\n# group: G\n# required: yes\nmain() { :; }\n");
        for (const c of ["cage", "fc-list"]) fs.writeFileSync(path.join(bin, c), "#!/bin/sh\necho 'JetBrainsMono Nerd Material Symbols'\n", { mode: 0o755 });
        const go = sel => {
            fs.writeFileSync(path.join(bin, "qs"), `#!/bin/bash\nR="$DOT_INSTALLER_RUN"\ntouch "$R/ready"; printf "${sel}\\n@lang en\\n@end\\n" > "$R/select"; [ ${sel} = cancel ] || cat "$R/events" > /dev/null\n`, { mode: 0o755 });
            return spawnSync("bash", [path.join(root, "install.sh"), "--dry-run"], { encoding: "utf8", timeout: 20000,
                env: { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: d, XDG_RUNTIME_DIR: run, WAYLAND_DISPLAY: "fake", DOT_LANG: "vi", DOT_MODULES: m, DOT_LOGS: path.join(d, "logs") } });
        };
        const r = go("base");
        assert.equal(r.status, 0, r.stdout + r.stderr);
        assert.match(r.stdout, /^Installed\.$/m);
        assert.match(fs.readFileSync(path.join(d, "logs/install-events-latest.log"), "utf8"), /@module base start 1 1 Base/);
        assert.match(go("cancel").stdout, /^Cancelled\.$/m);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("the installer's colours are the shell's default dark palette (installer/Ui.qml)", { skip: !fs.existsSync(path.join(root, "../hoangducdt-sell/lib/palette.js")) && "shell repo not next to this one" }, () => {
    const d = require(path.join(root, "../hoangducdt-sell/lib/palette.js")).DEFAULT_DARK;
    const ui = fs.readFileSync(path.join(root, "installer/Ui.qml"), "utf8");
    const get = k => (ui.match(new RegExp("property color " + k + ': "(#[0-9a-f]{6})"')) || [])[1];
    for (const [k, role] of [["surface", "m3surface"], ["container", "m3surfaceContainer"], ["containerHigh", "m3surfaceContainerHigh"], ["containerHighest", "m3surfaceContainerHighest"],
                              ["fg", "m3onSurface"], ["fgDim", "m3onSurfaceVariant"], ["outline", "m3outline"], ["outlineVariant", "m3outlineVariant"],
                              ["primary", "m3primary"], ["fgPrimary", "m3onPrimary"], ["primaryContainer", "m3primaryContainer"], ["tertiary", "m3tertiary"], ["error", "m3error"]])
        assert.equal(get(k), d[role], k);
});

test("tui: an option with '# when:' is asked only when its condition holds", () => {
    const d = fs.mkdtempSync(path.join(os.tmpdir(), "hd-when-"));
    try {
        const m = path.join(d, "modules"); fs.mkdirSync(m);
        fs.writeFileSync(path.join(m, "10-base.sh"), "# title: B\n# desc: d\n# default: on\n# group: G\n# required: yes\n# option: OPT_P | choice:a,custom | a | Provider\n# option: OPT_X | text | | Typed\n# when: OPT_X | OPT_P=custom\nmain() { echo \"P=$OPT_P X=$OPT_X\"; }\n");
        const run = input => spawnSync("bash", [path.join(root, "lib/tui.sh"), "--run", "base", "--dry-run"], { encoding: "utf8", input,
            env: { ...process.env, PATH: "/usr/bin:/bin", DOT_LANG: "en", TERM: "xterm", HOME: d, DOT_MODULES: m, DOT_LOGS: path.join(d, "logs") } }).stdout;
        // (then the system changes, and "Install? [y/N]": 4.26)
        let out = run("\ny\n");
        assert.match(out, /Changes to the system:/);
        assert.doesNotMatch(out, /Typed\S* \[/);
        assert.match(out, /P=a X=/);
        out = run("custom\n8.8.8.8\ny\n");
        assert.match(out, /Typed\S* \[/);
        assert.match(out, /P=custom X=8\.8\.8\.8/);
    } finally { fs.rmSync(d, { recursive: true, force: true }); }
});

test("install.sh --help follows --lang (R4#21)", () => {
    for (const [lang, re] of [["en", /graphical interface/], ["zh", /图形界面/], ["vi", /giao diện đồ hoạ/]]) {
        const r = spawnSync("bash", [path.join(root, "install.sh"), "--lang", lang, "--help"], { encoding: "utf8", env: { ...process.env, TERM: "xterm" } });
        assert.equal(r.status, 0, r.stderr);
        assert.match(r.stdout, re, lang);
        assert.match(r.stdout, /--restore/);
        assert.match(r.stdout, /\.local\/state\/hoangducdt-dot\/logs\/install-latest\.log/);
        if (lang !== "vi") assert.doesNotMatch(r.stdout.replace(/Hoàng Đức/g, ""), /[ạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹđ]/i, lang + ": " + r.stdout);
    }
});
