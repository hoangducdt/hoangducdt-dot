pragma Singleton
import QtQuick
import Quickshell

// The installer's look: the shell's default dark palette (lib/palette.js DEFAULT_DARK; tested) (Material 3 tones, rounded, JetBrains Mono).
Singleton {
    readonly property color surface: "#111418"
    readonly property color container: "#202227"
    readonly property color containerHigh: "#282b2f"
    readonly property color containerHighest: "#303337"
    readonly property color fg: "#e1e2e8"
    readonly property color fgDim: "#adafb4"
    readonly property color outline: "#6f7176"
    readonly property color outlineVariant: "#3f4146"
    readonly property color primary: "#9ccbfb"
    readonly property color fgPrimary: "#222d37"
    readonly property color primaryContainer: "#3d4f61"
    readonly property color tertiary: "#d3bfe6"
    readonly property color ok: "#8cdc96"
    readonly property color error: "#ffb4ab"
    readonly property string font: "JetBrainsMono Nerd Font"
    readonly property string icons: "Material Symbols Rounded"
    readonly property real radius: 16
}
