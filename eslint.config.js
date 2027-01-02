const js = require("@eslint/js");
const globals = require("globals");

module.exports = [
    { ignores: [".agentkit/**", "temp/**", ".superpowers/**", "node_modules/**"] },
    js.configs.recommended,
    {
        files: ["**/*.js"],
        languageOptions: {
            ecmaVersion: 2022,
            sourceType: "commonjs",
            globals: { ...globals.node },
        },
        rules: {
            "no-unused-vars": ["error", { args: "none", caughtErrors: "none" }],
            "no-control-regex": "off",
            "no-empty": ["error", { allowEmptyCatch: true }],
        },
    },
    {
        files: ["installer/**/*.js"],
        languageOptions: { sourceType: "script", globals: { Qt: "readonly", console: "readonly", module: "writable" } },
        rules: { "no-unused-vars": ["error", { vars: "local", args: "none", caughtErrors: "none" }] },
    },
];
