import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel

// Folder browser over the installer (pure QML: works under cage, no dialog app needed).
// Places: home, the root, and every data drive — mounted ones at their mount point, the others
// through the read-only mounts install.sh made for browsing; a folder picked on one of those is
// returned at the place the drive will be mounted (the "Ổ dữ liệu" choice). A drive that won't be
// mounted is listed greyed out: nothing on it can be picked (the folder would not exist after the install).
Rectangle {
    id: root
    property var drives: []                 // detect.drives: { uuid, label, size, mount }
    property var browse: ({})               // uuid → read-only browse path (install.sh)
    property var future: ({})               // uuid → where the drive will be mounted
    property string home: ""
    property var checker: null              // pathProblem(p) (shell.qml): a folder that can't be used isn't picked
    readonly property string why: checker && visible ? checker.pathProblem(result) : ""
    signal picked(string path)
    signal closed()

    property string base: ""                // the place being browsed (a real path)
    property string shownBase: ""           // what it is called in the result
    property string dir: ""                 // current folder (real path)
    function open(start: string): void {
        visible = true;
        // the most specific place holding it (a drive before the root)
        const p = places.filter(x => !x.off && start && (start === x.shown || start.indexOf(x.shown + "/") === 0))
            .sort((a, b) => b.shown.length - a.shown.length)[0];
        if (p) { base = p.real; shownBase = p.shown; dir = p.real + start.slice(p.shown.length); }
        else { base = home; shownBase = home; dir = home; }
    }
    // the folder as the installer will use it
    // always absolute ("Gốc /" is shown as "": "mnt/Data" would be relative)
    readonly property string result: ("/" + shownBase + dir.slice(base.length)).replace(/\/+/g, "/").replace(/(.)\/$/, "$1")
    readonly property var places: {
        const out = [{ t: I18n.tr("Thư mục nhà"), i: "home", real: home, shown: home }, { t: I18n.tr("Gốc /"), i: "folder", real: "/", shown: "" }];
        for (const d of drives) {
            const name = I18n.tr("Ổ %1").arg(d.label || d.uuid.slice(0, 8)) + " · " + d.size;
            if (d.mount) out.push({ t: name, i: "hard_drive", real: d.mount, shown: d.mount });
            // a drive not mounted yet: only where the drives module will mount it
            else if (browse[d.uuid] && future[d.uuid]) out.push({ t: name + " → " + future[d.uuid], i: "hard_drive", real: browse[d.uuid], shown: future[d.uuid] });
            else out.push({ t: name, i: "block", real: "", shown: "", off: true,
                            why: future[d.uuid] ? I18n.tr("không mở được để xem — gõ đường dẫn tay") : I18n.tr("chưa chọn gắn ở bước Ổ dữ liệu") });
        }
        return out;
    }

    visible: false
    color: Qt.rgba(0, 0, 0, 0.55)
    MouseArea { anchors.fill: parent; onClicked: { root.visible = false; root.closed(); } }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 900)
        height: Math.min(parent.height - 80, 620)
        radius: Ui.radius
        color: Ui.surface
        border.width: 1
        border.color: Ui.outlineVariant
        MouseArea { anchors.fill: parent }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 16
            // places
            ColumnLayout {
                Layout.preferredWidth: 260
                Layout.fillHeight: true
                spacing: 6
                Text { textFormat: Text.PlainText; text: I18n.tr("Chọn thư mục"); font.family: Ui.font; font.pixelSize: 18; font.weight: Font.Bold; color: Ui.fg }
                Repeater {
                    model: root.places
                    Rectangle {
                        required property var modelData
                        readonly property bool sel: !modelData.off && root.base === modelData.real
                        Layout.fillWidth: true
                        implicitHeight: modelData.off ? 52 : 40
                        opacity: modelData.off ? 0.5 : 1
                        radius: 12
                        color: sel ? Qt.alpha(Ui.primary, 0.18) : "transparent"
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                            spacing: 8
                            Icon { icon: modelData.i; font.pixelSize: 18; color: sel ? Ui.primary : Ui.fgDim }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text { textFormat: Text.PlainText; Layout.fillWidth: true; text: modelData.t; elide: Text.ElideRight; font.family: Ui.font; font.pixelSize: 12; color: Ui.fg }
                                Text { textFormat: Text.PlainText; visible: !!modelData.off; Layout.fillWidth: true; text: modelData.why ?? ""; elide: Text.ElideRight; font.family: Ui.font; font.pixelSize: 11; color: Ui.error }
                            }
                        }
                        MouseArea { anchors.fill: parent; enabled: !modelData.off; cursorShape: Qt.PointingHandCursor
                            onClicked: { root.base = modelData.real; root.shownBase = modelData.shown; root.dir = modelData.real; } }
                    }
                }
                Item { Layout.fillHeight: true }
                Text { textFormat: Text.PlainText;
                    Layout.fillWidth: true; wrapMode: Text.Wrap
                    text: I18n.tr("Ổ chưa gắn được mở chỉ đọc để xem; thư mục chọn trên đó dùng nơi ổ sẽ được gắn.")
                    font.family: Ui.font; font.pixelSize: 11; color: Ui.fgDim
                }
            }
            // folders
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    Btn { text: ""; icon: "arrow_upward"; enabled: root.dir.length > root.base.length && root.dir !== "/"
                        onClicked: { const i = root.dir.lastIndexOf("/"); root.dir = i > 0 ? root.dir.slice(0, i) : "/"; if (root.dir.length < root.base.length) root.dir = root.base; } }
                    Text { textFormat: Text.PlainText; Layout.fillWidth: true; text: root.result || "/"; elide: Text.ElideMiddle; font.family: Ui.font; font.pixelSize: 13; color: root.why ? Ui.error : Ui.primary }
                }
                Text { textFormat: Text.PlainText; visible: root.why !== ""; Layout.fillWidth: true; wrapMode: Text.WrapAnywhere; text: "⚠ " + root.why; font.family: Ui.font; font.pixelSize: 12; color: Ui.error }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 14
                    color: Ui.container
                    ListView {
                        anchors.fill: parent
                        anchors.margins: 8
                        clip: true
                        model: FolderListModel {
                            folder: "file://" + (root.dir || "/")
                            showFiles: false
                            showHidden: false
                            showDotAndDotDot: false
                            sortCaseSensitive: false
                        }
                        delegate: Rectangle {
                            required property string fileName
                            required property string filePath
                            width: ListView.view.width
                            height: 36
                            radius: 10
                            color: ma.containsMouse ? Ui.containerHigh : "transparent"
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10
                                spacing: 8
                                Icon { icon: "folder"; fill: 1; font.pixelSize: 18; color: Ui.tertiary }
                                Text { textFormat: Text.PlainText; Layout.fillWidth: true; text: fileName; elide: Text.ElideRight; font.family: Ui.font; font.pixelSize: 13; color: Ui.fg }
                            }
                            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.dir = filePath }
                        }
                    }
                }
                // a new folder under the current one (created by the installer when needed)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38; radius: 19
                        color: Ui.containerHigh
                        TextInput {
                            id: newName
                            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                            verticalAlignment: TextInput.AlignVCenter
                            color: Ui.fg; font.family: Ui.font; font.pixelSize: 13; clip: true
                            Text { textFormat: Text.PlainText; visible: !parent.text; anchors.verticalCenter: parent.verticalCenter; text: I18n.tr("Thư mục mới (tuỳ chọn)…"); font: parent.font; color: Ui.outline }
                        }
                    }
                    Btn { text: I18n.tr("Huỷ"); icon: "close"; onClicked: { root.visible = false; root.closed(); } }
                    Btn {
                        text: I18n.tr("Chọn"); icon: "check"; filled: true
                        enabled: root.why === ""
                        onClicked: {
                            const extra = newName.text.trim().replace(/^\/+|\/+$/g, "");
                            root.picked(((root.result || "/") + (extra ? "/" + extra : "")).replace(/\/+/g, "/"));
                            newName.text = "";
                            root.visible = false;
                        }
                    }
                }
            }
        }
    }
}
