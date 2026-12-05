import QtQuick
import QtQuick.Layouts

// Pill button: filled (primary) or tonal.
Rectangle {
    id: root
    property string text: ""
    property string icon: ""
    property bool filled: false
    property bool danger: false
    property bool compact: false          // inside a field (fits its height)
    signal clicked()

    implicitWidth: row.implicitWidth + (compact ? 24 : 36)
    implicitHeight: compact ? 30 : 44
    radius: height / 2
    opacity: enabled ? 1 : 0.45
    color: filled ? (danger ? Ui.error : Ui.primary) : (area.containsMouse ? Ui.containerHighest : Ui.containerHigh)
    Behavior on color { ColorAnimation { duration: 120 } }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Icon { visible: root.icon !== ""; icon: root.icon; fill: 1; color: root.filled ? Ui.fgPrimary : Ui.fg }
        Text { textFormat: Text.PlainText; text: root.text; font.family: Ui.font; font.pixelSize: root.compact ? 13 : 15; font.weight: Font.DemiBold; color: root.filled ? Ui.fgPrimary : Ui.fg }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
