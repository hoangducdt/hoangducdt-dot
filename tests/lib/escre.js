const escRe = s => String(s).replace(/[.*+?^${}()|[\]\\/]/g, "\\$&");
module.exports = { escRe };
