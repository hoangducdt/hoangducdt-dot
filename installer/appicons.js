// Icons for the programs on the "Tuỳ chỉnh" page (packages/<group>.txt): icon-theme names to try
// first (the app's own logo, when the running system's theme has it: on a fresh install it often
// has not), then a Material symbol that says what the program is. No logos are shipped.

const MAP = {
    // apps.txt
    "brave-bin": { theme: ["brave-browser", "brave"], sym: "public" },
    "microsoft-edge-stable-bin": { theme: ["microsoft-edge", "com.microsoft.Edge"], sym: "travel_explore" },
    "discord": { theme: ["discord"], sym: "forum" },
    "claude-desktop": { theme: ["claude-desktop", "claude"], sym: "smart_toy" },
    "obs-studio": { theme: ["com.obsproject.Studio", "obs"], sym: "videocam" },
    "vlc": { theme: ["vlc"], sym: "smart_display" },
    "vlc-plugins-all": { theme: ["vlc"], sym: "extension" },
    "github-desktop": { theme: ["github-desktop", "io.github.shiftey.Desktop"], sym: "commit" },
    "ghost-downloader-git": { theme: ["ghost-downloader"], sym: "download" },
    "gimp": { theme: ["gimp", "org.gimp.GIMP"], sym: "palette" },
    "inkscape": { theme: ["org.inkscape.Inkscape", "inkscape"], sym: "draw" },
    "krita": { theme: ["krita", "org.kde.krita"], sym: "brush" },
    "krita-plugin-gmic": { theme: ["krita"], sym: "extension" },
    // dev.txt
    "visual-studio-code-bin": { theme: ["visual-studio-code", "vscode", "code"], sym: "code" },
    "rider": { theme: ["rider", "jetbrains-rider"], sym: "code_blocks" },
    "github-cli": { theme: [], sym: "terminal" },
    "dotnet-sdk": { theme: [], sym: "data_object" },
    "dotnet-runtime": { theme: [], sym: "memory" },
    "aspnet-runtime": { theme: [], sym: "dns" },
    "dotnet-sdk-10.0": { theme: [], sym: "data_object" },
    "aspnet-runtime-10.0": { theme: [], sym: "dns" },
    "dotnet-sdk-9.0-bin": { theme: [], sym: "data_object" },
    "aspnet-runtime-9.0-bin": { theme: [], sym: "dns" },
    "nodejs": { theme: [], sym: "javascript" },
    "npm": { theme: [], sym: "inventory_2" },
    "docker": { theme: ["docker"], sym: "deployed_code" },
    "docker-compose": { theme: [], sym: "stacks" },
    "mingw-w64-gcc": { theme: [], sym: "build" },
    "libcurl-gnutls": { theme: [], sym: "link" },
    "xorg-server-xvfb": { theme: [], sym: "desktop_windows" },
    "playwright-cli": { theme: [], sym: "web" },
    "rustup": { theme: [], sym: "settings_suggest" },
    "cmake": { theme: ["cmake"], sym: "construction" },
    "ninja": { theme: [], sym: "construction" },
    "meson": { theme: [], sym: "construction" },
    "lldb": { theme: [], sym: "bug_report" },
    "git-lfs": { theme: [], sym: "cloud_upload" },
    "go": { theme: [], sym: "code" },
    "jdk-openjdk": { theme: ["java", "openjdk"], sym: "coffee" },
    "uv": { theme: [], sym: "deployed_code" },
    "trunk": { theme: [], sym: "deployed_code_update" },
    "python-fonttools": { theme: [], sym: "font_download" },
    "python-brotli": { theme: [], sym: "compress" },
    "powershell-bin": { theme: ["powershell"], sym: "terminal" },
    "shellcheck": { theme: [], sym: "rule" },
    "espeak-ng": { theme: [], sym: "record_voice_over" },
    // gaming.txt
    "cachyos-gaming-meta": { theme: [], sym: "sports_esports" },
    "steam": { theme: ["steam"], sym: "stadia_controller" },
    "gamescope": { theme: [], sym: "aspect_ratio" },
    "lutris": { theme: ["lutris", "net.lutris.Lutris"], sym: "videogame_asset" },
    "heroic-games-launcher": { theme: ["heroic", "com.heroicgameslauncher.hgl"], sym: "storefront" },
    "faugus-launcher": { theme: ["faugus-launcher", "io.github.Faugus.faugus-launcher"], sym: "rocket_launch" },
    "proton-ge-custom-bin": { theme: [], sym: "joystick" },
    "gamemode": { theme: [], sym: "speed" },
    "lib32-gamemode": { theme: [], sym: "speed" }
};

function iconOf(pkg) {
    const p = String(pkg || "");
    if (MAP[p]) return MAP[p];
    const base = p.replace(/-(bin|git|stable)$/, "");
    return { theme: base ? [base] : [], sym: "package_2" };
}

if (typeof module !== "undefined") module.exports = { MAP, iconOf };
