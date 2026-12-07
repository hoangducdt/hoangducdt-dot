// Tests that run install.sh / onedrive.sh / file-permission checks need a normal user: the scripts
// refuse root (they ask for sudo themselves, as on a real machine) and root can write any file.
// As root such a test is skipped with this reason instead of failing for the wrong cause; CI runs the
// suite as a normal user (`su tester`, .github/workflows/ci.yml), where every one of them runs.
const asUser = { skip: typeof process.getuid === "function" && process.getuid() === 0
    ? "needs a normal user (the script refuses root / root can write any file) — run the tests as a normal user"
    : false };
module.exports = { asUser };
