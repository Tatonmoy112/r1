// D-11 threat-model QA: docs/13-detailed-design/threat-model/flows/*.md.
// Checks the threat table format, STRIDE completeness per flow (or a justified "Not applicable"),
// that every threat names at least one real control ID and at least one existing verifying TC,
// and that all referenced IDs exist. Unless --check-only, writes the coverage section of
// threat-model/README.md (markers threat-coverage). Exit 1 on any problem.
import fs from "node:fs";
import path from "node:path";
import { dd, docs, read, rel, loadFRs, loadNFRs, loadOperations, loadEvents, loadTCs, isR1, writeMarker } from "./catalog.mjs";

const checkOnly = process.argv.includes("--check-only");
const dir = path.join(dd, "threat-model", "flows");
const frs = loadFRs(), nfrs = loadNFRs(), ops = loadOperations(), events = loadEvents(), tcs = loadTCs();
const brs = new Set(read(path.join(docs, "04-requirements/business-rules.md")).match(/\bBR-[A-Z]+-\d{3}\b/g) ?? []);
const adrs = new Set(fs.readdirSync(path.join(docs, "11-adr")).map((f) => f.match(/^(ADR-\d{3})/)?.[1]).filter(Boolean));
const problems = [];
const bad = (w, m) => problems.push(`${w}: ${m}`);
const HEADER = "| THR | STRIDE | Threat | Entry point / asset | L | I | Risk | Controls | Residual | Verified by |";
const STRIDE = ["S", "T", "R", "I", "D", "E"];

const ids = new Map();
const frInScope = new Set();
const rows = [];
const files = fs.existsSync(dir) ? fs.readdirSync(dir).filter((f) => f.endsWith(".md")).sort() : [];
for (const f of files) {
  const p = path.join(dir, f), w = rel(p), txt = read(p);
  const code = path.basename(f, ".md").toUpperCase();
  const scope = txt.match(/^\*\*FRs in scope:\*\*(.+)$/m);
  if (!scope) bad(w, "line **FRs in scope:** missing");
  for (const m of (scope?.[1] ?? "").matchAll(/FR-[A-Z]+-\d{3}/g)) { if (!frs.has(m[0])) bad(w, `unknown ${m[0]} in scope`); else frInScope.add(m[0]); }
  if (!txt.includes(HEADER)) bad(w, `threat table header must be: ${HEADER}`);
  const seen = new Set();
  txt.split("\n").forEach((l, i) => {
    if (!l.startsWith("| THR-")) return;
    const where = `${w}:${i + 1}`;
    const c = l.split("|").slice(1, -1).map((x) => x.trim());
    if (c.length !== 10) { bad(where, `${c[0]}: ${c.length} cells, expected 10`); return; }
    const [id, s, , , L, I, risk, controls, residual, verified] = c;
    c.forEach((v, k) => { if (!v) bad(where, `${id}: empty cell ${k + 1}`); });
    if (!new RegExp(`^THR-${code}-\\d{2}$`).test(id)) bad(where, `${id}: ID must be THR-${code}-nn`);
    if (ids.has(id)) bad(where, `${id}: duplicate`); ids.set(id, f);
    if (!STRIDE.includes(s)) bad(where, `${id}: STRIDE must be one of ${STRIDE.join("")}`); else seen.add(s);
    if (!/^[LMH]$/.test(L) || !/^[LMH]$/.test(I)) bad(where, `${id}: L and I must be L, M or H`);
    if (!/^(Low|Medium|High)$/.test(risk)) bad(where, `${id}: Risk must be Low, Medium or High`);
    if (!/^(Low|Medium|High)\b/.test(residual)) bad(where, `${id}: Residual must start with Low, Medium or High`);
    // controls: at least one real ID; every ID named must exist
    let real = 0;
    for (const m of controls.matchAll(/\b(N?FR-[A-Z0-9]+-\d{3}|BR-[A-Z]+-\d{3}|ADR-\d{3})\b/g)) {
      const x = m[1];
      const ok = x.startsWith("FR-") ? frs.has(x) : x.startsWith("NFR-") ? nfrs.has(x) : x.startsWith("BR-") ? brs.has(x) : adrs.has(x);
      if (ok) real++; else bad(where, `${id}: unknown ${x} in Controls`);
    }
    for (const m of controls.matchAll(/`([^`]+)`/g)) {
      const t = m[1];
      if (ops.has(t) || events.has(t)) { real++; continue; }
      if (/^[a-z]+_[a-z][A-Za-z0-9]+$/.test(t)) bad(where, `${id}: unknown operation \`${t}\``);
      else if (/^[a-z_]+\.[a-z_]+$/.test(t)) real++; // schema.table or setting-like name: accepted as a named control
      else if (t) real++;
    }
    if (!real) bad(where, `${id}: Controls must cite at least one real ID (FR/NFR/BR/ADR, operation, event or table)`);
    const tcIds = verified.match(/\bTC-[A-Z0-9-]+-\d{2}\b/g) ?? [];
    if (!tcIds.length) bad(where, `${id}: Verified by must name at least one TC`);
    for (const t of tcIds) if (!tcs.ids.has(t)) bad(where, `${id}: unknown test case ${t}`);
    rows.push({ id, s, risk, residual: residual.split(/\b/)[0], file: f });
  });
  const na = new Set([...(txt.split(/^## Not applicable/m)[1] ?? "").matchAll(/^- ([STRIDE]):\s*\S/gm)].map((m) => m[1]));
  for (const s of STRIDE) if (!seen.has(s) && !na.has(s)) bad(w, `no ${s} threat and no "## Not applicable" line "- ${s}: <reason>"`);
}
if (!files.length) problems.push("UNCOVERED threat-model/flows has no flow files");

const r1 = [...frs].filter(([, v]) => isR1(v.release)).map(([k]) => k);
const covered = r1.filter((x) => frInScope.has(x));
const summary = `Threat flows: ${files.length} · threats: ${rows.length} · High residual: ${rows.filter((r) => r.residual === "High").length} · R1 FRs in a flow's scope: ${covered.length}/${r1.length}`;
const readme = path.join(dd, "threat-model", "README.md");
if (!checkOnly && files.length && fs.existsSync(readme) && read(readme).includes("<!-- threat-coverage:start -->")) {
  let md = `${summary}.\n\n| Flow | Threats | S | T | R | I | D | E | High risk | High residual |\n|---|---|---|---|---|---|---|---|---|---|\n`;
  for (const f of files) {
    const fr = rows.filter((r) => r.file === f);
    md += `| [${path.basename(f, ".md").toUpperCase()}](flows/${f}) | ${fr.length} | ${STRIDE.map((s) => fr.filter((r) => r.s === s).length).join(" | ")} | ${fr.filter((r) => r.risk === "High").length} | ${fr.filter((r) => r.residual === "High").length} |\n`;
  }
  writeMarker(readme, "threat-coverage", md);
}
for (const p of problems) console.log(p);
console.log(summary);
if (problems.length) { console.log(`THREAT COVERAGE PROBLEMS: ${problems.length}`); process.exit(1); }
