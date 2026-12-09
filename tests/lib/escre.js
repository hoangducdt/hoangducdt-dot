// A string as a literal inside a RegExp: every special character escaped (escaping only the ones a
// given string happens to hold — /\./g, /[./]/g … — left the others live; CodeQL js/incomplete-sanitization).
const escRe = s => String(s).replace(/[.*+?^${}()|[\]\\/]/g, "\\$&");
module.exports = { escRe };
