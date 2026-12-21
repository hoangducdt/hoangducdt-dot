import QtQuick

Rectangle {
    property real value: 0
    property color tint: Ui.primary
    implicitHeight: 10
    radius: height / 2
    color: Ui.containerHighest
    Rectangle {
        width: parent.width * Math.max(0, Math.min(1, parent.value))
        height: parent.height
        radius: parent.radius
        color: parent.tint
        Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    }
}
