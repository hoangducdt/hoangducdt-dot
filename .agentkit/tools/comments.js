#!/usr/bin/env node
"use strict";
const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");

const SPEAK = (() => { try { return JSON.parse(fs.readFileSync(path.join(__dirname, "../../.agentkit.json"), "utf8")).lang; } catch { return "vi"; } })();
const t = (vi, en, zh) => ({ en, zh })[SPEAK] ?? vi;
const USAGE = t(`comments.js [--fix] [tệp…]
  không nêu tệp: mọi tệp mã của repo, cả tệp git chưa theo dõi. Liệt kê chú thích tìm thấy (thoát 1).
  --fix xóa: trong tệp git đang theo dõi, hoặc trong tệp được nêu. Chỗ không xóa an toàn được thì để lại và liệt kê (thoát 1).
  Giữ: dòng công cụ đọc (KEEP), TODO, chú thích duy nhất trong khối catch rỗng.
  Cấu hình: khóa comments của .agentkit.json — skip: [mẫu đường dẫn], keep: { "<loại>": mẫu }, headers: { files: mẫu, lines: mẫu }.`, `comments.js [--fix] [file…]
  no file named: every source file of the repo, untracked ones too. Lists the comments found (exit 1).
  --fix removes them: in files git tracks, or in the files named. What cannot be removed safely is left and listed (exit 1).
  Kept: lines that tools read (KEEP), TODO, the only comment in an empty catch block.
  Settings: the comments key of .agentkit.json — skip: [path patterns], keep: { "<type>": pattern }, headers: { files: pattern, lines: pattern }.`, `comments.js [--fix] [文件…]
  不写文件：仓库的所有代码文件，包括 git 未跟踪的。列出找到的注释（退出码 1）。
  --fix 删除：只处理 git 跟踪的文件或写明的文件。不能安全删除的保留并列出（退出码 1）。
  保留：工具要读的行（KEEP）、TODO、空 catch 块里唯一的注释。
  配置：.agentkit.json 的 comments — skip: [路径模式], keep: { "<类型>": 模式 }, headers: { files: 模式, lines: 模式 }。`);

const LANG = { cs: "cs", js: "js", mjs: "js", cjs: "js", ts: "js", tsx: "tsx", jsx: "tsx", qml: "js", go: "go", rs: "rs", slint: "rs", c: "c", h: "c", frag: "c", vert: "c",
    css: "css", html: "html", svg: "html", xml: "xml", axaml: "xml", xaml: "xml", csproj: "xml", props: "xml", targets: "xml", manifest: "xml",
    sh: "sh", fish: "fish", ps1: "ps", cmd: "cmd", bat: "cmd", py: "py", yml: "yml", yaml: "yml", toml: "toml" };

