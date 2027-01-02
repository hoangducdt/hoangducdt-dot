#!/usr/bin/env node
"use strict";
const fs = require("node:fs"), path = require("node:path");
const { execFileSync } = require("node:child_process");

let lang = "vi";
const t = (vi, en, zh) => ({ en, zh })[lang] ?? vi;

const KB = 1024;
const LIMITS = { agents: 12 * KB, claude: 3000, index: 6 * KB, indexRow: 250, entry: 10 * KB, chapter: 15 * KB, architecture: 10 * KB, item: 15 * KB, itemLines: 120, roadmap: 24 * KB, roadmapName: 130 };

const cells = line => line.trim().replace(/^\||\|$/g, "").split("|").map(c => c.trim());
const ticks = cell => [...cell.matchAll(/`([^`]+)`/g)].map(m => m[1]);

function rows(index) {
    return index.split("\n").map((line, i) => ({ line, no: i + 1 })).filter(r => /^\s*\|/.test(r.line)).slice(2)
        .map(r => { const c = cells(r.line); return { ...r, cells: c, code: c[0], words: c[1] ?? "", source: ticks(c[2] ?? ""), docs: ticks(c[3] ?? "") }; });
}

const HEADING = /^## (Bảng tra|Lookup table|查找表)\s*$/;
function rootTable(text) {
    let inside = false, found = false;
    const kept = text.split("\n").map(l => { if (/^(## |<!-- agentkit:core:)/.test(l)) { inside = HEADING.test(l); found ||= inside; } return inside ? l : ""; });
    return found ? kept.join("\n") : null;
}

const find = (table, query) => table.filter(r => r.line.toLowerCase().includes(query.toLowerCase())).map(r => r.code);

function check(root) {
    const bad = [], file = f => path.join(root, f), has = f => fs.existsSync(file(f));
    const read = f => fs.readFileSync(file(f), "utf8").replace(/\r\n/g, "\n"), bytes = f => Buffer.byteLength(read(f));
    const kit = has(".agentkit.json") ? JSON.parse(read(".agentkit.json")) : {}, config = kit.docs ?? {};
    lang = kit.lang;
    const { ignore = [], oversize = {}, queries = [], roadmap = "docs/ROADMAP.md", items = ["docs/roadmap", "docs/complete"], areas = true, digits = 2 } = config, limits = { ...LIMITS, ...config.limits };
    const tracked = execFileSync("git", ["ls-files", "-z", "-co", "--exclude-standard"], { cwd: root, encoding: "utf8", maxBuffer: 1 << 26 }).split("\0").filter(f => f && has(f));
    const lineCount = f => read(f).replace(/\n$/, "").split("\n").length;

    const measured = new Set();
    const size = (f, max, maxLines = Infinity) => {
        measured.add(f);
        const [l, b] = oversize[f] ?? [0, 0], n = bytes(f), lines = lineCount(f);
        if (n > Math.max(max, b) || lines > Math.max(maxLines, l)) bad.push(t(`${f}: ${lines} dòng, ${n} byte, quá ngưỡng ${Math.max(max, b)} byte`, `${f}: ${lines} lines, ${n} bytes, over the limit of ${Math.max(max, b)} bytes`, `${f}：${lines} 行，${n} 字节，超过上限 ${Math.max(max, b)} 字节`) + (maxLines < Infinity ? t(`, ${Math.max(maxLines, l)} dòng`, `, ${Math.max(maxLines, l)} lines`, `、${Math.max(maxLines, l)} 行`) : ""));
        else if (oversize[f] && n <= max && lines <= maxLines) bad.push(f + t(": đã dưới ngưỡng, xóa khỏi docs.oversize", ": now under the limit, remove it from docs.oversize", "：已低于上限，请从 docs.oversize 删除"));
    };

    if (!has("AGENTS.md")) bad.push(t("AGENTS.md: không có", "AGENTS.md: missing", "AGENTS.md：不存在"));
    else {
        size("AGENTS.md", limits.agents);
    }
    if (has("CLAUDE.md")) {
        if (!/^@AGENTS\.md$/m.test(read("CLAUDE.md"))) bad.push(t("CLAUDE.md: thiếu dòng @AGENTS.md", "CLAUDE.md: missing the line @AGENTS.md", "CLAUDE.md：缺少 @AGENTS.md 一行"));
        size("CLAUDE.md", limits.claude);
    }
    if (has("GEMINI.md")) bad.push(t("GEMINI.md: bỏ đi, Antigravity đã đọc AGENTS.md", "GEMINI.md: remove it, Antigravity already reads AGENTS.md", "GEMINI.md：请删除，Antigravity 已会读 AGENTS.md"));

    const index = has("AGENTS.md") ? rootTable(read("AGENTS.md")) : null;
    if (has("docs/INDEX.md")) bad.push(t('docs/INDEX.md: bảng tra gốc nay nằm trong AGENTS.md, chuyển các dòng vào mục "## Bảng tra" ở đó rồi xóa tệp này', 'docs/INDEX.md: the root lookup table now lives in AGENTS.md, move the rows to a "## Lookup table" section there and delete this file', "docs/INDEX.md：总查找表现在放在 AGENTS.md 里，请把各行移到那里的“## 查找表”一节，再删除此文件"));
    else if (index === null && has("AGENTS.md")) bad.push(t('AGENTS.md: thiếu mục "## Bảng tra"', 'AGENTS.md: missing the section "## Lookup table"', "AGENTS.md：缺少“## 查找表”一节"));
    if (index !== null) {
        const table = rows(index).map(r => ({ ...r, at: `AGENTS.md:${r.no}` })), linked = new Set(table.flatMap(r => r.docs)), seen = new Map(), claimed = [];
        for (const f of tracked.filter(f => /^docs\/.+\/INDEX\.md$/.test(f)).sort()) {
            size(f, limits.index);
            if (!linked.has(f)) bad.push(f + t(": bảng tra gốc chưa trỏ tới bảng con này", ": the root lookup table does not point to this sub-table", "：总查找表没有指向这个子表"));
            table.push(...rows(read(f)).map(r => ({ ...r, at: `${f}:${r.no}` })));
        }
        for (const r of table) {
            if (r.cells.length !== 4) { bad.push(r.at + t(": cần đúng 4 cột, đang có ", ": needs exactly 4 columns, has ", "：需要正好 4 列，现有 ") + r.cells.length); continue; }
            if (Buffer.byteLength(r.line) > limits.indexRow) bad.push(t(`${r.at}: dòng ${Buffer.byteLength(r.line)} byte, tối đa ${limits.indexRow}`, `${r.at}: row is ${Buffer.byteLength(r.line)} bytes, at most ${limits.indexRow}`, `${r.at}：该行 ${Buffer.byteLength(r.line)} 字节，最多 ${limits.indexRow}`));
            if (seen.has(r.code)) bad.push(t(`${r.at}: mã "${r.code}" trùng ${seen.get(r.code)}`, `${r.at}: code "${r.code}" repeats ${seen.get(r.code)}`, `${r.at}：代号 "${r.code}" 与 ${seen.get(r.code)} 重复`));
            seen.set(r.code, r.at);
            if (!r.words) bad.push(r.at + t(": thiếu từ khóa", ": no keywords", "：缺少关键词"));
            if (!r.docs.length) bad.push(r.at + t(": thiếu tài liệu đọc trước", ": no document to read first", "：缺少先读的文档"));
            for (const p of [...r.source, ...r.docs]) if (!has(p)) bad.push(r.at + t(": không có ", ": does not exist: ", "：不存在 ") + p);
            for (const d of r.docs) if (has(d) && /^docs\/arch\/.*README\.md$/.test(d) && !measured.has(d)) size(d, limits.entry);
            claimed.push(...r.source.map(p => p.replace(/\/$/, "")));
        }
        const dirs = new Set(tracked.flatMap(f => { const p = f.split("/").slice(0, -1); return [p[0], p.slice(0, 2).join("/")]; }).filter(Boolean));
        const under = (a, b) => a === b || a.startsWith(`${b}/`);
        const free = [...dirs].filter(d => !ignore.some(i => under(d, i.replace(/\/$/, ""))) && !claimed.some(c => under(d, c) || under(c, d))).sort();
        for (const d of free.filter(d => !free.includes(path.posix.dirname(d)))) bad.push(t(`AGENTS.md, bảng tra: thiếu thư mục ${d}/ (hoặc thêm vào docs.ignore)`, `AGENTS.md, lookup table: no row for folder ${d}/ (or add it to docs.ignore)`, `AGENTS.md 查找表：缺少目录 ${d}/（或加入 docs.ignore）`));
        for (const q of queries) {
            const got = find(table, q.find);
            if (got.join() !== q.rows.join()) bad.push(t(`Bảng tra: tìm "${q.find}" ra [${got.join(", ")}], cần [${q.rows.join(", ")}]`, `Lookup table: searching "${q.find}" gives [${got.join(", ")}], expected [${q.rows.join(", ")}]`, `查找表：查找 "${q.find}" 得到 [${got.join(", ")}]，应为 [${q.rows.join(", ")}]`));
        }
    }

    if (has("docs/architecture.md")) size("docs/architecture.md", limits.architecture);
    const codes = new Map();
    for (const f of tracked.filter(f => f.endsWith(".md") && !/(^|\/)(_TEMPLATE|README)(\.\w+)?\.md$/.test(f))) {
        const home = items.find(d => f.startsWith(`${d}/`));
        if (!home) continue;
        const parts = f.slice(home.length + 1).split("/"), m = /^(\d+(?:\.\d+)*)-.+\.md$/.exec(parts.at(-1));
        if (!areas && (parts.length > 1 || !m)) continue;
        if (!measured.has(f)) size(f, limits.item, limits.itemLines);
        if (!m || areas && parts.length < 2) { bad.push(f + t(`: tệp mục phải là ${home}/<mảng>/NN-<tên>.md`, `: item files must be ${home}/<area>/NN-<name>.md`, `：条目文件必须是 ${home}/<领域>/NN-<名称>.md`)); continue; }
        if (/^\d+/.exec(m[1])[0].length < digits) bad.push(f + t(": số mục cần ít nhất hai chữ số", ": the item number needs at least two digits", "：条目编号至少两位数字"));
        const key = `${parts.slice(0, -1).join("/")} ${m[1]}`;
        const item = f.replace(/\.[A-Z][a-z]\.md$/, ".md");
        if (codes.has(key) && codes.get(key) !== item) bad.push(f + t(": trùng số mục với ", ": same item number as ", "：条目编号与此文件重复：") + codes.get(key)); else codes.set(key, item);
    }
    if (!has(roadmap)) bad.push(roadmap + t(": không có", ": missing", "：不存在"));
    else {
        size(roadmap, limits.roadmap);
        read(roadmap).split("\n").forEach((l, i) => {
            if (/^\|/.test(l) && (cells(l)[1] ?? "").length > limits.roadmapName) bad.push(`${roadmap}:${i + 1}` + t(`: tên mục quá ${limits.roadmapName} ký tự, chuyển chi tiết vào tệp mục`, `: item name over ${limits.roadmapName} characters, move the details to the item file`, `：条目名称超过 ${limits.roadmapName} 个字符，请把细节移到条目文件`));
        });
    }
    for (const f of tracked.filter(f => /^docs\/arch\/.+\.md$/.test(f))) if (!measured.has(f)) size(f, limits.chapter);
    for (const f of Object.keys(oversize)) if (!measured.has(f)) bad.push(t(`docs.oversize: ${f} không còn hoặc không có ngưỡng, xóa dòng này`, `docs.oversize: ${f} is gone or has no limit, remove this line`, `docs.oversize：${f} 已不存在或没有上限，请删除此行`));

    for (const f of tracked.filter(f => f.endsWith(".md") && !ignore.some(i => f === i || f.startsWith(i.replace(/\/?$/, "/"))))) {
        const text = read(f).replace(/^(```|~~~)[\s\S]*?^\1/gm, "").replace(/`[^`\n]*`/g, "");
        for (const [, raw] of text.matchAll(/\]\(<?([^)\s>]+)>?(?:\s+"[^"]*")?\)/g)) {
            if (/^([a-z][\w+.-]*:|#|\/)/i.test(raw)) continue;
            let target = raw.replace(/[#?].*$/, "");
            try { target = decodeURIComponent(target); } catch { bad.push(f + t(": liên kết sai mã hóa ", ": badly encoded link ", "：链接编码错误 ") + raw); continue; }
            if (!fs.existsSync(path.join(root, path.dirname(f), target))) bad.push(f + t(": liên kết chết ", ": dead link ", "：失效链接 ") + raw);
        }
    }
    return bad;
}

module.exports = { check, rows, rootTable, find, LIMITS };
if (require.main === module) {
    const root = path.resolve(process.argv[2] ?? path.join(__dirname, "..", ".."));
    const bad = check(root);
    for (const b of bad) console.log(b);
    console.log("docs-check: " + (bad.length ? t(`${bad.length} lỗi`, `${bad.length} problems`, `${bad.length} 个问题`) : t("đạt", "passed", "通过")));
    process.exitCode = bad.length ? 1 : 0;
}
