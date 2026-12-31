// usage: node check-report.cjs <report.html>
// Checks a report page before it is published. Exit 1 if anything is wrong.
const fs = require("fs");
const file = process.argv[2];
if (!file) { console.log("usage: node check-report.cjs <report.html>"); process.exit(2); }
const body = fs.readFileSync(file, "utf8").replace(/<!--[\s\S]*?-->/g, "").replace(/<style>[\s\S]*?<\/style>/g, "");
const all = (re) => [...body.matchAll(re)].map((m) => m[1]);
const problems = [];
const bad = (what, list) => { if (list && list.length) problems.push(`${what}: ${[...new Set(list)].slice(0, 12).join(", ")}`); };

bad("unfilled placeholders", body.match(/\{\{[^}]*\}\}/g));
bad("leftover undefined, null or NaN", body.match(/>\s*(undefined|null|NaN)\s*</g));
const ids = all(/\sid="([^"]+)"/g);
bad("duplicate ids", ids.filter((id, i) => ids.indexOf(id) !== i));
const links = all(/<a\s[^>]*href="([^"]*)"/g);
bad("broken anchors", links.filter((h) => h[0] === "#" && !ids.includes(h.slice(1))));
bad("links that are not https", links.filter((h) => h[0] !== "#" && !h.startsWith("https://")));
if (!/draft/i.test((body.match(/<header[\s\S]*?<\/header>/) || [""])[0])) problems.push("the header does not say this is a draft");
if (!/not legal, compliance or audit sign-off/i.test(body)) problems.push("the sign-off notice is missing");
if (/<script/i.test(body)) problems.push("the page has a script; the report is static HTML");
for (const t of ["section", "table", "thead", "tbody", "tr", "td", "th", "ul", "ol", "li", "div", "p", "a"]) {
  const open = (body.match(new RegExp(`<${t}[\\s>]`, "g")) || []).length, close = (body.match(new RegExp(`</${t}>`, "g")) || []).length;
  if (open !== close) problems.push(`<${t}> opened ${open} times, closed ${close}`);
}
(body.match(/<table[\s\S]*?<\/table>/g) || []).forEach((t, i) => {
  const cols = (t.match(/<th[\s>]/g) || []).length;
  const wrong = ((t.split("<tbody")[1] || "").match(/<tr[\s\S]*?<\/tr>/g) || []).find((r) => (r.match(/<td[\s>]/g) || []).length !== cols);
  if (wrong) problems.push(`table ${i + 1} has ${cols} columns, but not this row: ${wrong.replace(/<[^>]+>/g, " ").trim().slice(0, 60)}`);
});
// Things that never belong in a shared page.
const text = body.replace(/<[^>]+>/g, " ");
bad("possible account number or wallet address", text.match(/\b(0x[0-9a-fA-F]{40}|\d{9,17})\b/g));
bad("possible email address", text.match(/[\w.+-]+@[\w-]+\.[\w.]+/g));

console.log(`${(body.match(/<tr[\s>]/g) || []).length} rows, ${links.length} links, pointing to:`);
console.log("  " + [...new Set(links.filter((h) => h[0] !== "#"))].sort().join("\n  "));
if (problems.length) { console.log("PROBLEMS\n  " + problems.join("\n  ")); process.exit(1); }
console.log("ok");