const JS_KEEP = /^\/\/ eslint-disable-next-line [\w-]+$|^\/\/ @ts-[a-z-]+$|^\/\/\/ <reference [^>]*>$|^\/\/@ (pragma|if|elif|else|endif)\b/;
const KEEP = {
    cs: /^\/\/ ReSharper (disable( once)?|restore) [\w.]+$/,
    js: JS_KEEP, tsx: JS_KEEP,
    go: /^\/\/go:\w+ /,
    sh: /^# shellcheck (shell|source|disable)=\S+$/,
    py: /^# noqa: [A-Z]+\d+$/,
    yml: /^# v[\d.]+$/,
};
const TODO = /^(\/\/|\/\*|#|<!--)[ \t]*TODO\b/;
const BINARY = /\.(md|wav|mp3|ogg|jpe?g|png|txt|gif|webp|ico|icns|dll|exe|so|dylib|onnx|asi|dat|ttf|otf|woff2?|u8|unity3d|json|list|lock)$/;

function settings(root) {
    let c = {};
    try { c = JSON.parse(fs.readFileSync(path.join(root, ".agentkit.json"), "utf8")).comments ?? {}; } catch (e) { if (e.code !== "ENOENT") throw e; }
    return { skip: (c.skip ?? []).map(x => new RegExp(x)), keep: Object.fromEntries(Object.entries(c.keep ?? {}).map(([k, v]) => [k, new RegExp(v)])),
        headers: c.headers ? { files: new RegExp(c.headers.files), lines: new RegExp(c.headers.lines) } : null };
}

const isWord = c => c !== undefined && /[\p{L}\p{N}_$]/u.test(c);

function cLike(s, o) {
    const out = [], stack = [], parens = [];
    let i = 0, prev = "", word = "";
    const value = () => prev === "<" ? true : prev === "}" && /\}\s*\n\s*$/.test(s.slice(Math.max(0, i - 200), i)) ? false : prev === "word" ? !/^(return|typeof|case|in|of|delete|void|throw|new|else|do|instanceof|yield|await)$/.test(word) : prev === ")" || prev === "]" || prev === "}" || prev === "str";
    const quoted = (q, esc) => {
        i++;
        while (i < s.length && s[i] !== q) i += esc && s[i] === "\\" ? 2 : 1;
        i++; prev = "str";
    };
    const template = () => {
        while (i < s.length) {
            if (s[i] === "\\") i += 2;
            else if (s[i] === "`") { i++; prev = "str"; return; }
            else if (s[i] === "$" && s[i + 1] === "{") { i += 2; stack.push("tpl"); prev = "{"; return; }
            else i++;
        }
    };
    while (i < s.length) {
        const c = s[i], d = s[i + 1];
        if (c === "/" && d === "/" && o.line) {
            let e = s.indexOf("\n", i); if (e < 0) e = s.length;
            out.push([i, e]); i = e;
        } else if (c === "/" && d === "*") {
            let e = s.indexOf("*/", i + 2); e = e < 0 ? s.length : e + 2;
            out.push([i, e]); i = e;
        } else if (c === '"' || (c === "'")) quoted(c, true);
        else if (c === "`" && o.template) { i++; template(); }
        else if (c === "`" && o.raw) quoted("`", false);
        else if (c === "/" && o.regex && !value()) {
            let cls = false; i++;
            while (i < s.length && (cls || s[i] !== "/") && s[i] !== "\n") {
                if (s[i] === "\\") i++; else if (s[i] === "[") cls = true; else if (s[i] === "]") cls = false;
                i++;
            }
            i++; while (isWord(s[i])) i++;
            prev = "str";
        } else if (o.template && isWord(c)) {
            const b = i; while (isWord(s[i])) i++;
            word = prev === "." ? "" : s.slice(b, i); prev = "word";
        } else {
            if (c === "{") stack.push("{");
            else if (c === "}" && stack.pop() === "tpl") { i++; template(); continue; }
            if (c === "(") parens.push(prev === "word" && /^(if|while|for|with)$/.test(word));
            if (!/\s/.test(c)) prev = c === ")" && parens.pop() ? "condition" : c;
            i++;
        }
    }
    return out;
}

function csharp(s) {
    const out = [];
    let i = 0;
    const run = c => { let n = 0; while (s[i + n] === c) n++; return n; };
    const text = () => {
        let dollars = 0, verbatim = false;
        for (; s[i] === "$" || s[i] === "@"; i++) if (s[i] === "$") dollars++; else verbatim = true;
        const quotes = run('"');
        const raw = quotes >= 3 && !verbatim;
        i += raw ? quotes : 1;
        while (i < s.length) {
            const c = s[i];
            if (c === '"') {
                const n = run('"');
                if (raw) { i += n; if (n >= quotes) return; }
                else if (verbatim && n > 1) i += 2;
                else { i++; return; }
            } else if (c === "\\" && !raw && !verbatim) i += 2;
            else if (c === "{" && dollars) {
                const n = run("{");
                if (raw ? n >= dollars : n % 2) { i += n; code(true); i += raw ? dollars - 1 : 0; }
                else i += n;
            } else i++;
        }
    };
    const code = hole => {
        let depth = 0, fresh = true;
        while (i < s.length) {
            const c = s[i], d = s[i + 1];
            if (c === "\n") { fresh = true; i++; continue; }
            if (/\s/.test(c)) { i++; continue; }
            if (c === "#" && fresh && !hole) { const e = s.indexOf("\n", i); i = e < 0 ? s.length : e; continue; }
            fresh = false;
            if (c === "/" && d === "/") {
                let e = s.indexOf("\n", i); if (e < 0) e = s.length;
                out.push([i, e]); i = e;
            } else if (c === "/" && d === "*") {
                let e = s.indexOf("*/", i + 2); e = e < 0 ? s.length : e + 2;
                out.push([i, e]); i = e;
            } else if (c === "'") { i++; while (i < s.length && s[i] !== "'") i += s[i] === "\\" ? 2 : 1; i++; }
            else if (c === '"' || /^[$@]+"/.test(s.slice(i, i + 12))) text();
            else {
                if (/[{([]/.test(c)) depth++;
                else if (/[})\]]/.test(c)) { if (hole && c === "}" && !depth) { i++; return; } depth--; }
                else if (hole && c === ":" && !depth && d !== ":" && s[i - 1] !== ":") {
                    while (i < s.length && s[i] !== "}") i++;
                    continue;
                }
                i++;
            }
        }
    };
    code(false);
    return out;
}

function tsx(s) {
    return cLike(s, { line: true, template: true, regex: true }).map(([b, e]) => {
        const open = /\{[ \t\n]*$/.exec(s.slice(0, b)), close = /^[ \t\n]*\}/.exec(s.slice(e));
        if (!open || !close || !s.startsWith("/*", b) || /(=>|\)|\b(catch|try|finally|else|do))\s*$/.test(s.slice(0, open.index))) return [b, e];
        return [open.index, e + close[0].length];
    });
}

