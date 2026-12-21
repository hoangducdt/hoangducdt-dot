import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "aurreview.js" as Aur

Rectangle {
    id: root
    property string dot: ""
    property string base: ""
    property bool active: false
    property string mods: ""
    property var sets: []
    property bool reviewOn: false
    signal reviewChanged(bool on)

    readonly property string script: dot + "/scripts/aur-review.sh"
    property var names: []
    property bool listing: false
    property var rows: []
    property bool fetching: false
    property int viewing: -1
    property string viewText: ""
    readonly property var pending: rows.filter(r => r.state !== "approved")
    property bool listed: false
    property var prog: Aur.progressStart([])
    readonly property string progText: prog.phase === "shell" ? I18n.tr("Đang tải danh sách gói của shell…")
        : prog.phase === "check" ? I18n.tr("Đang kiểm gói nào phải build từ AUR (%1/%2): %3").arg(prog.n).arg(prog.total).arg(prog.name)
        : prog.phase === "fetch" ? I18n.tr("Đang tải PKGBUILD (%1/%2): %3").arg(prog.n).arg(prog.total).arg(prog.name)
        : listing ? I18n.tr("Đang tìm gói AUR sẽ build…") : I18n.tr("Đang tải PKGBUILD…")
    readonly property bool busy: listing || fetching
    readonly property var undecided: Aur.undecided(names, rows)
    readonly property bool ready: Aur.ready({ reviewOn: reviewOn, listed: listed, listing: listing, fetching: fetching, names: names, rows: rows })

    visible: listing || names.length > 0
    implicitHeight: col.implicitHeight + 24
    radius: 14
    color: Ui.container
    border.width: 1
    border.color: Qt.alpha(reviewOn && pending.length ? Ui.error : Ui.primary, 0.4)

    readonly property string listKey: active ? mods + "\n" + sets.filter(s => /^(PKGS_|QS_BUILD=)/.test(s)).join("\n") : ""
    onListKeyChanged: if (listKey !== "") relist()
    property bool relistWanted: false
    property bool refetchWanted: false
    property var refusedBefore: []
    function relist(): void {
        listed = false; listing = true; names = []; viewing = -1;
        if (lister.running) { relistWanted = true; lister.running = false; return; }
        prog = Aur.progressStart([]);
        lister.command = ["bash", script, "--gui-list", mods].concat(...sets.map(s => ["--set", s]));
        lister.running = true;
    }
    function refetch(): void {
        if (!reviewOn) return;
        if (!names.length) { refusedBefore = refusedBefore.concat(rows.filter(r => r.state === "refused")); rows = []; viewing = -1;
            if (fetcher.running) { refetchWanted = true; fetcher.running = false; } else fetching = false;
            return; }
        fetching = true; viewing = -1;
        if (fetcher.running) { refetchWanted = true; fetcher.running = false; return; }
        prog = Aur.progressStart(names);
        fetcher.command = ["bash", script, "--gui-fetch", base].concat(names);
        fetcher.running = true;
    }
    onReviewOnChanged: if (reviewOn && !fetching && undecided.length) refetch()
    onNamesChanged: if (reviewOn) refetch()
    function open(i: int): void {
        viewing = i; viewText = "";
        shower.running = false;
        shower.command = ["bash", script, "--gui-show", rows[i].name, rows[i].dir];
        shower.running = true;
    }
    function setState(i: int, st: string): void {
        rows = rows.map((r, k) => k === i ? Object.assign({}, r, { state: st }) : r);
        const n = rows.findIndex((r, k) => k > i && (r.state === "new" || r.state === "changed"));
        if (n >= 0) open(n); else viewing = -1;
    }
    function stateText(st: string): string {
        return ({ approved: I18n.tr("Đã duyệt"), changed: I18n.tr("Đã đổi từ lần duyệt trước"), new: I18n.tr("Chưa duyệt"),
                  failed: I18n.tr("Không tải được"), waiting: I18n.tr("Đang chờ"), fetching: I18n.tr("Đang tải…"), refused: I18n.tr("Không duyệt — bỏ qua") })[st] ?? st;
    }

    Process {
        id: lister
        environment: ({ DOT_LANG: I18n.lang })
        stderr: SplitParser { onRead: line => { if (root.listing && !root.relistWanted) root.prog = Aur.progress(root.prog, line); } }
        stdout: StdioCollector { onStreamFinished: { if (root.relistWanted) return; root.listed = true; root.names = text.split("\n").filter(l => l); root.listing = false; } }
        onRunningChanged: if (!running && root.relistWanted) { root.relistWanted = false; Qt.callLater(root.relist); }
    }
    Process {
        id: fetcher
        environment: ({ DOT_LANG: I18n.lang })
        stderr: SplitParser { onRead: line => { if (root.fetching && !root.refetchWanted) root.prog = Aur.progress(root.prog, line); } }
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.refetchWanted) return;
                root.rows = Aur.merge(root.rows.concat(root.refusedBefore), text.split("\n").filter(l => l).map(l => { const f = l.split("\t"); return { name: f[0], hash: f[1], state: f[2], dir: f[3] }; }));
                root.fetching = false;
            }
        }
        onRunningChanged: if (!running && root.refetchWanted) { root.refetchWanted = false; root.fetching = false; Qt.callLater(root.refetch); }
    }
    Process {
        id: shower
        environment: ({ DOT_LANG: I18n.lang })
        stdout: StdioCollector { onStreamFinished: root.viewText = text }
    }
    Process {
        id: approver
        property int row: -1
        onExited: code => { if (row < 0) return; if (code === 0) root.setState(row, "approved"); else root.refetch(); }
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        anchors.margins: 12
        spacing: 8
        RowLayout {
            Icon { icon: "package_2"; color: Ui.primary; font.pixelSize: 18 }
            Text { textFormat: Text.PlainText; Layout.fillWidth: true; wrapMode: Text.Wrap
                text: root.listing ? I18n.tr("Đang tìm gói AUR sẽ build…") : I18n.tr("Gói AUR sẽ build (%1): %2").arg(root.names.length).arg(root.names.join(", "))
                font.family: Ui.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: Ui.fg }
        }
        Text { textFormat: Text.PlainText; visible: !root.listing; Layout.leftMargin: 26; Layout.fillWidth: true; wrapMode: Text.Wrap
            text: I18n.tr("AUR là kho do người dùng đóng góp, không ai kiểm duyệt; tệp PKGBUILD của mỗi gói chạy trên máy bạn khi build.")
            font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim }
        Flow {
            visible: !root.listing
            Layout.leftMargin: 26; Layout.fillWidth: true
            spacing: 8
            Chip { text: I18n.tr("Build luôn, không đọc"); sym: "bolt"; selected: !root.reviewOn; onClicked: root.reviewChanged(false) }
            Chip { text: I18n.tr("Đọc và duyệt PKGBUILD trước"); sym: "visibility"; selected: root.reviewOn; onClicked: root.reviewChanged(true) }
        }
        RowLayout {
            visible: root.listing || (root.reviewOn && root.fetching)
            Layout.leftMargin: 26; Layout.fillWidth: true
            spacing: 8
            Icon { icon: "progress_activity"; font.pixelSize: 16; color: Ui.primary
                RotationAnimator on rotation { running: root.busy && root.visible; from: 0; to: 360; duration: 1000; loops: Animation.Infinite } }
            Text { textFormat: Text.PlainText; Layout.fillWidth: true; elide: Text.ElideRight
                text: root.progText; font.family: Ui.font; font.pixelSize: 13; color: Ui.fg }
        }
        Meter {
            visible: (root.listing || (root.reviewOn && root.fetching)) && root.prog.total > 0
            Layout.leftMargin: 26; Layout.fillWidth: true
            implicitHeight: 6
            value: root.prog.n / Math.max(1, root.prog.total)
        }
        Repeater {
            model: !root.reviewOn ? [] : root.fetching ? root.prog.items : root.rows
            RowLayout {
                id: rr
                required property var modelData
                required property int index
                Layout.leftMargin: 26; Layout.fillWidth: true
                spacing: 8
                Icon { icon: rr.modelData.state === "approved" ? "check_circle" : rr.modelData.state === "new" ? "help" : rr.modelData.state === "waiting" ? "schedule" : rr.modelData.state === "fetching" ? "download" : "error"
                       fill: 1; font.pixelSize: 16; color: rr.modelData.state === "approved" ? Ui.ok : rr.modelData.state === "fetching" ? Ui.primary : ["new", "waiting"].indexOf(rr.modelData.state) >= 0 ? Ui.fgDim : Ui.error }
                Text { textFormat: Text.PlainText; text: rr.modelData.name; font.family: Ui.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Ui.fg }
                Text { textFormat: Text.PlainText; Layout.fillWidth: true; elide: Text.ElideRight
                       text: "· " + root.stateText(rr.modelData.state); font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim }
                Btn { compact: true; visible: (rr.modelData.dir ?? "") !== ""; icon: "visibility"; text: I18n.tr("Đọc"); onClicked: root.open(rr.index) }
            }
        }
        Flow {
            visible: root.reviewOn && !root.busy && root.undecided.length > 0
            Layout.leftMargin: 26; Layout.fillWidth: true
            spacing: 8
            Btn { compact: true; visible: root.undecided.some(n => (root.rows.find(r => r.name === n)?.dir ?? "") === ""); icon: "refresh"; text: I18n.tr("Tải lại"); onClicked: root.refetch() }
            Btn { compact: true; icon: "block"; text: I18n.tr("Bỏ qua %1 gói chưa duyệt").arg(root.undecided.length); onClicked: { root.viewing = -1; root.rows = Aur.refuseRest(root.names, root.rows); } }
        }
        Text { textFormat: Text.PlainText; visible: root.reviewOn && !root.fetching && root.pending.length > 0
            Layout.leftMargin: 26; Layout.fillWidth: true; wrapMode: Text.Wrap
            text: I18n.tr("%1 gói chưa duyệt sẽ được bỏ qua khi cài (báo tên); duyệt sau: install.sh --aur-review rồi install.sh --repair <phần>").arg(root.pending.length)
            font.family: Ui.font; font.pixelSize: 12; color: Ui.error }
        Rectangle {
            visible: root.reviewOn && root.viewing >= 0 && root.viewing < root.rows.length
            Layout.leftMargin: 26; Layout.fillWidth: true
            implicitHeight: vc.implicitHeight + 20
            radius: 12
            color: Ui.containerHigh
            ColumnLayout {
                id: vc
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: 10
                spacing: 8
                Text { textFormat: Text.PlainText; Layout.fillWidth: true; elide: Text.ElideRight
                    text: root.viewing >= 0 && root.viewing < root.rows.length ? root.rows[root.viewing].name + " — " + root.stateText(root.rows[root.viewing].state) : ""
                    font.family: Ui.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Ui.primary }
                Flickable {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 380
                    contentWidth: width; contentHeight: body.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Text { id: body; textFormat: Text.PlainText; width: parent.width; wrapMode: Text.WrapAnywhere
                        text: root.viewText === "" ? I18n.tr("Đang đọc…") : root.viewText
                        font.family: Ui.font; font.pixelSize: 11; color: Ui.fg }
                }
                RowLayout {
                    spacing: 8
                    Btn { compact: true; filled: true; icon: "check"; text: I18n.tr("Duyệt"); enabled: root.viewText !== "" && !approver.running
                        onClicked: { const r = root.rows[root.viewing]; approver.row = root.viewing; approver.command = ["bash", root.script, "--gui-approve", r.name, r.hash, r.dir]; approver.running = true; } }
                    Btn { compact: true; icon: "block"; text: I18n.tr("Không duyệt"); onClicked: root.setState(root.viewing, "refused") }
                    Btn { compact: true; icon: "close"; text: I18n.tr("Đóng"); onClicked: root.viewing = -1 }
                }
            }
        }
    }
}
