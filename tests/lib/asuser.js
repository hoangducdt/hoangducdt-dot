const asUser = { skip: typeof process.getuid === "function" && process.getuid() === 0
    ? "needs a normal user (the script refuses root / root can write any file) — run the tests as a normal user"
    : false };
module.exports = { asUser };