function rust(s) {
    const out = [];
    let i = 0;
    while (i < s.length) {
        const c = s[i], raw = !isWord(s[i - 1]) && /^(?:b|c)?r(#*)"/.exec(s.slice(i, i + 40));
        if (raw) {
            const e = s.indexOf('"' + raw[1], i + raw[0].length);
            i = e < 0 ? s.length : e + 1 + raw[1].length;
        } else if (c === '"') {
            i++;
            while (i < s.length && s[i] !== '"') i += s[i] === "\\" ? 2 : 1;
            i++;
        } else if (c === "'") {
            const m = /^'(\\(u\{[^}]*\}|x[0-9a-fA-F]{2}|.)|[^'\\\n])'/u.exec(s.slice(i, i + 16));
            i += m ? m[0].length : 1;
        } else if (s.startsWith("//", i)) {
            let e = s.indexOf("\n", i); if (e < 0) e = s.length;
            out.push([i, e]); i = e;
        } else if (s.startsWith("/*", i)) {
            const b = i;
            let depth = 1; i += 2;
            while (i < s.length && depth) {
                if (s.startsWith("/*", i)) { depth++; i += 2; }
                else if (s.startsWith("*/", i)) { depth--; i += 2; }
                else i++;
            }
            out.push([b, i]);
        } else i++;
    }
    return out;
}

const batch = s => [...s.matchAll(/^[ \t]*(::|rem\b)[^\n]*/gim)].map(m => [m.index + /^[ \t]*/.exec(m[0])[0].length, m.index + m[0].length]);

