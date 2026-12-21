import QtQuick
import QtQuick.Layouts
import "drives.js" as Drv
import "appicons.js" as AppIcons
import Quickshell
import Quickshell.Io

ColumnLayout {
    id: root
    property var opt: ({})
    property string value: ""
    property var detect: ({ drives: [], ifaces: [], gpu: "" })
    property var packages: []
    signal changed(string value)
    signal browse(string start)
    property var checker: null
    function problem(p: string): string { return checker ? checker.pathProblem(p) : ""; }
    readonly property string kind: opt.kind ?? "text"
    spacing: 8

    function set(v: string): void { changed(v); }
    function choiceText(v: string): string {
        const gpu = String(detect.gpu || "").split("+").map(g => ({ nvidia: "NVIDIA", amd: "AMD", intel: "Intel" })[g]).filter(g => g).join(" + ");
        const words = ({ auto: I18n.tr("Tự động"), none: I18n.tr("Không cài"), yes: I18n.tr("Bật"), no: I18n.tr("Tắt"), opportunistic: I18n.tr("Khi máy chủ DNS hỗ trợ"), nvidia: "NVIDIA", amd: "AMD", intel: "Intel",
                         cloudflare: "Cloudflare", google: "Google", quad9: "Quad9", adguard: I18n.tr("AdGuard (chặn quảng cáo)"), custom: I18n.tr("Tự nhập") });
        if (opt.key === "DNS_PROVIDER" && v === "auto") return I18n.tr("Tự động (DNS của mạng)");
        const t = words[v] ?? v;
        return v === "auto" && opt.key === "GPU" && gpu ? t + " (" + gpu + ")" : t;
    }
    function mountName(d: var): string { return Drv.mountName(d); }

    property string backup: ""
    property string exclude: ""
    Text { textFormat: Text.PlainText; text: root.opt.label ?? root.opt.key; font.family: Ui.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Ui.fg }
    Text { textFormat: Text.PlainText;
        visible: (root.opt.hint ?? "") !== ""
        Layout.fillWidth: true
        text: root.opt.hint ?? ""
        wrapMode: Text.Wrap
        font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim
    }

    Rectangle {
        visible: root.kind === "text" || root.kind === "dir"
        Layout.fillWidth: true
        implicitHeight: 40
        radius: 20
        color: Ui.containerHigh
        border.width: input.activeFocus ? 2 : 0
        border.color: Ui.primary
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16; anchors.rightMargin: 12
            Icon { visible: root.kind === "dir"; icon: "folder"; font.pixelSize: 18; color: Ui.outline }
            TextInput {
                id: input
                Layout.fillWidth: true
                text: root.value
                color: Ui.fg; selectionColor: Ui.primary
                font.family: Ui.font; font.pixelSize: 13
                clip: true
                onTextEdited: root.set(text)
                Connections { target: root; function onValueChanged() { if (input.text !== root.value) input.text = root.value; } }
            }
            Btn { visible: root.kind === "dir"; compact: true; text: I18n.tr("Chọn"); icon: "folder_open"; onClicked: root.browse(root.value) }
        }
    }
    Text { textFormat: Text.PlainText;
        visible: root.kind === "dir"
        text: I18n.tr("Gõ đường dẫn hoặc bấm Chọn để duyệt các ổ. Chưa có thì bộ cài tự tạo.")
        font.family: Ui.font; font.pixelSize: 11; color: Ui.fgDim
    }
    Text { textFormat: Text.PlainText;
        readonly property string why: root.kind === "dir" ? root.problem(root.value) : ""
        visible: why !== ""
        Layout.fillWidth: true
        wrapMode: Text.WrapAnywhere
        text: "⚠ " + why
        font.family: Ui.font; font.pixelSize: 12; color: Ui.error
    }

    ColumnLayout {
        id: dl
        visible: root.kind === "dirs"
        Layout.fillWidth: true
        spacing: 6
        readonly property var items: root.kind === "dirs" ? Drv.splitDirs(root.value) : []
        Repeater {
            model: dl.items
            Rectangle {
                id: di
                required property string modelData
                readonly property string why: root.problem(modelData)
                Layout.fillWidth: true
                implicitHeight: dirRow.implicitHeight + 16
                radius: 14
                color: Ui.container
                border.width: 1
                border.color: why ? Qt.alpha(Ui.error, 0.6) : Ui.outlineVariant
                ColumnLayout {
                    id: dirRow
                    anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 14; anchors.rightMargin: 8
                    spacing: 2
                    RowLayout {
                        spacing: 10
                        Icon { icon: "folder"; fill: 1; font.pixelSize: 18; color: di.why ? Ui.error : Ui.tertiary }
                        Text { textFormat: Text.PlainText; Layout.fillWidth: true; text: di.modelData; elide: Text.ElideMiddle; font.family: Ui.font; font.pixelSize: 13; color: Ui.fg }
                        Btn { compact: true; text: ""; icon: "close"; onClicked: root.set(Drv.removeDir(root.value, di.modelData)) }
                    }
                    Text { textFormat: Text.PlainText; visible: di.why !== ""; Layout.fillWidth: true; wrapMode: Text.WrapAnywhere; text: "⚠ " + di.why; font.family: Ui.font; font.pixelSize: 11; color: Ui.error }
                }
            }
        }
        Text { textFormat: Text.PlainText; visible: dl.items.length === 0; text: I18n.tr("Chưa có thư mục nào."); font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 40
            radius: 20
            color: Ui.containerHigh
            border.width: addInput.activeFocus ? 2 : 0
            border.color: Ui.primary
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16; anchors.rightMargin: 6
                spacing: 6
                Icon { icon: "create_new_folder"; font.pixelSize: 18; color: Ui.outline }
                TextInput {
                    id: addInput
                    Layout.fillWidth: true
                    color: Ui.fg; selectionColor: Ui.primary
                    font.family: Ui.font; font.pixelSize: 13
                    clip: true
                    function add(): void { if (text.trim()) { root.set(Drv.addDir(root.value, text.trim())); text = ""; } }
                    onAccepted: add()
                    Text { textFormat: Text.PlainText; visible: !parent.text; anchors.verticalCenter: parent.verticalCenter; text: I18n.tr("Gõ đường dẫn rồi Enter, hoặc bấm Chọn để duyệt các ổ"); font: parent.font; color: Ui.outline }
                }
                Btn { visible: addInput.text.trim() !== ""; compact: true; text: I18n.tr("Thêm"); icon: "add"; onClicked: addInput.add() }
                Btn { compact: true; text: I18n.tr("Chọn"); icon: "folder_open"; onClicked: root.browse(dl.items.length ? dl.items[dl.items.length - 1] : "") }
            }
        }
    }

    Flow {
        visible: root.kind.indexOf("choice:") === 0 || root.kind === "iface"
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: root.kind.indexOf("choice:") === 0 ? root.kind.slice(7).split(",").map(v => ({ v: v, t: root.choiceText(v) }))
                 : root.kind === "iface" ? [{ v: "", t: I18n.tr("Tự động") }].concat(root.detect.ifaces.map(i => ({ v: i, t: i }))) : []
            Chip {
                required property var modelData
                text: modelData.t
                selected: root.value === modelData.v
                onClicked: root.set(modelData.v)
            }
        }
    }

    Flow {
        visible: root.kind.indexOf("multi:") === 0
        Layout.fillWidth: true
        spacing: 8
        readonly property var picked: root.value.split(",").filter(v => v && v !== "auto" && v !== root.exclude)
        Repeater {
            model: root.kind.indexOf("multi:") === 0 ? root.kind.slice(6).split(",").filter(v => v !== root.exclude) : []
            Chip {
                required property string modelData
                readonly property int at: parent.picked.indexOf(modelData)
                text: root.choiceText(modelData) + (at >= 0 && parent.picked.length > 1 ? "  " + (at + 1) : "")
                selected: at >= 0
                onClicked: root.set((at >= 0 ? parent.picked.filter(v => v !== modelData) : parent.picked.concat([modelData])).join(","))
            }
        }
    }
    Text { textFormat: Text.PlainText;
        visible: root.opt.key === "DNS_PROVIDER" && text !== ""
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        readonly property var rows: (dnsFile.loaded ? dnsFile.text() : "").split("\n").map(l => l.split("\t")).filter(f => f.length >= 3)
        readonly property var row: rows.find(f => f[0] === root.value) ?? null
        readonly property var fbs: root.backup.split(",").filter(p => p && p !== "auto" && p !== root.value).map(p => rows.find(f => f[0] === p)).filter(f => f)
        readonly property var v4: row ? row[1].split(",").map(x => x.split("#")[0]) : []
        readonly property var b4: fbs.reduce((a, f) => a.concat(f[1].split(",").map(x => x.split("#")[0])), [])
        text: row ? I18n.tr("DNS chính: %1").arg(v4.join(", ")) + (b4.length ? "  ·  " + I18n.tr("dự phòng: %1").arg(b4.join(", ")) : "") : ""
        font.family: Ui.font; font.pixelSize: 11; color: Ui.fgDim
    }
    FileView { id: dnsFile; path: (Quickshell.env("DOT") || Quickshell.shellDir + "/..") + "/lib/dns.tsv"; blockLoading: true; printErrors: false }

    ColumnLayout {
        id: drv
        visible: root.kind === "drives"
        Layout.fillWidth: true
        spacing: 6
        readonly property var picked: {
            const m = {};
            if (root.value === "auto") return Drv.autoMounts(root.detect.drives);
            else for (const p of root.value.split(";")) { const i = p.indexOf("="); if (i > 0) m[p.slice(0, i)] = p.slice(i + 1); }
            return m;
        }
        function put(uuid: string, mp: var): void {
            const m = Object.assign({}, picked);
            if (mp === null) delete m[uuid]; else m[uuid] = mp;
            root.set(Object.keys(m).map(k => k + "=" + m[k]).join(";"));
        }
        Text { textFormat: Text.PlainText; visible: root.detect.drives.length === 0; text: I18n.tr("Không tìm thấy ổ dữ liệu nào."); font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim }
        Repeater {
            model: root.detect.drives
            Rectangle {
                id: dr
                required property var modelData
                readonly property bool on: drv.picked[modelData.uuid] !== undefined
                Layout.fillWidth: true
                implicitHeight: 52
                radius: 14
                color: on ? Qt.tint(Ui.container, Qt.alpha(Ui.primary, 0.08)) : Ui.container
                border.width: 1
                border.color: on ? Qt.alpha(Ui.primary, 0.45) : Ui.outlineVariant
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12; anchors.rightMargin: 12
                    spacing: 12
                    Icon { icon: dr.on ? "check_box" : "check_box_outline_blank"; fill: dr.on ? 1 : 0; color: dr.on ? Ui.primary : Ui.outline
                        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor
                            onClicked: drv.put(dr.modelData.uuid, dr.on ? null : "/mnt/" + root.mountName(dr.modelData)) } }
                    Icon { icon: "hard_drive"; color: Ui.fgDim }
                    ColumnLayout {
                        spacing: 0
                        Text { textFormat: Text.PlainText; text: (dr.modelData.label || I18n.tr("(không nhãn)")) + "  ·  " + dr.modelData.size + "  ·  " + dr.modelData.fstype; font.family: Ui.font; font.pixelSize: 13; color: Ui.fg }
                        Text { textFormat: Text.PlainText; text: dr.modelData.dev + (dr.modelData.mount ? "  ·  " + I18n.tr("đang gắn ở %1").arg(dr.modelData.mount) : ""); font.family: Ui.font; font.pixelSize: 11; color: Ui.fgDim }
                        Text { textFormat: Text.PlainText; visible: Drv.isWindows(dr.modelData); text: I18n.tr("Phân vùng Windows — chỉ gắn khi đã tắt Fast Startup của Windows"); font.family: Ui.font; font.pixelSize: 11; color: Ui.error }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        visible: dr.on
                        implicitWidth: 220; implicitHeight: 34; radius: 17
                        color: Ui.containerHigh
                        TextInput {
                            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                            verticalAlignment: TextInput.AlignVCenter
                            text: drv.picked[dr.modelData.uuid] ?? ""
                            color: Ui.fg; font.family: Ui.font; font.pixelSize: 12; clip: true
                            onEditingFinished: drv.put(dr.modelData.uuid, text.trim() || "/mnt/" + root.mountName(dr.modelData))
                        }
                    }
                }
            }
        }
    }

    ColumnLayout {
        id: pk
        visible: root.kind.indexOf("packages:") === 0
        Layout.fillWidth: true
        spacing: 8
        readonly property var chosen: root.value === "all" ? root.packages : root.value.split(" ").filter(p => p)
        Chip {
            text: I18n.tr("Cài tất cả")
            selected: root.value === "all"
            onClicked: root.set(root.value === "all" ? "" : "all")
        }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: root.packages
                Chip {
                    required property string modelData
                    readonly property var ic: AppIcons.iconOf(modelData)
                    text: modelData
                    image: { for (const n of ic.theme) { const p = Quickshell.iconPath(n, true); if (p) return p; } return ""; }
                    sym: ic.sym
                    selected: pk.chosen.indexOf(modelData) >= 0
                    onClicked: {
                        const c = pk.chosen.slice();
                        const i = c.indexOf(modelData);
                        if (i >= 0) c.splice(i, 1); else c.push(modelData);
                        root.set(c.length === root.packages.length ? "all" : c.join(" "));
                    }
                }
            }
        }
    }
}
