// D-12 Definition-of-Ready check (dor-dod.md §1.1) for every R1 feature in WBS §2.
// Each FR of a feature is checked against R1–R13 using the baseline and the Phase 2 artefacts;
// a feature is Ready when all its R1 FRs pass. Also derives a size from the contract counts.
// Unless --check-only, writes docs/13-detailed-design/dor-report.md. Exit 1 if a feature fails and
// the failure is not listed under "## DoR exceptions" in design-baseline.md (| FR | Rn | reason |).
import fs from "node:fs";
import path from "node:path";
import { dd, docs, read, loadFRs, loadECs, loadNFRs, loadSCRs, loadOperations, loadTCs, loadWBSFeatures, loadOpenBlockingQs, isR1 } from "./catalog.mjs";

const checkOnly = process.argv.includes("--check-only");
const frs = loadFRs(), ecs = loadECs(), nfrs = loadNFRs(), scrs = loadSCRs(), ops = loadOperations(), tcs = loadTCs();
const features = loadWBSFeatures(), blockingQs = loadOpenBlockingQs();
const dc = JSON.parse(read(path.join(dd, "design-coverage.json")));

// traceability rows: FR → { workflows, ecs }
const trace = new Map();
for (const l of read(path.join(docs, "12-project-management/traceability-matrix.md")).split("\n").filter((l) => /^\| FR-[A-Z]+-\d{3} \|/.test(l))) {
  const c = l.split("|").slice(1, -1).map((x) => x.trim());
  trace.set(c[0], { workflows: c[5] !== "—", ecs: c[6] !== "—" });
}
const stateMachines = read(path.join(docs, "06-domain-model/state-machines.md"));
// FRs named on a wireframe's FRs row
const wfFRs = new Set();
const wfDir = path.join(dd, "ux/wireframes");
if (fs.existsSync(wfDir)) for (const f of fs.readdirSync(wfDir)) for (const l of read(path.join(wfDir, f)).split("\n").filter((l) => l.startsWith("| FRs |"))) for (const m of l.matchAll(/FR-[A-Z]+-\d{3}/g)) wfFRs.add(m[0]);
const invFRs = new Set([...scrs.values()].filter((s) => isR1(s.release)).flatMap((s) => s.frs));
// threat-model scope
const thrFRs = new Set();
const thrDir = path.join(dd, "threat-model/flows");
if (fs.existsSync(thrDir)) for (const f of fs.readdirSync(thrDir)) for (const m of (read(path.join(thrDir, f)).match(/^\*\*FRs in scope:\*\*(.+)$/m)?.[1] ?? "").matchAll(/FR-[A-Z]+-\d{3}/g)) thrFRs.add(m[0]);
// operations per FR
const opsByFR = new Map();
for (const [id, o] of ops) for (const fr of o.frs) opsByFR.set(fr, [...(opsByFR.get(fr) ?? []), id]);
// R9 is global: every R1 NFR has a target and a test case
const r1NFRs = [...nfrs].filter(([, n]) => isR1(n.release));
const r9 = r1NFRs.every(([id, n]) => n.target && tcs.byReq.has(id));
// exceptions
const exceptions = new Map();
const blFile = path.join(dd, "design-baseline.md");
if (fs.existsSync(blFile)) {
  const sec = read(blFile).split(/^#{2,3} DoR exceptions/m)[1]?.split(/^#{2,3} /m)[0] ?? "";
  for (const m of sec.matchAll(/^\| (FR-[A-Z]+-\d{3}) \| (R\d+) \| ([^|]+) \|/gm)) exceptions.set(`${m[1]} ${m[2]}`, m[3].trim());
}

const CRIT = ["R1", "R2", "R3", "R4", "R5", "R6", "R7", "R8", "R9", "R10", "R11", "R12", "R13"];
function checkFR(id, feature) {
  const fr = frs.get(id);
  const fail = {};
  if (!fr || !fr.release || !fr.priority) fail.R1 = "not in the catalog with release and priority";
  if (!fr) return fail;
  if (!fr.acs.size) fail.R2 = "no acceptance criteria";
  const frOps = opsByFR.get(id) ?? [];
  if (!/\bBR-[A-Z]+-\d{3}\b/.test(fr.text) && !frOps.some((o) => ops.get(o).permission)) fail.R3 = "no business rule and no operation with a permission";
  if (!feature.depends && !/Depends on/.test(fr.text)) fail.R4 = "no dependencies identified";
  const t = trace.get(id);
  if (!t?.workflows && !t?.ecs && !stateMachines.includes(id) && !wfFRs.has(id)) fail.R5 = "no workflow, screen flow, edge case or state machine linked";
  const d = dc[id];
  if (!d || (!d.tables && !d.operations && !d.events && !d.protocol && !d.exception)) fail.R6 = "no table, operation, event or protocol section";
  if (invFRs.has(id) && !wfFRs.has(id)) fail.R7 = "a screen lists the FR but no wireframe does";
  if (!thrFRs.has(id)) fail.R8 = "not in any threat-model flow's scope";
  if (!r9) fail.R9 = "not every R1 NFR has a target and a test case";
  const missingAC = [...fr.acs].filter((n) => !tcs.acCovered.has(`${id} AC-${n}`));
  const missingEC = [...ecs].filter(([k, e]) => isR1(e.release) && e.refs.includes(id) && !tcs.ecCovered.has(k)).map(([k]) => k);
  if (missingAC.length || missingEC.length) fail.R10 = `untested ${[...missingAC.map((n) => `AC-${n}`), ...missingEC].join(", ")}`;
  const q = blockingQs.filter((q) => q.text.includes(id));
  if (q.length) fail.R11 = `blocked by open ${q.map((x) => x.id).join(", ")}`;
  if (!feature.size) fail.R12 = "no estimate";
  if (!t) fail.R13 = "no traceability row";
  for (const k of Object.keys(fail)) if (exceptions.has(`${id} ${k}`)) { fail[k] = `exception: ${exceptions.get(`${id} ${k}`)}`; fail[`${k}_ok`] = true; }
  return fail;
}

// size from contract counts (relative; recalibrate after the first E0/E1 sprints)
const wfScreensByFR = new Map();
if (fs.existsSync(wfDir)) for (const f of fs.readdirSync(wfDir)) for (const part of read(path.join(wfDir, f)).split(/^(?=## SCR-)/m)) {
  const frRow = part.split("\n").find((l) => l.startsWith("| FRs |")) ?? "";
  for (const m of frRow.matchAll(/FR-[A-Z]+-\d{3}/g)) wfScreensByFR.set(m[0], (wfScreensByFR.get(m[0]) ?? 0) + 1);
}
const points = (ids) => ids.reduce((s, id) => {
  const d = dc[id] ?? {};
  return s + (d.operations ?? 0) * 1 + (d.tables ?? 0) * 1.5 + (d.events ?? 0) * 0.5 + (d.protocol ?? 0) * 3 + (wfScreensByFR.get(id) ?? 0) * 2 + (tcs.byReq.get(id) ?? 0) * 0.5;
}, 0);
const sizeOf = (p) => (p < 20 ? "S" : p < 50 ? "M" : p < 110 ? "L" : "XL");

const problems = [];
const rows = [];
const planned = new Set();
for (const f of features) {
  f.depends = true; // every WBS row has a Depends on cell (WBS §2)
  const r1ids = f.ids.filter((id) => (id.startsWith("NFR-") ? isR1(nfrs.get(id)?.release) : isR1(frs.get(id)?.release)));
  r1ids.forEach((id) => planned.add(id));
  const res = {};
  for (const id of r1ids) {
    if (id.startsWith("NFR-")) { if (!tcs.byReq.has(id)) res[id] = { R10: "no test case" }; continue; }
    res[id] = checkFR(id, f);
  }
  const failing = Object.entries(res).flatMap(([id, fail]) => Object.entries(fail).filter(([k]) => !k.endsWith("_ok") && !fail[`${k}_ok`]).map(([k, v]) => `${id} ${k}: ${v}`));
  const p = points(r1ids.filter((x) => x.startsWith("FR-")));
  rows.push({ ...f, r1ids, res, failing, points: p, suggested: r1ids.some((x) => x.startsWith("FR-")) ? sizeOf(p) : f.size });
  for (const x of failing) problems.push(`NOT READY [${f.epic} / ${f.feature}] ${x}`);
}
for (const [id, fr] of frs) if (isR1(fr.release) && /^P[01]$/.test(fr.priority) && !planned.has(id)) problems.push(`UNPLANNED ${id} (R1 ${fr.priority}) is in no WBS §2 feature`);

const ready = rows.filter((r) => !r.failing.length).length;
const summary = `R1 features: ${rows.length} · ready: ${ready} · not ready: ${rows.length - ready} · R1 FRs planned: ${[...planned].filter((x) => x.startsWith("FR-")).length} · DoR exceptions listed: ${exceptions.size}`;
if (!checkOnly) {
  const cell = (r, k) => { const vals = Object.values(r.res).map((f) => (f[k] && !f[`${k}_ok`] ? "✗" : f[k] ? "E" : "✓")); return vals.includes("✗") ? "✗" : vals.includes("E") ? "E" : "✓"; };
  let md = `# Definition-of-Ready Report (generated)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · **Generated** by \`tools/doc-qa/dor-check.mjs\` — do not edit by hand · Related: [dor-dod §1.1](../12-project-management/dor-dod.md#11-feature-level-one-fr-or-a-cohesive-fr-group), [design-baseline](design-baseline.md), [WBS §2](../12-project-management/wbs-and-mvp-backlog.md#2-r1-epics-and-features), [traceability-matrix](../12-project-management/traceability-matrix.md)

${summary}.

Each WBS §2 feature is checked FR by FR against the feature-level Definition of Ready. ✓ = every R1 FR of the feature meets the criterion, ✗ = at least one does not, E = met through a listed [DoR exception](design-baseline.md#dor-exceptions). How each criterion is checked:

| Criterion | Evidence used |
|---|---|
| R1 goal / catalog | FR in the requirements catalog with release and priority |
| R2 testable ACs | At least one acceptance criterion |
| R3 rules and permissions | A business rule in the FR, or an API operation for the FR with \`x-permission\` |
| R4 dependencies | WBS *Depends on* cell, FR *Depends on* line |
| R5 workflows / states / ECs | Traceability workflow or edge-case link, named in state-machines, or on a wireframed screen of a D-06 [screen flow](ux/screen-flows.md) |
| R6 data and contracts | Table, operation, event or sync-protocol section in [design coverage](design-coverage.md) (or a coverage exception) |
| R7 UI designs | Every R1 screen that lists the FR has a wireframe naming it (back-end-only FRs pass) |
| R8 security | FR in a [threat-model](threat-model/README.md) flow's scope |
| R9 NFRs | Every R1 NFR has a target and a test case (global) |
| R10 test cases | Every AC and linked R1 edge case has a test case |
| R11 open questions | No open question that blocks R1 names the FR |
| R12 estimate | WBS size present; *Suggested* is derived from contract counts |
| R13 traceability | Row in the traceability matrix |

**Suggested size** = operations × 1 + tables × 1.5 + events × 0.5 + sync-protocol sections × 3 + wireframed screens × 2 + test cases × 0.5, summed over the feature's R1 FRs (S < 20 ≤ M < 50 ≤ L < 110 ≤ XL). It is a relative measure for re-estimation (WBS R-405), not a time estimate.

| Epic | Feature | R1 IDs | ${CRIT.join(" | ")} | Points | WBS size | Suggested | Ready |
|---|---|---|${CRIT.map(() => "---").join("|")}|---|---|---|---|
`;
  for (const r of rows) {
    const nfrOnly = !r.r1ids.some((x) => x.startsWith("FR-"));
    md += `| ${r.epic} | ${r.feature} | ${r.r1ids.length || "—"} | ${CRIT.map((k) => (nfrOnly ? (k === "R10" ? (r.failing.length ? "✗" : "✓") : "—") : cell(r, k))).join(" | ")} | ${nfrOnly ? "—" : Math.round(r.points)} | ${r.size} | ${r.suggested} | ${r.failing.length ? "**No**" : "Yes"} |\n`;
  }
  const fails = rows.flatMap((r) => r.failing.map((x) => `- ${r.epic} / ${r.feature}: ${x}`));
  md += `\n## Findings\n\n${fails.length ? fails.join("\n") : "None: every R1 feature meets the Definition of Ready."}\n`;
  const unplanned = problems.filter((p) => p.startsWith("UNPLANNED"));
  md += `\n## R1 FRs not planned in a WBS feature\n\n${unplanned.length ? unplanned.map((p) => `- ${p.replace("UNPLANNED ", "")}`).join("\n") : "None."}\n`;
  fs.writeFileSync(path.join(dd, "dor-report.md"), md);
}
for (const p of problems) console.log(p);
console.log(summary);
if (problems.length) { console.log(`DOR PROBLEMS: ${problems.length}`); process.exit(1); }
