function view(groups, step, listFailed) {
    if (!groups.length) return listFailed ? "failed" : "loading";
    return step >= groups.length ? "summary" : "step";
}

function canInstall(state, chosen, problems, aurReady) {
    return state === "summary" && chosen > 0 && problems === 0 && aurReady;
}

const NAMES = { nvidia: "NVIDIA", amd: "AMD", intel: "Intel", cloudflare: "Cloudflare", google: "Google", quad9: "Quad9", fish: "fish",
    "en_US.UTF-8": "English (US)", "vi_VN.UTF-8": "Tiếng Việt", "zh_CN.UTF-8": "简体中文" };

function choiceLabel(key, value, tr) {
    if (key === "DNS_PROVIDER" && value === "auto") return tr("Tự động (DNS của mạng)");
    const words = { auto: tr("Tự động"), none: tr("Không cài"), yes: tr("Bật"), no: tr("Tắt"), opportunistic: tr("Khi máy chủ DNS hỗ trợ"),
        adguard: tr("AdGuard (chặn quảng cáo)"), custom: tr("Tự nhập"), keep: tr("Giữ nguyên"), remove: tr("Gỡ bỏ"),
        suspend: tr("Ngủ"), hibernate: tr("Ngủ đông"), lock: tr("Khoá màn hình"), ignore: tr("Không làm gì"),
        release: tr("Bản phát hành"), git: tr("Bản mới nhất (git)") };
    return words[value] ?? NAMES[value];
}

function choices(kind) {
    const m = /^(?:choice|multi):(.*)$/.exec(String(kind ?? ""));
    return m ? m[1].split(",") : [];
}

function hintText(opt, tr) {
    const all = choices(opt.kind);
    return String(opt.hint ?? "").replace(/"([A-Za-z0-9_.-]+)"/g, (m, v) => all.includes(v) ? "\"" + (choiceLabel(opt.key, v, tr) ?? v) + "\"" : m);
}

if (typeof module !== "undefined") module.exports = { view, canInstall, choiceLabel, choices, hintText };
