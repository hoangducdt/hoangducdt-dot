import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// The AUR packages the install would build, read on the summary page (4.29) — not a [Y/n] on the
// TTY before the window opens. scripts/aur-review.sh does the work (no TTY): --gui-list the packages
// of the parts and programs picked; review on (option AUR_REVIEW) → --gui-fetch each one and the AUR
// packages it needs; "Đọc" shows its files (--gui-show: the diff since the last approval, else every
// file, control bytes visible); "Duyệt" notes its hash (--gui-approve: only the files shown). One not
// approved is skipped by the install and named, as with install.sh --aur-review.
Rectangle {
    id: root
    property string dot: ""
    property string base: ""                  // where the PKGBUILDs are fetched (a fetch.* folder per fetch)
    property bool active: false               // the summary is shown
    property string mods: ""                  // ids picked, "a,b"
    property var sets: []                     // ["KEY=VALUE"] picked
    property bool reviewOn: false             // AUR_REVIEW=yes
    signal reviewChanged(bool on)

    readonly property string script: dot + "/scripts/aur-review.sh"
    property var names: []                    // the AUR packages the parts picked would build
    property bool listing: false
    property var rows: []                     // [{ name, hash, state: approved|changed|new|failed|refused, dir }]
    property bool fetching: false
    property int viewing: -1                  // the row read now
    property string viewText: ""
    readonly property var pending: rows.filter(r => r.state !== "approved")

    visible: listing || names.length > 0
    implicitHeight: col.implicitHeight + 24
    radius: 14
    color: Ui.container
    border.width: 1
    border.color: Qt.alpha(reviewOn && pending.length ? Ui.error : Ui.primary, 0.4)

    // listed again whenever the summary shows another choice (parts, programs, Quickshell build)
    readonly property string listKey: active ? mods + "\n" + sets.filter(s => /^(PKGS_|QS_BUILD=)/.test(s)).join("\n") : ""
    onListKeyChanged: if (listKey !== "") relist()
    function relist(): void {
        lister.running = false;
        names = []; rows = []; viewing = -1; listing = true;
        lister.command = ["bash", script, "--gui-list", mods].concat(...sets.map(s => ["--set", s]));
        lister.running = true;
    }
    function refetch(): void {
        if (!reviewOn || !names.length || fetching) return;
        fetching = true; viewing = -1;
        fetcher.command = ["bash", script, "--gui-fetch", base].concat(names);
        fetcher.running = true;
    }
    onReviewOnChanged: if (reviewOn && !rows.length) refetch()
    onNamesChanged: if (reviewOn) refetch()
    function open(i: int): void {
        viewing = i; viewText = "";
        shower.running = false;
        shower.command = ["bash", script, "--gui-show", rows[i].name, rows[i].dir];
        shower.running = true;
    }
    function setState(i: int, st: string): void {
        rows = rows.map((r, k) => k === i ? Object.assign({}, r, { state: st }) : r);
        // the next one still to read, else closed
        const n = rows.findIndex((r, k) => k > i && (r.state === "new" || r.state === "changed"));
        if (n >= 0) open(n); else viewing = -1;
    }
    function stateText(st: string): string {
        return ({ approved: I18n.tr("Đã duyệt"), changed: I18n.tr("Đã đổi từ lần duyệt trước"), new: I18n.tr("Chưa duyệt"),
                  failed: I18n.tr("Không tải được"), refused: I18n.tr("Không duyệt — bỏ qua") })[st] ?? st;
    }

    Process {
        id: lister
        environment: ({ DOT_LANG: I18n.lang })
        stdout: StdioCollector { onStreamFinished: { root.names = text.split("\n").filter(l => l); root.listing = false; } }
    }
    Process {
        id: fetcher
        environment: ({ DOT_LANG: I18n.lang })
        stdout: StdioCollector {
            onStreamFinished: {
                root.rows = text.split("\n").filter(l => l).map(l => { const f = l.split("\t"); return { name: f[0], hash: f[1], state: f[2], dir: f[3] }; });
                root.fetching = false;
            }
        }
    }
    Process {
        id: shower
        environment: ({ DOT_LANG: I18n.lang })
        stdout: StdioCollector { onStreamFinished: root.viewText = text }
    }
    Process {
        id: approver
        property int row: -1
        // (not approved: the files changed since shown — fetched again)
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
        Text { textFormat: Text.PlainText; visible: root.reviewOn && root.fetching; Layout.leftMargin: 26
            text: I18n.tr("Đang tải PKGBUILD…"); font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim }
        // one row per package (and the AUR packages it needs)
        Repeater {
            model: root.reviewOn && !root.fetching ? root.rows : []
            RowLayout {
                id: rr
                required property var modelData
                required property int index
                Layout.leftMargin: 26; Layout.fillWidth: true
                spacing: 8
                Icon { icon: rr.modelData.state === "approved" ? "check_circle" : rr.modelData.state === "new" ? "help" : "error"
                       fill: 1; font.pixelSize: 16; color: rr.modelData.state === "approved" ? Ui.ok : rr.modelData.state === "new" ? Ui.fgDim : Ui.error }
                Text { textFormat: Text.PlainText; text: rr.modelData.name; font.family: Ui.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Ui.fg }
                Text { textFormat: Text.PlainText; Layout.fillWidth: true; elide: Text.ElideRight
                       text: "· " + root.stateText(rr.modelData.state); font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim }
                Btn { compact: true; visible: rr.modelData.dir !== ""; icon: "visibility"; text: I18n.tr("Đọc"); onClicked: root.open(rr.index) }
            }
        }
        Text { textFormat: Text.PlainText; visible: root.reviewOn && !root.fetching && root.pending.length > 0
            Layout.leftMargin: 26; Layout.fillWidth: true; wrapMode: Text.Wrap
            text: I18n.tr("%1 gói chưa duyệt sẽ được bỏ qua khi cài (báo tên); duyệt sau: install.sh --aur-review rồi install.sh --repair <phần>").arg(root.pending.length)
            font.family: Ui.font; font.pixelSize: 12; color: Ui.error }
        // the files of the package read now: as the TTY review shows them (control bytes as ^[ …)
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
