import QtQuick

// A Material Symbols glyph.
Text { textFormat: Text.PlainText;
    property string icon: ""
    property real fill: 0
    text: icon
    font.family: Ui.icons
    font.pixelSize: 20
    // FILL exactly 1 renders broken, patchy contours with Qt's default (distance field) text
    // rendering (Qt 6.12, Material Symbols); 0.99 looks the same and renders clean
    font.variableAxes: ({ FILL: Math.min(fill, 0.99) })
    color: Ui.fg
    verticalAlignment: Text.AlignVCenter
}
