const fs = require("fs");
const lines = fs.readFileSync("check_out.txt", "utf8").split(/\r?\n/);
const sel = lines.filter((x) =>
  /^---- 19/.test(x) || /^PASS\s+19\./.test(x) || /^FAIL\s+19\./.test(x) ||
  /SUMMARY/.test(x) || /RIEPILOGO/.test(x) || /^PASS:/.test(x) || /^FAIL/.test(x)
);
console.log(sel.join("\n"));
