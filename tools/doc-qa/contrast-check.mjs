// WCAG 2.x contrast check for the token pairs declared in prototypes/assets/tokens.css
// ("contrast: --fg on --bg : kind"). Thresholds: text 4.5, large 3, ui 3, decor (reported only).
// Unless --check-only, writes the table into design-system-package.md (marker contrast-table).
import fs from "node:fs";
import path from "node:path";
import { dd, read, writeMarker } from "./catalog.mjs";

const checkOnly = process.argv.includes("--check-only");
const css = read(path.join(dd, "prototypes/assets/tokens.css"));
const root = css.split(/\[data-density/)[0];
const vars = Object.fromEntries([...root.matchAll(/(--[a-z0-9-]+):\s*(#[0-9a-fA-F]{6})\b/g)].map((m) => [m[1], m[2].toLowerCase()]));
const lum = (hex) => {
  const [r, g, b] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};
const ratio = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05); };
const MIN = { text: 4.5, large: 3, ui: 3, decor: 0 };
const problems = [], rows = [];
for (const m of css.matchAll(/contrast:\s*(--[a-z0-9-]+) on (--[a-z0-9-]+) : (text|large|ui|decor)/g)) {
  const [, fg, bg, kind] = m;
  if (!vars[fg] || !vars[bg]) { problems.push(`contrast pair ${fg} on ${bg}: token not defined`); continue; }
  const r = ratio(vars[fg], vars[bg]);
  const pass = r >= MIN[kind];
  rows.push({ fg, bg, kind, r, pass, hex: `${vars[fg]} / ${vars[bg]}` });
  if (!pass) problems.push(`CONTRAST ${fg} on ${bg} = ${r.toFixed(2)}:1, needs ${MIN[kind]}:1 for ${kind}`);
}
const summary = `Contrast pairs: ${rows.length} · passing: ${rows.filter((r) => r.pass).length}`;
if (!checkOnly) {
  const target = path.join(dd, "design-system-package.md");
  if (fs.existsSync(target)) {
    let md = `${summary} (WCAG 2.x; text ≥ 4.5:1, large text and UI ≥ 3:1, decoration not rated).\n\n| Foreground | Background | Values | Use | Ratio | Result |\n|---|---|---|---|---|---|\n`;
    for (const r of rows) md += `| \`${r.fg}\` | \`${r.bg}\` | ${r.hex} | ${r.kind} | ${r.r.toFixed(2)}:1 | ${r.kind === "decor" ? "decoration" : r.pass ? "✓ pass" : "✗ fail"} |\n`;
    writeMarker(target, "contrast-table", md);
  }
}
for (const p of problems) console.log(p);
console.log(summary);
if (problems.length) process.exit(1);
