pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The installer's language (vi | en | zh) and its translations: lib/i18n.tsv, shared with the text
// installer ("Vietnamese<TAB>English<TAB>中文"). Strings are written in Vietnamese; I18n.tr() gives them
// in the chosen language (a missing one stays Vietnamese). Starts from DOT_LANG, else LANG.
Singleton {
    id: root
    readonly property string heading: "Ngôn ngữ · Language · 语言"   // (the picker, in every language)
    readonly property var langs: [{ id: "vi", label: "Tiếng Việt", sample: "Xin chào" }, { id: "en", label: "English", sample: "Hello" }, { id: "zh", label: "中文", sample: "你好" }]
    property string lang: {
        const l = Quickshell.env("DOT_LANG") || Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || "";
        return l.startsWith("en") ? "en" : l.startsWith("zh") ? "zh" : "vi";
    }
    property var dict: ({})

    function tr(s: string): string {
        if (lang === "vi") return s;
        const e = dict[s];
        return (e && e[lang === "en" ? 0 : 1]) || s;
    }

    FileView {
        path: (Quickshell.env("DOT") || Quickshell.shellDir + "/..") + "/lib/i18n.tsv"
        blockLoading: true
        onLoaded: {
            const d = {};
            for (const l of text().split("\n")) {
                if (!l || l[0] === "#") continue;
                const f = l.split("\t");
                if (f.length === 3) d[f[0]] = [f[1], f[2]];
            }
            root.dict = d;
        }
    }
}