function powershell(s) {
    const out = [];
    let i = 0;
    while (i < s.length) {
        const c = s[i];
        if (s.startsWith("<#", i)) { let e = s.indexOf("#>", i); e = e < 0 ? s.length : e + 2; out.push([i, e]); i = e; }
        else if (/^@["']\n/.test(s.slice(i, i + 3))) { const e = s.indexOf("\n" + s[i + 1] + "@", i); i = e < 0 ? s.length : e + 3; }
        else if (c === '"' || c === "'") { i++; while (i < s.length && s[i] !== c) i += c === '"' && s[i] === "`" ? 2 : 1; i++; }
        else if (c === "`") i += 2;
        else if (c === "#" && (i === 0 || /[\s;(){}]/.test(s[i - 1]))) { let e = s.indexOf("\n", i); if (e < 0) e = s.length; out.push([i, e]); i = e; }
        else i++;
    }
    return out;
}

function shell(s) {
    const out = [], docs = [];
    let i = 0;
    const heredocs = () => {
        while (docs.length) {
            const { word, tabs } = docs.shift();
            while (i < s.length) {
                let e = s.indexOf("\n", i); if (e < 0) e = s.length;
                const line = s.slice(i, e); i = Math.min(e + 1, s.length);
                if ((tabs ? line.replace(/^\t+/, "") : line) === word) break;
            }
        }
    };
    const dollar = () => {
        const n = s[i + 1];
        if (n === "(" && s[i + 2] === "(") { i += 3; arith(); }
        else if (n === "(") { i += 2; code(")"); }
        else if (n === "{") { i += 2; brace(); }
        else i += 2;
    };
    const arith = () => {
        let depth = 2;
        while (i < s.length && depth) {
            if (s[i] === "$") { dollar(); continue; }
            if (s[i] === "(") depth++; else if (s[i] === ")") depth--;
            i++;
        }
    };
    const dq = () => {
        i++;
        while (i < s.length && s[i] !== '"') {
            if (s[i] === "\\") i += 2;
            else if (s[i] === "$" && /[({]/.test(s[i + 1] || "")) dollar();
            else if (s[i] === "`") { i++; code("`"); }
            else i++;
        }
        i++;
    };
    const sq = () => { i = s.indexOf("'", i + 1); i = i < 0 ? s.length : i + 1; };
    const ansi = () => { i += 2; while (i < s.length && s[i] !== "'") i += s[i] === "\\" ? 2 : 1; i++; };
    const brace = () => {
        while (i < s.length && s[i] !== "}") {
            if (s[i] === "\\") i += 2;
            else if (s[i] === '"') dq();
            else if (s[i] === "'") sq();
            else if (s[i] === "$" && s[i + 1] === "'") ansi();
            else if (s[i] === "$" && /[({]/.test(s[i + 1] || "")) dollar();
            else if (s[i] === "`") { i++; code("`"); }
            else i++;
        }
        i++;
    };
    const code = end => {
        let cases = 0, start = true, command = true;
        while (i < s.length) {
            const c = s[i];
            if (c === end && !(end === ")" && cases)) { i++; return; }
            if (c === "\n") { i++; heredocs(); start = command = true; }
            else if (c === "#" && start) {
                let e = s.indexOf("\n", i); if (e < 0) e = s.length;
                if (end === "`") { const q = s.indexOf("`", i); if (q >= 0 && q < e) e = q; }
                out.push([i, e]); i = e;
            } else if (c === "\\") { if (s[i + 1] !== "\n") start = command = false; i += 2; }
            else if (c === "'") { sq(); start = command = false; }
            else if (c === '"') { dq(); start = command = false; }
            else if (c === "`") { i++; code("`"); start = command = false; }
            else if (c === "$" && s[i + 1] === "'") { ansi(); start = command = false; }
            else if (c === "$") { dollar(); start = command = false; }
            else if (c === "(" && s[i + 1] === "(" && command) { i += 2; arith(); start = false; }
            else if (c === "(") { i++; code(")"); start = true; command = true; }
            else if (c === "<" && s[i + 1] === "<" && s[i + 2] === "<") { i += 3; start = true; }
            else if (c === "<" && s[i + 1] === "<") {
                const m = /^<<(-?)[ \t]*(\\?[\w.@%+-]+|'[^'\n]*'|"[^"\n]*")/.exec(s.slice(i, i + 200));
                if (!m) { i += 2; continue; }
                docs.push({ word: m[2].replace(/^\\|['"]/g, ""), tabs: m[1] === "-" });
                i += m[0].length; start = false;
            } else if (/[ \t\r\v\f]/.test(c)) { i++; start = true; }
            else if (/[;&|)<>]/.test(c)) { i++; start = true; if (!/[<>]/.test(c)) command = true; }
            else {
                const b = i++; while (i < s.length && !/[ \t\n\r\v\f;&|()<>'"`$\\]/.test(s[i])) i++;
                if (start && s.slice(b, i) === "=~") {
                    while (/[ \t]/.test(s[i] || "")) i++;
                    for (let depth = 0; i < s.length && s[i] !== "\n" && (depth || !/\s/.test(s[i]));) {
                        if (s[i] === "\\") i += 2;
                        else if (s[i] === '"') dq();
                        else if (s[i] === "'") sq();
                        else if (s[i] === "$" && /[({]/.test(s[i + 1] || "")) dollar();
                        else { if (s[i] === "(") depth++; else if (s[i] === ")") depth--; i++; }
                    }
                    continue;
                }
                const w = s.slice(b, i), whole = start && !/['"`$\\]/.test(s[i] || "");
                if (whole && command && w === "case") cases++;
                else if (whole && command && w === "esac" && cases) cases--;
                command = whole && command && /^(if|then|else|elif|do|while|until|!|\{|time)$/.test(w);
                if (whole && w === "in" && cases) command = true;
                start = false;
            }
        }
    };
    code("");
    return out;
}

function python(s) {
    const out = [];
    let i = 0, depth = 0, fresh = true;
    const opening = () => /^([rbuft]{0,2})("""|'''|"|')/i.exec(s.slice(i, i + 5));
    const text = m => {
        const q = m[2], format = /[ft]/i.test(m[1]);
        i += m[0].length;
        while (i < s.length && !s.startsWith(q, i)) {
            if (s[i] === "\\") i += 2;
            else if (format && s.startsWith("{{", i)) i += 2;
            else if (format && s[i] === "{") { i++; field(); }
            else i++;
        }
        i += q.length;
    };
    const field = () => {
        let open = 0, spec = false;
        while (i < s.length) {
            const c = s[i], m = spec ? null : opening();
            if (m && !isWord(s[i - 1])) { text(m); continue; }
            i++;
            if (c === "{" && spec) field();
            else if (/[([{]/.test(c) && !spec) open++;
            else if (c === "}" && !open) return;
            else if (/[)\]}]/.test(c) && !spec) open--;
            else if (c === ":" && !open) spec = true;
        }
    };
    while (i < s.length) {
        const c = s[i], m = opening();
        if (c === "#") {
            let e = s.indexOf("\n", i); if (e < 0) e = s.length;
            out.push([i, e]); i = e;
        } else if (m && !isWord(s[i - 1])) {
            const b = i;
            text(m);
            if (fresh && !depth && /^[ \t]*(#.*)?(\r?\n|$)/.test(s.slice(i, i + 200))) out.push([b, i]);
            fresh = false;
        } else if (c === "\\") { i += s[i + 1] === "\r" ? 3 : 2; fresh = false; }
        else {
            if (/[([{]/.test(c)) depth++; else if (/[)\]}]/.test(c)) depth--;
            if (c === "\n") fresh = !depth; else if (!/\s/.test(c)) fresh = false;
            i++;
        }
    }
    return out;
}

function toml(s) {
    const out = [];
    let i = 0;
    while (i < s.length) {
        const c = s[i];
        if (s.startsWith('"""', i) || s.startsWith("'''", i)) {
            const q = s.slice(i, i + 3); i += 3;
            while (i < s.length && !s.startsWith(q, i)) i += s[i] === "\\" && c === '"' ? 2 : 1;
            i += 3;
        }
        else if ((c === '"' || c === "'") && !isWord(s[i - 1])) {
            let e = i + 1; while (e < s.length && s[e] !== c && s[e] !== "\n") e += s[e] === "\\" && c === '"' ? 2 : 1;
            i = e + 1;
        } else if (c === "#" && (i === 0 || /\s/.test(s[i - 1]))) {
            let e = s.indexOf("\n", i); if (e < 0) e = s.length;
            out.push([i, e]); i = e;
        } else i++;
    }
    return out;
}

function yaml(s) {
    const out = [];
    let i = 0, ls = 0, code = "";
    const lineEnd = p => { const e = s.indexOf("\n", p); return e < 0 ? s.length : e; };
    const script = lines => {
        const indent = Math.min(...lines.filter(([b, e]) => s.slice(b, e).trim()).map(([b, e]) => /^ */.exec(s.slice(b, e))[0].length));
        const at = [];
        let text = "";
        for (const [b, e] of lines) for (let p = Math.min(b + indent, e); p <= e && p < s.length; p++) { at.push(p); text += s[p]; }
        for (const [b, e] of shell(text)) out.push([at[b], at[e - 1] + 1]);
    };
    const block = () => {
        const dashes = /^ *(?:- +)*/.exec(code)[0].length, key = /^ *(?:- +)*([^\s#][^#]*?)\s*:\s+\S/.exec(code);
        const column = key ? dashes : code.lastIndexOf("-"), lines = [];
        while (i < s.length) {
            const e = lineEnd(i), line = s.slice(i, e);
            if (line.trim() && /^ */.exec(line)[0].length <= column) break;
            lines.push([i, e]); i = Math.min(e + 1, s.length);
        }
        if (key && /^["']?run["']?$/.test(key[1])) script(lines);
    };
    while (i < s.length) {
        const c = s[i];
        if ((c === '"' || c === "'") && /(^|[-?:,[{]\s|[[{,])\s*(?:[!&]\S*\s+)*$/.test(code)) {
            const b = i++;
            while (i < s.length && s[i] !== c || c === "'" && s[i + 1] === c) i += c === "'" ? s[i] === c ? 2 : 1 : s[i] === "\\" ? 2 : 1;
            i++; code += s.slice(b, i).replace(/\s/g, "_");
        } else if (c === "#" && (i === ls || /\s/.test(s[i - 1]))) { out.push([i, lineEnd(i)]); i = lineEnd(i); }
        else if (c === "\n") {
            i++;
            if (/(^|[-:]\s+)(?:[!&]\S*\s+)*[|>][-+\d]{0,2}\s*$/.test(code)) block();
            ls = i; code = "";
        } else { code += c; i++; }
    }
    return out;
}

function fish(s) {
    const out = [];
    let i = 0;
    while (i < s.length) {
        const c = s[i];
        if (c === "\\") i += 2;
        else if (c === '"' || c === "'") {
            i++;
            while (i < s.length && s[i] !== c) i += s[i] === "\\" ? 2 : 1;
            i++;
        } else if (c === "#" && (i === 0 || /[\s;()]/.test(s[i - 1]))) {
            let e = s.indexOf("\n", i); if (e < 0) e = s.length;
            out.push([i, e]); i = e;
        } else i++;
    }
    return out;
}

const markup = s => [...s.matchAll(/<!--[\s\S]*?-->/g)].map(m => [m.index, m.index + m[0].length]);

function html(s) {
    const out = [];
    for (const m of s.matchAll(/<!--[\s\S]*?-->|(<(style|script)\b([^>]*)>)([\s\S]*?)<\/\2\s*>/gi)) {
        if (!m[2]) { out.push([m.index, m.index + m[0].length]); continue; }
        const style = m[2].toLowerCase() === "style", type = /\btype\s*=\s*["']?([^"'\s>]+)/i.exec(m[3]);
        if (!style && type && !/^module$|javascript$/i.test(type[1])) continue;
        const at = m.index + m[1].length;
        for (const [b, e] of ranges(m[4], style ? "css" : "js")) out.push([at + b, at + e]);
    }
    return out;
}

const SCAN = {
    cs: csharp, tsx, rs: rust, sh: shell, py: python, toml, yml: yaml, fish, ps: powershell, cmd: batch, html, xml: markup,
    js: s => cLike(s, { line: true, template: true, regex: true }),
    go: s => cLike(s, { line: true, raw: true }),
    c: s => cLike(s, { line: true }),
    css: s => cLike(s, {}),
};
const ranges = (src, lang) => SCAN[lang](src);

function blanked(src, found) {
    let out = "", at = 0;
    for (const [b, e] of found) { out += src.slice(at, b) + src.slice(b, e).replace(/[^\n]/g, " "); at = e; }
    return out + src.slice(at);
}

function comments(src, lang, file = "", { keep = {}, headers = null } = {}) {
    const head = headers?.files.test(file) ? /^((#|\/\/).*\n)*/.exec(src)[0].length : 0;
    const found = ranges(src, lang), code = /^(cs|js|tsx)$/.test(lang) ? blanked(src, found) : "";
    const inEmptyCatch = (b, e) => code !== "" && /\bcatch\s*(\([^()]*\))?\s*(when\s*\([^\n]*\))?\s*\{\s*$/.test(code.slice(Math.max(0, b - 2000), b)) && /^\s*\}/.test(code.slice(e, e + 2000));
    return found.filter(([b, e]) => {
        const t = src.slice(b, e);
        if (b === 0 && t.startsWith("#!")) return false;
        if (b < head && headers.lines.test(t)) return false;
        if (TODO.test(t) || inEmptyCatch(b, e)) return false;
        return !KEEP[lang]?.test(t) && !keep[lang]?.test(t);
    });
}

function onlyStatement(before, rest) {
    const next = rest.split("\n").find(l => l.trim() && !l.trim().startsWith("#"));
    return before !== "" && (next === undefined || /^[ \t]*/.exec(next)[0].length < before.length);
}

function strip(src, lang, file = "", options = {}) {
    const found = comments(src, lang, file, options);
    let out = src;
    for (const [b, e] of found.reverse()) {
        const ls = out.lastIndexOf("\n", b - 1) + 1;
        let le = out.indexOf("\n", e); if (le < 0) le = out.length;
        const before = out.slice(ls, b), after = out.slice(e, le), text = out.slice(b, e);
        if (lang === "py" && !text.startsWith("#") && onlyStatement(before, out.slice(le))) out = out.slice(0, b) + "pass" + out.slice(e);
        else if (lang === "sh" && !before.trim() && /(^|[^\\])(\\\\)*\\\n$/.test(out.slice(0, ls))) out = out.slice(0, ls) + out.slice(le);
        else if (lang === "tsx" && text.startsWith("{") && before.trim()) continue;
        else if (/^(xml|html)$/.test(lang) && text.startsWith("<!--") && before.trim() && after.trim()) out = out.slice(0, b) + out.slice(e);
        else if (/^(css|xml|html)$/.test(lang) && /\S$/.test(before) && /^[^\s;,)}]/.test(after)) continue;
        else if (before.trim() && after.trim() && text.includes("\n")) out = out.slice(0, b).replace(/[ \t]+$/, "") + "\n" + after.trimStart() + out.slice(le);
        else if (!before.trim() && !after.trim()) {
            const above = /(^|\n)[ \t]*\n$/.test(out.slice(0, ls)) || ls === 0, below = out.slice(le + 1);
            out = out.slice(0, ls) + (above ? below.replace(/^([ \t]*\n)+/, "") : below);
        } else if (!after.trim()) out = out.slice(0, b).replace(/[ \t]+$/, "") + out.slice(le);
        else if (!before.trim()) out = out.slice(0, b) + after.trimStart() + out.slice(le);
        else out = out.slice(0, b).replace(/[ \t]+$/, "") + (/^[ \t]*[,;)\]]/.test(after) || /[([][ \t]*$/.test(out.slice(0, b)) ? "" : " ") + after.trimStart() + out.slice(le);
    }
    return out;
}

function langOf(file, head) {
    const ext = path.extname(file).slice(1);
    if (LANG[ext]) return LANG[ext];
    if (path.basename(file) === "PKGBUILD" || /^#!.*\b(sh|bash)\b/.test(head)) return "sh";
    if (/^#!.*\bnode\b/.test(head)) return "js";
    return /^#!.*\bpython/.test(head) ? "py" : "";
}

function sources(root, { skip = [], tracked = false } = {}) {
    return execFileSync("git", ["ls-files", "-z", ...(tracked ? ["-c"] : ["-co", "--exclude-standard"])], { cwd: root, encoding: "utf8", maxBuffer: 1 << 26 }).split("\0")
        .filter(f => f && !BINARY.test(f) && !skip.some(r => r.test(f)) && fs.existsSync(path.join(root, f)) && fs.lstatSync(path.join(root, f)).isFile());
}

function read(file) {
    const raw = fs.readFileSync(file, "utf8"), bom = raw.startsWith("\ufeff"), text = bom ? raw.slice(1) : raw, crlf = /\r\n/.test(text);
    return { src: text.replace(/\r\n/g, "\n"), write: out => fs.writeFileSync(file, (bom ? "\ufeff" : "") + (crlf ? out.replace(/\n/g, "\r\n") : out)) };
}

module.exports = { comments, strip, ranges, langOf, sources, read, settings };

if (require.main === module) {
    const args = process.argv.slice(2), fix = args.includes("--fix");
    if (args.some(a => a.startsWith("-") && a !== "--fix")) { console.error(USAGE); process.exit(2); }
    const root = path.join(__dirname, "..", ".."), options = settings(root);
    const named = args.filter(a => a !== "--fix").map(a => path.relative(root, path.resolve(a)));
    let removed = 0, left = 0;
    for (const f of named.length ? named : sources(root, { ...options, tracked: fix })) {
        const { src, write } = read(path.join(root, f)), lang = langOf(f, src.slice(0, 80));
        if (!lang) continue;
        const all = comments(src, lang, f, options).length;
        if (!all) continue;
        const now = fix ? strip(src, lang, f, options) : src, found = comments(now, lang, f, options);
        if (now !== src) write(now);
        removed += all - found.length; left += found.length;
        for (const [b, e] of found) console.log(`${f}:${now.slice(0, b).split("\n").length}: ${now.slice(b, e).split("\n")[0].slice(0, 100)}`);
    }
    if (fix) console.log(t("đã xóa ", "removed ", "已删除 ") + removed);
    process.exit(left ? 1 : 0);
}
