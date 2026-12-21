// D-06 UX QA: wireframes (ux/wireframes/*.md) and prototypes (prototypes/*.html).
// Checks the wireframe format of ux/README.md, that every R1 screen is wireframed exactly once,
// that every ID used exists, and that the prototypes cover the core flows, use only local
// resources and name real screens, FRs and operations. Unless --check-only, writes the coverage
// section of ux/README.md. Exit 1 on any problem.
import fs from "node:fs";
import path from "node:path";
import { dd, read, rel, loadFRs, loadECs, loadSCRs, loadPermissions, loadOperations, loadEvents, isR1, writeMarker } from "./catalog.mjs";

const checkOnly = process.argv.includes("--check-only");
const ux = path.join(dd, "ux"), wfDir = path.join(ux, "wireframes"), protoDir = path.join(dd, "prototypes");
const frs = loadFRs(), ecs = loadECs(), scrs = loadSCRs(), perms = loadPermissions(), ops = loadOperations(), events = loadEvents();
const problems = [];
const bad = (where, msg) => problems.push(`${where}: ${msg}`);

// Core flows the prototypes must show (plan D-06, inventory §3).
export const CORE_FLOWS = {
  "pos.html": ["SCR-POS-002", "SCR-POS-003", "SCR-POS-004", "SCR-POS-005", "SCR-POS-007", "SCR-POS-008", "SCR-POS-009", "SCR-POS-010", "SCR-POS-018"],
  "waiter.html": ["SCR-WTR-002", "SCR-WTR-003", "SCR-WTR-004", "SCR-WTR-005", "SCR-WTR-006", "SCR-WTR-007"],
  "kds.html": ["SCR-KDS-001", "SCR-KDS-002", "SCR-KDS-003", "SCR-EXP-001"],
  "qr.html": ["SCR-QR-001", "SCR-QR-002", "SCR-QR-003", "SCR-QR-004", "SCR-QR-005", "SCR-QR-006", "SCR-QR-007", "SCR-QR-010"],
  "admin.html": ["SCR-ADM-012", "SCR-ADM-013", "SCR-ADM-015", "SCR-ADM-021", "SCR-ADM-008", "SCR-ADM-043"],
};

const checkIds = (where, txt) => {
  for (const m of txt.matchAll(/\bFR-[A-Z]+-\d{3}\b/g)) if (!frs.has(m[0])) bad(where, `unknown ${m[0]}`);
  for (const m of txt.matchAll(/\bEC-\d{3}\b/g)) if (!ecs.has(m[0])) bad(where, `unknown ${m[0]}`);
  for (const m of txt.matchAll(/\bSCR-[A-Z]+-\d{3}\b/g)) if (!scrs.has(m[0])) bad(where, `unknown ${m[0]}`);
};

