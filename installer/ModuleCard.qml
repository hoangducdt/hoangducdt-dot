import QtQuick
import QtQuick.Layouts

// One module on the choose page: title, description, switch (locked when required).
Rectangle {
    id: root
    property string title: ""
    property string desc: ""
    property string detail: ""             // technical (shown on demand)
    property string warn: ""               // what it removes / overwrites
    property bool showDetail: false
    property bool checked: false
    property bool required: false
    signal toggled()

    implicitHeight: col.implicitHeight + 28
    radius: Ui.radius
    color: checked ? Qt.tint(Ui.container, Qt.alpha(Ui.primary, 0.08)) : Ui.container
    border.width: 1
    border.color: checked ? Qt.alpha(Ui.primary, 0.45) : Ui.outlineVariant
    Behavior on color { ColorAnimation { duration: 120 } }

    // (first: the "Chi tiết kỹ thuật" line above it gets its own clicks)
    MouseArea { anchors.fill: parent; enabled: !root.required; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }
    RowLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 14
        ColumnLayout {
            id: col
            Layout.fillWidth: true
            spacing: 4
            Text { textFormat: Text.PlainText; text: root.title; font.family: Ui.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: Ui.fg }
            Text { textFormat: Text.PlainText; Layout.fillWidth: true; text: root.desc; wrapMode: Text.Wrap; font.family: Ui.font; font.pixelSize: 12; color: Ui.fgDim }
            RowLayout {
                visible: root.warn !== ""
                Layout.fillWidth: true
                spacing: 6
                Icon { icon: "warning"; fill: 1; font.pixelSize: 16; color: Ui.error; Layout.alignment: Qt.AlignTop }
                Text { textFormat: Text.PlainText; Layout.fillWidth: true; text: root.warn; wrapMode: Text.Wrap; font.family: Ui.font; font.pixelSize: 12; color: Ui.error }
            }
            // the technical detail, on demand (its own click area: it never toggles the part)
            // (the click area beside the row, not in it: a layout's children take no anchors)
            Item {
                visible: root.detail !== ""
                implicitWidth: detailRow.implicitWidth; implicitHeight: detailRow.implicitHeight
                z: 2
                RowLayout {
                    id: detailRow
                    spacing: 4
                    Icon { icon: root.showDetail ? "expand_less" : "expand_more"; font.pixelSize: 16; color: Ui.outline }
                    Text { textFormat: Text.PlainText; text: I18n.tr("Chi tiết kỹ thuật"); font.family: Ui.font; font.pixelSize: 11; color: Ui.outline }
                }
                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.showDetail = !root.showDetail }
            }
            Text { textFormat: Text.PlainText; visible: root.showDetail; Layout.fillWidth: true; text: root.detail; wrapMode: Text.Wrap; font.family: Ui.font; font.pixelSize: 11; color: Ui.outline }
        }
        // switch / lock
        Icon { visible: root.required; icon: "lock"; color: Ui.outline }
        Rectangle {
            visible: !root.required
            implicitWidth: 52; implicitHeight: 30; radius: 15
            color: root.checked ? Ui.primary : Ui.containerHighest
            border.width: root.checked ? 0 : 2
            border.color: Ui.outline
            Rectangle {
                width: root.checked ? 22 : 16; height: width; radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                x: root.checked ? parent.width - width - 4 : 7
                color: root.checked ? Ui.fgPrimary : Ui.outline
                Behavior on x { NumberAnimation { duration: 140 } }
            }
        }
    }
}
