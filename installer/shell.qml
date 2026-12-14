import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "drives.js" as Drv
import "events.js" as Ev

// Graphical installer (install.sh starts it in cage): a wizard — one step per module group (turn
// parts on/off and set their options there), a summary, then everything installs in one run.
// With install.sh: the choice goes to $DOT_INSTALLER_RUN/select, progress comes back on
// $DOT_INSTALLER_RUN/events (install.sh runs engine/run.sh from its TTY, where sudo works).
// Started alone (no DOT_INSTALLER_RUN): a demo that runs the engine with --dry-run.
ShellRoot {
    id: app

    readonly property string dot: Quickshell.env("DOT") || Quickshell.shellDir + "/.."
    readonly property string runDir: Quickshell.env("DOT_INSTALLER_RUN") || ""
    readonly property bool demo: runDir === ""
    // under cage (install.sh sets it): one window over every monitor
    readonly property bool spread: (Quickshell.env("DOT_INSTALLER_CAGE") || "") !== ""
    readonly property bool dry: demo || (Quickshell.env("DOT_INSTALLER_DRY") || "") !== ""

    property string page: "wizard"            // wizard | install | done
    // the finished screen kept as a picture beside the logs (5.7 C9): what was installed, what failed
    onPageChanged: if (page === "done" && !demo) doneShot.start()
    property int step: 0                      // wizard step: 0…groups.length-1 = a group, groups.length = summary
    readonly property bool onSummary: step >= groups.length
    property var opts: []                     // [{ module, key, kind, def, label }] (engine --options)
    property var values: ({})                 // key → value picked on the options page
    property var detect: ({ drives: [], ifaces: [], gpu: "" })   // engine --detect
    property var pkgLists: ({})               // group → [names] (packages/<group>.txt)
    property var browseMounts: ({})           // uuid → read-only browse mount (install.sh, $RUN/drives.list)
    // where each data drive will be mounted: the "Ổ dữ liệu" choice ("auto" → /mnt/<label>, as
    // modules/72-drives.sh makes it: Windows partitions left out) — only when the drives module will
    // run: otherwise those places never get mounted, and folders there are refused (pathIssue)
    readonly property var futureMounts: {
        const v = String(values["DRIVES"] ?? "auto"), m = {};
        if (!selected().some(x => x.id === "drives")) return m;
        if (v === "auto") return Drv.autoMounts(detect.drives);
        for (const p of v.split(";")) { const i = p.indexOf("="); if (i > 0) m[p.slice(0, i)] = p.slice(i + 1); }
        return m;
    }
    // a drive moved to another mount point: the folders picked on it follow
    property var lastMounts: ({})
    onFutureMountsChanged: {
        const n = Drv.remap(values, opts, lastMounts, futureMounts);
        lastMounts = futureMounts;
        if (n) values = n;
    }
    // what is wrong with a folder value ("" = fine), in words
    function pathProblem(p: string): string {
        const i = Drv.pathIssue(p, detect.drives, futureMounts, runDir);
        return i === "temp" ? I18n.tr("%1 là chỗ xem tạm của bộ cài — chọn lại thư mục trên ổ").arg(p)
             : i === "unmounted" ? I18n.tr("%1 nằm trên ổ chưa được chọn gắn (bước Ổ dữ liệu) — tick ổ đó hoặc chọn thư mục khác").arg(p)
             : i === "relative" ? I18n.tr("%1 không phải đường dẫn tuyệt đối (bắt đầu bằng /)").arg(p) : "";
    }
    // every folder problem of the options that will be used: [{ label, text }] — the install waits for none
    function problems(): var {
        const out = [];
        for (const o of chosenOpts()) {
            if ((o.kind !== "dir" && o.kind !== "dirs") || !shown(o)) continue;
            const v = String(values[o.key] ?? o.def);
            for (const p of o.kind === "dirs" ? Drv.splitDirs(v) : [v]) { const t = pathProblem(p); if (t) out.push({ label: o.label, text: t }); }
        }
        return out;
    }
    // "OTHER=value" / "OTHER!=value" ("# when:" in the module): the option is shown only then
    // (several conditions joined by "&": all of them)
    function shown(o: var): bool {
        return String(o.when || "").split("&").every(c => {
            const m = /^([A-Z0-9_]+)(!?=)(.*)$/.exec(c);
            if (!m) return true;
            const other = opts.find(x => x.key === m[1]);
            const v = String(values[m[1]] ?? other?.def ?? "");
            return m[2] === "=" ? v === m[3] : v !== m[3];
        });
    }
    // options of the modules that will run
    function chosenOpts(): var { const ids = selected().map(m => m.id); return opts.filter(o => ids.indexOf(o.module) >= 0); }
    function next(): void { if (step < groups.length) step++; }
    function back(): void { if (step > 0) step--; }
    function optText(o: var): string {   // a picked value, as the summary shows it
        const v = String(values[o.key] ?? o.def);
        if (o.kind === "drives") return v === "auto" ? I18n.tr("mọi ổ dữ liệu → /mnt/<nhãn>") : v === "" ? I18n.tr("không gắn ổ nào") : v.split(";").map(p => p.split("=")[1]).join(", ");
        if (o.kind === "dirs") return Drv.splitDirs(v).join(", ") || I18n.tr("không");
        if (o.kind.indexOf("packages:") === 0) return v === "all" ? I18n.tr("tất cả") : v === "" ? I18n.tr("không cài gì") : I18n.tr("%1 phần mềm").arg(v.split(" ").length);
        if (o.kind.indexOf("multi:") === 0) return v.split(",").filter(x => x && x !== "auto").join(", ") || I18n.tr("không");
        if (o.kind.indexOf("choice:") === 0) return ({ auto: I18n.tr("Tự động"), none: I18n.tr("Không cài"), yes: I18n.tr("Bật"), no: I18n.tr("Tắt"), opportunistic: I18n.tr("Khi máy chủ DNS hỗ trợ") })[v] ?? v;
        return v === "" ? I18n.tr("Tự động / mặc định") : v;
    }
    property var modules: []                  // [{ id, title, desc, on, group, required, detail, warn }]
    // each step's icon (by the first module of its group)
    function groupIcon(g: string): string { return ({ base: "computer", apps: "apps", network: "tune", ollama: "smart_toy" })[modules.find(m => m.group === g)?.id] ?? "checklist"; }
    property var groups: []
    property var status: ({})                 // id → pending | running | ok | fail
    property var times: ({})                  // id → seconds the part took (5.7 C7: "@module … ok 0 <s>")
    property int current: 0
    property int total: 0
    property string currentTitle: ""
    property real sub: 0
    property string subText: ""
    property string statusText: ""           // a progress line updated in place (git, curl…: "@status")
    property double moduleStart: 0            // when the current part started (ms)
    property double now: 0
    Timer { running: app.page === "install"; interval: 1000; repeat: true; triggeredOnStart: true; onTriggered: app.now = Date.now() }
    function elapsed(): string {
        const s = Math.max(0, Math.floor((now - moduleStart) / 1000));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    property string logPath: ""
    property bool success: false
    property string failed: ""
    // the failed module ids as their titles ("?" = the install stopped without a result)
    function titlesOf(ids: var): string { return ids.map(id => modules.find(m => m.id === id)?.title ?? id).join(", "); }
    function failedTitles(): string {
        if (failed === "?") return I18n.tr("cài đặt dừng giữa chừng (xem log)");
        return titlesOf(failed.split(/[ ,]+/).filter(x => x));
    }
    property bool showLog: true
    ListModel { id: logLines }

    function addLog(t: string): void {
        logLines.append({ t: t });
        if (logLines.count > 800) logLines.remove(0, logLines.count - 800);
    }
    function selected(): var { return modules.filter(m => m.on || m.required); }
    function toggle(id: string): void { modules = modules.map(m => m.id === id && !m.required ? Object.assign({}, m, { on: !m.on }) : m); }
    // "Thử lại phần lỗi": the failed parts again (install.sh waits for another choice after a run)
    function retry(): void {
        // the failed parts and those that never ran (a failed required part stops the run)
        const ids = failed.split(/[ ,]+/).filter(x => x && x !== "?")
            .concat(Object.keys(status).filter(id => status[id] === "pending" || status[id] === "running"))
            .filter((x, i, a) => a.indexOf(x) === i);
        if (!ids.length) return;
        logLines.clear(); success = false; failed = ""; current = 0; sub = 0; subText = ""; statusText = "";
        start(ids);
    }
    // Install: the folders usable, and (review on) every AUR package approved or refused
    readonly property bool canInstall: problems().length === 0 && aurReview.ready
    function start(only: var): void {
        if (!only && !canInstall) { if (demo) console.info("install: held back (folders or AUR review)"); return; }
        if (demo) console.info("install: started");
        const ids = only ?? selected().map(m => m.id);
        const st = only ? Object.assign({}, status) : {};   // (a retry keeps the parts already done)
        const tm = only ? Object.assign({}, times) : {};
        for (const id of ids) { st[id] = "pending"; delete tm[id]; }
        status = st; times = tm;
        total = ids.length;
        page = "install";
        // picked option values (one KEY=VALUE per line; newlines dropped)
        const sets = chosenOpts().map(o => o.key + "=" + String(values[o.key] ?? o.def).replace(/[\r\n]/g, " "));
        if (demo) {
            const args = ["bash", dot + "/engine/run.sh", "--run", ids.join(",")];
            for (const kv of sets) args.push("--set", kv);
            engine.command = args.concat(["--dry-run"]); engine.environment = { DOT_LANG: I18n.lang }; engine.running = true;
        } else {
            writer.command = ["sh", "-c", 'f="$1"; shift; printf "%s\\n" "$@" "@end" > "$f"', "sh", runDir + "/select", ids.join(","), "@lang " + I18n.lang].concat(sets);
            writer.running = true; events.running = true;
        }
    }
    function cancel(): void {
        if (demo) Qt.quit();
        else { writer.command = ["sh", "-c", 'printf "cancel\\n@lang %s\\n@end\\n" "$2" > "$1"', "sh", runDir + "/select", I18n.lang]; writer.running = true; quitSoon.start(); }
    }
    // one line of the engine (installer/events.js: terminal codes a program left before it are dropped)
    function onLine(line: string): void {
        const e = Ev.parse(line);
        if (e.kind === "log") { logPath = e.path; return; }
        if (e.kind === "module") {
            if (e.what === "start") {
                // (a part still "running" has ended: never left spinning — @done corrects it if it failed)
                status = Ev.started(status, e.id);
                current = parseInt(e.args[0]); total = parseInt(e.args[1]); currentTitle = e.args.slice(2).join(" ");
                sub = 0; subText = ""; statusText = ""; moduleStart = Date.now(); now = moduleStart;
            } else {
                const st = Object.assign({}, status);
                st[e.id] = e.what === "ok" ? "ok" : e.what === "warn" ? "warn" : "fail";   // warn: a part left out
                status = st;
                const sec = Ev.seconds(e);
                if (sec >= 0) { const tm = Object.assign({}, times); tm[e.id] = sec; times = tm; }
            }
            return;
        }
        if (e.kind === "status") { statusText = e.text; return; }
        if (e.kind === "progress") { sub = e.a / Math.max(1, e.b); subText = e.text; return; }
        if (e.kind === "done") { success = e.ok; failed = e.failed; status = Ev.finish(status, e.ok, e.failed); statusText = ""; page = "done"; return; }
        statusText = "";
        addLog(e.text);
    }

    // what the install will change on the system (4.26): lib/plan.sh with the parts and options picked,
    // made again each time the summary is shown (a dry run — nothing changes); "" while it runs
    property string planText: ""
    onOnSummaryChanged: if (onSummary && page === "wizard") makePlan()
    function makePlan(): void {
        planText = "";
        const args = ["bash", dot + "/lib/plan.sh", selected().map(m => m.id).join(",")];
        for (const o of chosenOpts()) args.push("--set", o.key + "=" + String(values[o.key] ?? o.def).replace(/[\r\n]/g, " "));
        planner.running = false; planner.command = args; planner.running = true;
    }
    Process {
        id: planner
        environment: ({ DOT_LANG: I18n.lang })
        stdout: StdioCollector { onStreamFinished: app.planText = text.trim() || "-" }
    }
    Process {
        id: lister
        // asked again while still listing (the language changed): run once more after (audit 4 R1#L1)
        property bool again: false
        onRunningChanged: if (!running && again) { again = false; running = true; }
        running: true
        command: ["bash", app.dot + "/engine/run.sh", "--list"]
        environment: ({ DOT_LANG: I18n.lang })
        stdout: StdioCollector {
            onStreamFinished: {
                // (listed again after a language change: what the user turned on/off stays)
                const was = {};
                for (const m of app.modules) was[m.id] = m.on;
                const mods = text.split("\n").filter(l => l).map(l => { const f = l.split("\t"); return { id: f[0], title: f[1], desc: f[2], on: was[f[0]] ?? f[3] === "on", group: f[4], required: f[5] === "yes", detail: f[6] ?? "", warn: f[7] ?? "" }; });
                const first = app.modules.length === 0;
                app.modules = mods;
                if (app.demo) console.info("listed:", mods.map(m => m.title)[0], "· ui:", I18n.lang);   // (checks)
                if (!first) return;
                app.groups = mods.map(m => m.group).filter((g, i, a) => a.indexOf(g) === i);
                if (app.demo && Quickshell.env("DOT_INSTALLER_AUTOSTART")) autoStart.start();   // (tests: no clicks)
                if (app.demo && Quickshell.env("DOT_INSTALLER_STEP")) app.step = parseInt(Quickshell.env("DOT_INSTALLER_STEP"));
                if (app.demo && Quickshell.env("DOT_INSTALLER_ON")) for (const id of Quickshell.env("DOT_INSTALLER_ON").split(",")) if (!app.modules.find(m => m.id === id)?.on) app.toggle(id);   // (screenshots)
            }
        }
    }
    Process {
        id: optLister
        // asked again while still listing (the language changed): run once more after (audit 4 R1#L1)
        property bool again: false
        onRunningChanged: if (!running && again) { again = false; running = true; }
        running: true
        command: ["bash", app.dot + "/engine/run.sh", "--options"]
        environment: ({ DOT_LANG: I18n.lang })
        stdout: StdioCollector {
            onStreamFinished: {
                const o = text.split("\n").filter(l => l).map(l => { const f = l.split("\t"); return { module: f[0], key: f[1], kind: f[2], def: f[3] ?? "", label: f[4] ?? f[1], when: f[5] ?? "", hint: f[6] ?? "" }; });
                const first = app.opts.length === 0;
                app.opts = o;
                if (!first) return;                 // (a language change: only the labels are new)
                const v = {};
                for (const x of o) v[x.key] = x.def;
                // (screenshots: values set beforehand, "KEY=value;KEY=value")
                if (app.demo) for (const kv of (Quickshell.env("DOT_INSTALLER_SET") || "").split(";")) { const i = kv.indexOf("="); if (i > 0) v[kv.slice(0, i)] = kv.slice(i + 1); }
                app.values = v;
                const groups = o.filter(x => x.kind.indexOf("packages:") === 0).map(x => x.kind.slice(9));
                if (groups.length) { pkgReader.command = ["sh", "-c", 'for g; do sed -e "s/#.*//" "$0/packages/$g.txt" | awk -v g="$g" \'NF{print g "\\t" $1}\'; done', app.dot].concat(groups); pkgReader.running = true; }
            }
        }
    }
    // another language: the module titles, descriptions and option labels again, in it
    Connections {
        target: I18n
        function onLangChanged(): void {
            for (const p of [lister, optLister]) { if (p.running) p.again = true; else p.running = true; }
        }
    }
    Process {
        id: pkgReader
        stdout: StdioCollector {
            onStreamFinished: {
                const m = {};
                for (const l of text.split("\n")) { const f = l.split("\t"); if (f.length === 2) (m[f[0]] = m[f[0]] || []).push(f[1]); }
                app.pkgLists = m;
            }
        }
    }
    Process {
        running: true
        command: ["bash", app.dot + "/engine/run.sh", "--detect"]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = { drives: [], ifaces: [], gpu: "" };
                for (const l of text.split("\n")) {
                    const f = l.split("\t");
                    if (f[0] === "drive") d.drives.push({ uuid: f[1], label: f[2], fstype: f[3], size: f[4], dev: f[5], mount: f[6] ?? "" });
                    else if (f[0] === "iface") d.ifaces.push(f[1]);
                    else if (f[0] === "gpu") d.gpu = d.gpu ? d.gpu + "+" + f[1] : f[1];   // one line per maker
                }
                // (install.sh's read-only browse mounts are not where the drives live)
                d.drives = Drv.unbrowse(d.drives, app.runDir);
                app.detect = d;
            }
        }
    }
    Process {
        running: !app.demo
        command: ["cat", app.runDir + "/drives.list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = {};
                for (const l of text.split("\n")) { const f = l.split("\t"); if (f.length === 2) m[f[0]] = f[1]; }
                app.browseMounts = m;
            }
        }
    }
    // tell install.sh the window is up (else it falls back to the text installer)
    Process { running: !app.demo; command: ["touch", app.runDir + "/ready"] }
    Process { id: writer }
    Process {
        id: events
        command: ["cat", app.runDir + "/events"]
        stdout: SplitParser { onRead: l => app.onLine(l) }
        // the stream ended without "@done" (the engine was killed…): say so, don't wait forever
        onExited: if (app.page === "install") { app.success = false; app.failed = app.failed || "?"; app.status = Ev.finish(app.status, false, "?"); app.page = "done"; }
    }
    Process {
        id: engine
        stdout: SplitParser { onRead: l => app.onLine(l) }
    }
    Process { id: reboot; command: ["systemctl", "reboot"] }
    Timer { id: doneShot; interval: 900; onTriggered: shot.running = true }
    Process {
        id: shot
        command: ["sh", "-c", 'command -v grim >/dev/null || exit 0; d="${DOT_LOGS:-${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/logs}"; p=installer; [ -n "${DOT_INSTALLER_DRY:-}" ] && p=dry-run; mkdir -p "$d" && grim "$d/$p-done-$(date +%Y%m%d-%H%M%S).png" && chmod 600 "$d/$p"-done-*.png']
    }
    Timer { id: autoStart; interval: 2500; onTriggered: app.start(null) }
    // (screenshots: a language change while the first listing still runs)
    Timer { running: app.demo && Quickshell.env("DOT_INSTALLER_RELANG") !== null; interval: 1000; onTriggered: I18n.lang = Quickshell.env("DOT_INSTALLER_RELANG") }
    Timer { id: quitSoon; interval: 300; onTriggered: Qt.quit() }

    FloatingWindow {
        id: win
        title: I18n.tr("Hoàng Đức — cài hệ thống")
        color: app.spread ? "#000000" : Ui.surface
        implicitWidth: 1280
        implicitHeight: 820

        // Under cage the window spans every monitor (cage -m extend): the installer sits on one
        // of them; drag its header (or use the arrows) to move it to another, it snaps there.
        readonly property var scr: Quickshell.screens.map(s => ({ x: s.x, y: s.y, w: s.width, h: s.height, name: s.name }))
        readonly property real ox: scr.length ? Math.min.apply(null, scr.map(s => s.x)) : 0
        readonly property real oy: scr.length ? Math.min.apply(null, scr.map(s => s.y)) : 0
        property int at: 0                                   // the monitor the installer is on
        readonly property var home: app.spread && scr[at] ? { x: scr[at].x - ox, y: scr[at].y - oy, w: scr[at].w, h: scr[at].h } : { x: 0, y: 0, w: width, h: height }
        function moveTo(i: int): void { at = (i + scr.length) % scr.length; frame.x = home.x; frame.y = home.y; }
        function dropAt(cx: real, cy: real): void {
            for (let i = 0; i < scr.length; i++) {
                const r = scr[i];
                if (cx >= r.x - ox && cx < r.x - ox + r.w && cy >= r.y - oy && cy < r.y - oy + r.h) { moveTo(i); return; }
            }
            moveTo(at);
        }

        Rectangle {
            id: frame
            x: win.home.x; y: win.home.y
            width: win.home.w; height: win.home.h
            color: Ui.surface
            Behavior on x { enabled: !dragH.active; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on y { enabled: !dragH.active; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 32
            spacing: 22

            // ── header: name + steps (drag it to move to another monitor) ──
            // (it never sets the window's minimum width: the title elides, steps other than the
            // current one are icons only — below 820 px that one too, below 700 px only it is shown:
            // narrow screens keep the title and the Next/Install buttons visible)
            RowLayout {
                Layout.fillWidth: true
                spacing: 16
                DragHandler {
                    id: dragH
                    enabled: app.spread && win.scr.length > 1
                    target: frame
                    cursorShape: active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onActiveChanged: if (!active) win.dropAt(frame.x + frame.width / 2, frame.y + frame.height / 2)
                }
                Rectangle {
                    implicitWidth: 52; implicitHeight: 52; radius: 16
                    color: Ui.primaryContainer
                    Icon { anchors.centerIn: parent; icon: "deployed_code"; fill: 1; font.pixelSize: 28; color: Ui.primary }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 40
                    spacing: 2
                    Text { textFormat: Text.PlainText; Layout.fillWidth: true; elide: Text.ElideRight; text: I18n.tr("Hoàng Đức"); font.family: Ui.font; font.pixelSize: 24; font.weight: Font.Bold; color: Ui.fg }
                    Text { textFormat: Text.PlainText; Layout.fillWidth: true; elide: Text.ElideRight; text: I18n.tr("Cài hệ thống — niri + shell Hoàng Đức Sell") + (app.dry ? "   ·   " + I18n.tr("chạy thử, không thay đổi gì") : ""); font.family: Ui.font; font.pixelSize: 13; color: Ui.fgDim }
                }
                // which monitor (several under cage): arrows move the installer
                RowLayout {
                    visible: app.spread && win.scr.length > 1
                    spacing: 4
                    Btn { text: ""; icon: "arrow_back"; onClicked: win.moveTo(win.at - 1) }
                    Text { textFormat: Text.PlainText; text: I18n.tr("Màn %1/%2").arg(win.at + 1).arg(win.scr.length); font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim }
                    Btn { text: ""; icon: "arrow_forward"; onClicked: win.moveTo(win.at + 1) }
                }
                Repeater {
                    // one pill per wizard step, then install / done
                    model: app.groups.map(g => ({ t: I18n.tr(g), i: app.groupIcon(g) })).concat([{ t: I18n.tr("Tóm tắt"), i: "fact_check" }, { t: I18n.tr("Cài"), i: "downloading" }, { t: I18n.tr("Xong"), i: "task_alt" }])
                    Rectangle {
                        required property var modelData
                        required property int index
                        readonly property int at: app.page === "wizard" ? app.step : app.page === "install" ? app.groups.length + 1 : app.groups.length + 2
                        // (a very narrow window: the current step only — the footer says "Step n/m")
                        visible: index === at || frame.width >= 700
                        implicitWidth: index === at ? stepRow.implicitWidth + 28 : 38; implicitHeight: 38; radius: 19
                        color: index === at ? Ui.primary : index < at ? Ui.primaryContainer : Ui.containerHigh
                        RowLayout {
                            id: stepRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { icon: modelData.i; fill: 1; font.pixelSize: 18; color: index === at ? Ui.fgPrimary : Ui.fg }
                            // (a narrow window: the current step an icon too, the title keeps the room — audit 5 R4#12)
                            Text { textFormat: Text.PlainText; visible: index === at && frame.width >= 820; text: modelData.t; font.family: Ui.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: index === at ? Ui.fgPrimary : Ui.fg }
                        }
                    }
                }
            }

            // ── wizard: the current group's parts, each with its options when on ──
            Flickable {
                visible: app.page === "wizard" && !app.onSummary
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: stepCol.implicitHeight
                clip: true
                ColumnLayout {
                    id: stepCol
                    width: parent.width
                    spacing: 14
                    // the first step: the language (the whole installer, and the engine's titles, follow it)
                    ColumnLayout {
                        visible: app.step === 0
                        Layout.fillWidth: true
                        Layout.bottomMargin: 6
                        spacing: 8
                        Text { textFormat: Text.PlainText; text: I18n.heading; font.family: Ui.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Ui.fgDim }
                        Row {
                            spacing: 10
                            Repeater {
                                model: I18n.langs
                                Rectangle {
                                    id: lc
                                    required property var modelData
                                    readonly property bool on: I18n.lang === modelData.id
                                    width: 168; height: 64; radius: 16
                                    color: on ? Qt.tint(Ui.container, Qt.alpha(Ui.primary, 0.14)) : Ui.container
                                    border.width: on ? 2 : 1
                                    border.color: on ? Ui.primary : Ui.outlineVariant
                                    Column {
                                        anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter
                                        spacing: 2
                                        Text { textFormat: Text.PlainText; text: lc.modelData.sample; font.family: Ui.font; font.pixelSize: 18; font.weight: Font.Bold; color: lc.on ? Ui.primary : Ui.fg }
                                        Text { textFormat: Text.PlainText; text: lc.modelData.label; font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim }
                                    }
                                    Icon { visible: lc.on; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8; icon: "check_circle"; fill: 1; font.pixelSize: 18; color: Ui.primary }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: I18n.lang = lc.modelData.id }
                                }
                            }
                        }
                    }
                    Text { textFormat: Text.PlainText; text: I18n.tr(app.groups[app.step] ?? ""); font.family: Ui.font; font.pixelSize: 20; font.weight: Font.Bold; color: Ui.primary }
                    Text { textFormat: Text.PlainText;
                        visible: app.modules.some(m => m.id === "gpu" && m.group === app.groups[app.step])
                        text: I18n.tr("GPU nhận được: ") + (app.detect.gpu ? app.detect.gpu.split("+").map(g => ({ nvidia: "NVIDIA", amd: "AMD", intel: "Intel", none: I18n.tr("không rõ") })[g] ?? g).join(" + ") : "…")
                        font.family: Ui.font; font.pixelSize: 13; color: Ui.fgDim
                    }
                    Repeater {
                        model: app.modules.filter(m => m.group === app.groups[app.step])
                        ColumnLayout {
                            id: part
                            required property var modelData
                            readonly property bool on: modelData.on || modelData.required
                            readonly property var myOpts: app.opts.filter(o => o.module === modelData.id)
                            Layout.fillWidth: true
                            spacing: 0
                            ModuleCard {
                                Layout.fillWidth: true
                                title: part.modelData.title
                                desc: part.modelData.desc
                                detail: part.modelData.detail
                                warn: part.modelData.warn
                                checked: part.on
                                required: part.modelData.required
                                onToggled: app.toggle(part.modelData.id)
                            }
                            // its options, under the card while it is on
                            Rectangle {
                                visible: part.on && part.myOpts.length > 0
                                Layout.fillWidth: true
                                Layout.leftMargin: 24
                                implicitHeight: oc.implicitHeight + 28
                                color: "transparent"
                                Rectangle { width: 2; height: parent.height - 8; y: 4; radius: 1; color: Qt.alpha(Ui.primary, 0.35) }
                                ColumnLayout {
                                    id: oc
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                    anchors.leftMargin: 18; anchors.topMargin: 14
                                    spacing: 14
                                    Repeater {
                                        model: part.on ? part.myOpts : []
                                        OptionField {
                                            required property var modelData
                                            visible: app.shown(modelData)
                                            Layout.fillWidth: true
                                            opt: modelData
                                            value: app.values[modelData.key] ?? modelData.def
                                            backup: modelData.key === "DNS_PROVIDER" ? String(app.values["DNS_FALLBACK"] ?? "") : ""
                                            exclude: modelData.key === "DNS_FALLBACK" ? String(app.values["DNS_PROVIDER"] ?? "") : ""
                                            detect: app.detect
                                            packages: modelData.kind.indexOf("packages:") === 0 ? (app.pkgLists[modelData.kind.slice(9)] ?? []) : []
                                            onChanged: v => { const n = Object.assign({}, app.values); n[modelData.key] = v; app.values = n; }
                                            onBrowse: start => { picker.key = modelData.key; picker.many = modelData.kind === "dirs"; picker.open(start); }
                                            checker: app
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── summary: what will be installed, with the picked values ──
            Flickable {
                visible: app.page === "wizard" && app.onSummary
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: sumCol.implicitHeight
                clip: true
                ColumnLayout {
                    id: sumCol
                    width: parent.width
                    spacing: 10
                    Text { textFormat: Text.PlainText; text: I18n.tr("Tóm tắt — %1 phần sẽ được cài").arg(app.selected().length); font.family: Ui.font; font.pixelSize: 20; font.weight: Font.Bold; color: Ui.primary }
                    // folders that can't be used (a temporary browse place, a drive not mounted): fix first
                    Rectangle {
                        id: probBox
                        readonly property var probs: app.page === "wizard" && app.onSummary ? app.problems() : []
                        visible: probs.length > 0
                        Layout.fillWidth: true
                        implicitHeight: pc.implicitHeight + 24
                        radius: 14
                        color: Qt.alpha(Ui.error, 0.12)
                        border.width: 1
                        border.color: Qt.alpha(Ui.error, 0.5)
                        ColumnLayout {
                            id: pc
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                            anchors.margins: 12
                            spacing: 4
                            RowLayout {
                                Icon { icon: "error"; fill: 1; color: Ui.error; font.pixelSize: 18 }
                                Text { textFormat: Text.PlainText; Layout.fillWidth: true; wrapMode: Text.Wrap; text: I18n.tr("Sửa các thư mục dưới đây trước khi cài (bấm Quay lại):"); font.family: Ui.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: Ui.error }
                            }
                            Repeater {
                                model: probBox.probs
                                Text { textFormat: Text.PlainText;
                                    required property var modelData
                                    Layout.leftMargin: 26
                                    Layout.fillWidth: true
                                    wrapMode: Text.WrapAnywhere
                                    text: modelData.label + ": " + modelData.text
                                    font.family: Ui.font; font.pixelSize: 12; color: Ui.fg
                                }
                            }
                        }
                    }
                    // the AUR packages it would build: read and approved here, not on the TTY (4.29)
                    AurReview {
                        id: aurReview
                        Layout.fillWidth: true
                        dot: app.dot
                        base: (app.runDir || (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/hoangducdt-dot-demo") + "/aur"
                        active: app.page === "wizard" && app.onSummary
                        mods: active ? app.selected().map(m => m.id).join(",") : ""
                        sets: active ? app.chosenOpts().map(o => o.key + "=" + String(app.values[o.key] ?? o.def).replace(/[\r\n]/g, " ")) : []
                        reviewOn: String(app.values["AUR_REVIEW"] ?? app.opts.find(o => o.key === "AUR_REVIEW")?.def ?? "no") === "yes"
                        onReviewChanged: on => { const v = Object.assign({}, app.values); v["AUR_REVIEW"] = on ? "yes" : "no"; app.values = v; }
                    }
                    // the system files, services… the install will change (lib/plan.sh): read before Install
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: planCol.implicitHeight + 24
                        radius: 14
                        color: Ui.container
                        border.width: 1
                        border.color: Qt.alpha(Ui.primary, 0.4)
                        ColumnLayout {
                            id: planCol
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                            anchors.margins: 12
                            spacing: 4
                            RowLayout {
                                Icon { icon: "rule_settings"; color: Ui.primary; font.pixelSize: 18 }
                                Text { textFormat: Text.PlainText; Layout.fillWidth: true; wrapMode: Text.Wrap; text: I18n.tr("Thay đổi trên hệ thống:"); font.family: Ui.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: Ui.fg }
                            }
                            Text { textFormat: Text.PlainText
                                Layout.leftMargin: 26
                                Layout.fillWidth: true
                                wrapMode: Text.WrapAnywhere
                                text: app.planText === "" ? I18n.tr("Đang lập danh sách…") : app.planText === "-" ? I18n.tr("Không lập được danh sách thay đổi (xem: engine/run.sh --run %1 --dry-run)").arg(app.selected().map(m => m.id).join(",")) : app.planText
                                font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim
                            }
                        }
                    }
                    Repeater {
                        model: app.page === "wizard" && app.onSummary ? app.selected() : []
                        Rectangle {
                            id: sr
                            required property var modelData
                            readonly property var myOpts: app.opts.filter(o => o.module === modelData.id)
                            Layout.fillWidth: true
                            implicitHeight: sc.implicitHeight + 24
                            radius: 14
                            color: Ui.container
                            ColumnLayout {
                                id: sc
                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                anchors.margins: 12
                                spacing: 4
                                RowLayout {
                                    Icon { icon: "check_circle"; fill: 1; color: Ui.ok; font.pixelSize: 18 }
                                    Text { textFormat: Text.PlainText; text: sr.modelData.title; font.family: Ui.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: Ui.fg }
                                    Text { textFormat: Text.PlainText; text: "· " + I18n.tr(sr.modelData.group); font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim }
                                }
                                // its warning again, on the last screen before the install
                                Text { textFormat: Text.PlainText;
                                    visible: (sr.modelData.warn ?? "") !== ""
                                    Layout.leftMargin: 26
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                    text: "⚠ " + (sr.modelData.warn ?? "")
                                    font.family: Ui.font; font.pixelSize: 12; color: Ui.error
                                }
                                Repeater {
                                    model: sr.myOpts.filter(o => app.shown(o))
                                    Text { textFormat: Text.PlainText;
                                        required property var modelData
                                        Layout.leftMargin: 26
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: modelData.label + ": " + app.optText(modelData)
                                        font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── install ──
            ColumnLayout {
                visible: app.page !== "wizard"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 16

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: overall.implicitHeight + 36
                    radius: Ui.radius
                    color: Ui.container
                    ColumnLayout {
                        id: overall
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 10
                        RowLayout {
                            Text { textFormat: Text.PlainText;
                                Layout.fillWidth: true
                                text: app.page === "done" ? (app.success ? app.dry ? I18n.tr("Chạy thử xong — không cài gì") : (Ev.warned(app.status).length ? I18n.tr("Đã cài xong, có phần bỏ qua: ") + app.titlesOf(Ev.warned(app.status)) : I18n.tr("Đã cài xong")) : I18n.tr("Có phần bị lỗi: ") + app.failedTitles()) : I18n.tr("Đang cài: ") + app.currentTitle
                                font.family: Ui.font; font.pixelSize: 17; font.weight: Font.DemiBold
                                color: app.page === "done" && !app.success ? Ui.error : Ui.fg
                            }
                            Text { textFormat: Text.PlainText;
                                readonly property int pct: app.page === "done" ? 100 : Math.round(((app.current - 1) + app.sub) / Math.max(1, app.total) * 100)
                                text: Math.max(0, pct) + "%"; font.family: Ui.font; font.pixelSize: 17; font.weight: Font.Bold; color: Ui.primary
                            }
                        }
                        Meter {
                            Layout.fillWidth: true
                            implicitHeight: 12
                            value: app.page === "done" ? 1 : ((app.current - 1) + app.sub) / Math.max(1, app.total)
                            tint: app.page === "done" && !app.success ? Ui.error : Ui.primary
                        }
                        RowLayout {
                            visible: app.page === "install"
                            Layout.fillWidth: true
                            spacing: 10
                            Meter { visible: app.subText !== ""; implicitWidth: 180; implicitHeight: 6; value: app.sub; tint: Ui.tertiary }
                            Text { textFormat: Text.PlainText; visible: app.subText !== ""; text: app.subText; font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim }
                            // a line a program updates in place (download / clone progress): the part is alive
                            Text { textFormat: Text.PlainText; Layout.fillWidth: true; text: app.statusText; elide: Text.ElideMiddle; font.family: Ui.font; font.pixelSize: 12; color: Ui.tertiary }
                            // how long the current part has been running (a big download takes a while)
                            Text { textFormat: Text.PlainText; visible: app.moduleStart > 0; text: I18n.tr("đã chạy %1").arg(app.elapsed()); font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 16
                    // modules and their state
                    Rectangle {
                        Layout.preferredWidth: 380
                        Layout.fillHeight: true
                        radius: Ui.radius
                        color: Ui.container
                        ListView {
                            anchors.fill: parent
                            anchors.margins: 12
                            clip: true
                            spacing: 4
                            model: app.selected()
                            delegate: RowLayout {
                                required property var modelData
                                readonly property string st: app.status[modelData.id] ?? "pending"
                                width: ListView.view.width
                                spacing: 10
                                height: 34
                                Icon {
                                    icon: st === "ok" ? "check_circle" : st === "warn" ? "warning" : st === "fail" ? "error" : st === "running" ? "progress_activity" : "radio_button_unchecked"
                                    fill: st === "ok" || st === "warn" || st === "fail" ? 1 : 0
                                    color: st === "ok" ? Ui.ok : st === "warn" ? Ui.tertiary : st === "fail" ? Ui.error : st === "running" ? Ui.primary : Ui.outline
                                    // spins while running; upright once done (an animation stopped on `rotation`
                                    // itself left each finished icon tilted where it stopped)
                                    property real spin: 0
                                    NumberAnimation on spin { running: st === "running"; from: 0; to: 360; duration: 1000; loops: Animation.Infinite }
                                    rotation: st === "running" ? spin : 0
                                }
                                Text { textFormat: Text.PlainText;
                                    Layout.fillWidth: true
                                    text: modelData.title; elide: Text.ElideRight
                                    font.family: Ui.font; font.pixelSize: 13; font.weight: st === "running" ? Font.Bold : Font.Normal
                                    color: st === "pending" ? Ui.fgDim : Ui.fg
                                }
                                // how long it took, once done (5.7 C7)
                                Text { textFormat: Text.PlainText
                                    readonly property string d: Ev.duration(app.times[modelData.id])
                                    visible: d !== ""; text: d
                                    font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim
                                }
                            }
                        }
                    }
                    // log
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Ui.radius
                        color: "#0c0e12"
                        border.width: 1
                        border.color: Ui.outlineVariant
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6
                            RowLayout {
                                Icon { icon: "terminal"; font.pixelSize: 18; color: Ui.outline }
                                Text { textFormat: Text.PlainText; Layout.fillWidth: true; text: I18n.tr("Nhật ký") + (app.logPath ? "  ·  " + app.logPath : ""); elide: Text.ElideMiddle; font.family: Ui.font; font.pixelSize: 12; color: Ui.outline }
                            }
                            ListView {
                                id: logView
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                model: logLines
                                // follow the newest line unless the user scrolled up to read; the jump
                                // waits for the layout (wrapped lines change the height after the append)
                                property bool follow: true
                                onContentHeightChanged: if (follow) logTail.restart()
                                onHeightChanged: if (follow) logTail.restart()
                                onMovementEnded: follow = atYEnd
                                onFlickEnded: follow = atYEnd
                                Timer { id: logTail; interval: 30; onTriggered: if (logView.follow) logView.positionViewAtEnd() }
                                Connections { target: logLines; function onCountChanged(): void { if (logView.follow) logTail.restart(); } }
                                // back to the newest line
                                Btn {
                                    visible: !logView.follow
                                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 6
                                    compact: true; text: I18n.tr("Mới nhất"); icon: "arrow_downward"
                                    onClicked: { logView.follow = true; logView.positionViewAtEnd(); }
                                }
                                delegate: Text { textFormat: Text.PlainText;
                                    required property string t
                                    width: ListView.view.width
                                    text: t
                                    wrapMode: Text.WrapAnywhere
                                    font.family: Ui.font; font.pixelSize: 11
                                    color: t.startsWith("==>") ? Ui.primary : t.startsWith("!!") ? Ui.error : t.startsWith("[dry-run]") ? Ui.tertiary : Ui.fgDim
                                }
                            }
                        }
                    }
                }
            }

            // ── footer ──
            RowLayout {
                spacing: 12
                // (a narrow window: two lines at most, then elided — never drawn over the buttons, audit 5 R4#12)
                Text { textFormat: Text.PlainText;
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                    text: app.page === "wizard" ? (app.onSummary ? (!aurReview.ready ? (aurReview.busy ? I18n.tr("Đang tìm và tải các gói AUR cần duyệt — chờ xong mới cài được")
                                                                                                                  : I18n.tr("Còn %1 gói AUR chưa duyệt — bấm Đọc để duyệt, hoặc bỏ qua, rồi mới cài được").arg(aurReview.undecided.length))
                                                                          : app.dry ? I18n.tr("Bấm Cài đặt để chạy thử tất cả một lượt — không thay đổi gì trên máy")
                                                                          : I18n.tr("Bấm Cài đặt để cài tất cả một lượt — mật khẩu đã được nhập lúc đầu"))
                                                                : I18n.tr("Bước %1/%2  ·  phần có ổ khoá luôn được cài  ·  giá trị điền sẵn theo máy này").arg(app.step + 1).arg(app.groups.length + 1))
                        : app.page === "install" ? I18n.tr("Đừng tắt máy trong lúc cài. Nhật ký được giữ lại kể cả khi có lỗi.")
                        : (app.success ? (app.dry ? I18n.tr("Không có gì thay đổi trên máy. Bỏ --dry-run để cài thật.") : I18n.tr("Khởi động lại để vào hệ thống mới.")) : I18n.tr("Xem nhật ký để biết lỗi, rồi bấm Thử lại phần lỗi."))
                    font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim
                }
                Btn { visible: app.page === "wizard"; text: I18n.tr("Huỷ"); icon: "close"; onClicked: app.cancel() }
                Btn { visible: app.page === "wizard" && app.step > 0; text: I18n.tr("Quay lại"); icon: "arrow_back"; onClicked: app.back() }
                Btn { visible: app.page === "wizard" && !app.onSummary; text: I18n.tr("Tiếp"); icon: "arrow_forward"; filled: true; enabled: app.modules.length > 0; onClicked: app.next() }
                Btn { visible: app.page === "wizard" && app.onSummary; enabled: app.canInstall; text: I18n.tr("Cài đặt"); icon: "download"; filled: true; onClicked: app.start(null) }
                Btn { visible: app.page === "done"; text: I18n.tr("Đóng"); icon: "close"; onClicked: Qt.quit() }
                Btn { visible: app.page === "done" && !app.success; text: I18n.tr("Thử lại phần lỗi"); icon: "refresh"; filled: true; onClicked: app.retry() }
                Btn { visible: app.page === "done" && app.success && !app.dry; text: I18n.tr("Khởi động lại"); icon: "restart_alt"; filled: true; onClicked: reboot.running = true }
            }
        }

            // folder browser for the folder options
            FolderPicker {
                id: picker
                property string key: ""
                property bool many: false            // a list of folders (kind "dirs"): the pick is added to it
                anchors.fill: parent
                home: Quickshell.env("HOME") || ""
                drives: app.detect.drives
                browse: app.browseMounts
                future: app.futureMounts
                checker: app
                onPicked: p => { const n = Object.assign({}, app.values); n[key] = many ? Drv.addDir(n[key] ?? "", p) : p; app.values = n; }
                Component.onCompleted: if (app.demo && Quickshell.env("DOT_INSTALLER_PICK")) open(Quickshell.env("DOT_INSTALLER_PICK"))   // (screenshots)
            }
        }
    }
}
