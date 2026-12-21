import QtQuick

Text { textFormat: Text.PlainText;
    property string icon: ""
    property real fill: 0
    text: icon
    font.family: Ui.icons
    font.pixelSize: 20
    font.variableAxes: ({ FILL: Math.min(fill, 0.99) })
    color: Ui.fg
    verticalAlignment: Text.AlignVCenter
}