// ---- wireframes
const wireframed = new Map(); // SCR → file
const REQUIRED_ROWS = ["App · density", "Roles · permissions", "FRs", "Edge cases", "Entry", "Exits"];
const REQUIRED_STATES = ["Loading", "Empty", "Error", "Offline", "No permission"];
const wfFiles = fs.existsSync(wfDir) ? fs.readdirSync(wfDir).filter((f) => f.endsWith(".md")).sort() : [];
for (const f of wfFiles) {
  const p = path.join(wfDir, f), where0 = rel(p), txt = read(p);
  checkIds(where0, txt);
  const parts = txt.split(/^(?=## )/m);
  for (const part of parts) {
    const h = part.match(/^## (SCR-[A-Z]+-\d{3}) — (.+)$/m);
    if (!h || part.indexOf(h[0]) !== 0) continue;
    const [, id, title] = h, where = `${where0} ${id}`;
    const inv = scrs.get(id);
    if (!inv) { bad(where, "not in the screen inventory"); continue; }
    if (!isR1(inv.release)) bad(where, `is ${inv.release}, only R1 screens get a wireframe (list it under "Not in R1")`);
    if (wireframed.has(id)) bad(where, `wireframed twice (also in ${wireframed.get(id)})`);
    wireframed.set(id, f);
    if (title.trim() !== inv.title) bad(where, `title "${title.trim()}" differs from the inventory "${inv.title}"`);
    const row = (name) => part.split("\n").find((l) => l.startsWith(`| ${name} |`));
    for (const r of REQUIRED_ROWS) if (!row(r)) bad(where, `summary row "${r}" missing`);
    const frRow = row("FRs") ?? "";
    for (const fr of inv.frs) if (frs.has(fr) && isR1(frs.get(fr).release) && !frRow.includes(fr)) bad(where, `FRs row lacks ${fr} from the inventory`);
    for (const m of (row("Roles · permissions") ?? "").matchAll(/`([^`]+)`/g)) if (!perms.has(m[1])) bad(where, `unknown permission \`${m[1]}\``);
    if (!/```text\n/.test(part)) bad(where, "layout block (```text) missing");
    if (!part.includes("| # | Element | Behaviour | Contract |")) bad(where, "elements table missing");
    if (!part.includes("| State | Behaviour |")) bad(where, "states table missing");
    for (const s of REQUIRED_STATES) if (!new RegExp(`^\\| ${s}\\b`, "m").test(part)) bad(where, `state "${s}" missing`);
    // contract refs in the elements table
    const elem = part.split("| # | Element | Behaviour | Contract |")[1]?.split("| State | Behaviour |")[0] ?? "";
    for (const l of elem.split("\n").filter((l) => /^\| *\d+ *\|/.test(l))) {
      const cell = l.split("|").slice(1, -1).map((c) => c.trim())[3] ?? "";
      if (!cell) { bad(where, `element row without a Contract cell: ${l.slice(0, 50)}`); continue; }
      if (cell === "UI-only") continue;
      const refs = [...cell.matchAll(/`([^`]+)`/g)].map((m) => m[1]);
      if (!refs.length && !/UI-only/.test(cell)) bad(where, `Contract cell must name operationIds/events in backticks or be UI-only: "${cell}"`);
      for (const r of refs) if (!ops.has(r) && !events.has(r) && !perms.has(r) && !/[*{]/.test(r) && /^[a-z]+(_[a-zA-Z0-9]+|\.[a-z_.]+)$/.test(r)) bad(where, `unknown operation/event \`${r}\``);
    }
  }
}
const r1 = [...scrs].filter(([, s]) => isR1(s.release));
for (const [id] of r1) if (!wireframed.has(id)) problems.push(`UNCOVERED ${id} (${scrs.get(id).title}) has no wireframe`);
for (const f of ["screen-flows.md", "README.md"]) if (fs.existsSync(path.join(ux, f))) checkIds(rel(path.join(ux, f)), read(path.join(ux, f)));

// ---- prototypes
const inProto = new Map(); // SCR → file
if (fs.existsSync(protoDir)) {
  const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]));
  const all = walk(protoDir);
  for (const p of all.filter((p) => /\.(html|css|js)$/.test(p))) {
    const where = rel(p), txt = read(p);
    // offline: no remote resources (the SVG namespace string is not a fetch)
    for (const m of txt.matchAll(/https?:\/\/[^\s"'`)]+/g)) if (!/^http:\/\/www\.w3\.org\//.test(m[0])) bad(where, `remote URL ${m[0]} (prototypes must work offline from disk)`);
    if (/@import\s+url\(\s*["']?(?!\.)/.test(txt)) bad(where, "@import of a non-local stylesheet");
    // local references resolve
    for (const m of txt.matchAll(/\b(?:href|src)="([^"#?:]+)(?:[#?][^"]*)?"/g))
      // scripts build markup for the pages, so their links resolve from the prototypes folder
      if (!fs.existsSync(path.resolve(p.endsWith(".js") ? protoDir : path.dirname(p), m[1]))) bad(where, `broken local reference ${m[1]}`);
    if (!p.endsWith(".html")) continue;
    for (const m of txt.matchAll(/<section\b[^>]*>/g)) {
      const tag = m[0];
      const attr = (n) => tag.match(new RegExp(`\\b${n}="([^"]*)"`))?.[1];
      const scr = attr("data-scr");
      if (!scr) continue;
      if (!scrs.has(scr)) { bad(where, `data-scr ${scr} is not in the inventory`); continue; }
      if (!isR1(scrs.get(scr).release)) bad(where, `data-scr ${scr} is not an R1 screen`);
      inProto.set(scr, path.basename(p));
      const frList = (attr("data-fr") ?? "").split(",").map((s) => s.trim()).filter(Boolean);
      if (!frList.length) bad(where, `${scr}: data-fr missing`);
      for (const fr of frList) if (!frs.has(fr)) bad(where, `${scr}: unknown ${fr}`);
      for (const op of (attr("data-ops") ?? "").split(",").map((s) => s.trim()).filter(Boolean)) if (!ops.has(op)) bad(where, `${scr}: unknown operation ${op}`);
    }
  }
  for (const [file, list] of Object.entries(CORE_FLOWS)) {
    if (!fs.existsSync(path.join(protoDir, file))) { problems.push(`UNCOVERED prototype ${file} missing`); continue; }
    for (const id of list) if (inProto.get(id) !== file) problems.push(`UNCOVERED ${id} is a core-flow screen but has no <section data-scr> in ${file}`);
  }
}

const apps = [...new Set(r1.map(([id]) => id.split("-")[1]))];
const summary = `R1 screens: ${r1.length} · wireframed: ${r1.filter(([id]) => wireframed.has(id)).length} · in a prototype: ${r1.filter(([id]) => inProto.has(id)).length}`;
if (!checkOnly && wfFiles.length) {
  let md = `${summary}.\n\n| App | R1 screens | Wireframed | In a prototype |\n|---|---|---|---|\n`;
  for (const a of apps) {
    const ids = r1.filter(([id]) => id.split("-")[1] === a).map(([id]) => id);
    md += `| ${a} | ${ids.length} | ${ids.filter((i) => wireframed.has(i)).length} | ${ids.filter((i) => inProto.has(i)).length} |\n`;
  }
  writeMarker(path.join(ux, "README.md"), "ux-coverage", md);
}
for (const p of problems) console.log(p);
console.log(summary);
if (problems.length) { console.log(`UX COVERAGE PROBLEMS: ${problems.length}`); process.exit(1); }
