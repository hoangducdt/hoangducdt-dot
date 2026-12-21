import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    property string text: ""
    property bool selected: false
    property string image: ""
    property string sym: ""
    signal clicked()
    implicitWidth: row.implicitWidth + 28
    implicitHeight: 32
    radius: 16
    color: selected ? Ui.primary : Ui.containerHigh
    border.width: selected ? 0 : 1
    border.color: Ui.outlineVariant
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Image {
            visible: root.image !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: 18; height: 18
            sourceSize.width: 36; sourceSize.height: 36
            source: root.image
            asynchronous: true
        }
        Icon {
            visible: root.image === "" && root.sym !== ""
            anchors.verticalCenter: parent.verticalCenter
            icon: root.sym
            fill: root.selected ? 1 : 0
            font.pixelSize: 17
            color: root.selected ? Ui.fgPrimary : Ui.fgDim
        }
        Text { textFormat: Text.PlainText; id: lbl; anchors.verticalCenter: parent.verticalCenter; text: root.text; font.family: Ui.font; font.pixelSize: 12; font.weight: root.selected ? Font.DemiBold : Font.Normal; color: root.selected ? Ui.fgPrimary : Ui.fg }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
