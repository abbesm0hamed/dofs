.pragma library

function percent(n) { return n === undefined || n === null ? "—" : Math.round(n) + "%"; }
function statusLabel(status) { return status.plain(status.value.text).replace(/^\S+\s*/, ""); }
