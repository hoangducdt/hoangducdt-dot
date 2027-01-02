const test = require("node:test");
const { execFileSync } = require("node:child_process");
const path = require("node:path");

const ROOT = path.join(__dirname, "..");
const kit = tool => execFileSync(process.execPath, [path.join(ROOT, ".agentkit/tools", tool)], { cwd: ROOT, encoding: "utf8" });

test("documents, lookup table and item files follow the kit's rules", () => { kit("docs-check.js"); });

test("no comment in the code: put the reason in the docs, the commit or a test's name", () => { kit("comments.js"); });
