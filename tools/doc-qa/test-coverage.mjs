// D-08 test-case QA: checks docs/13-detailed-design/test-cases/TC-*.md against the format in
// test-cases/README.md and against the requirement catalog, then (unless --check-only) writes the
// coverage summary into test-cases/README.md. Exit 1 on any problem.
import fs from "node:fs";
import path from "node:path";
import { dd, read, rel, loadFRs, loadECs, loadNFRs, loadOperations, loadEvents, isR1, writeMarker } from "./catalog.mjs";

const checkOnly = process.argv.includes("--check-only");
const dir = path.join(dd, "test-cases");
const frs = loadFRs(), ecs = loadECs(), nfrs = loadNFRs(), ops = loadOperations(), events = loadEvents();
// Edge-agent AsyncAPI operations (CR-005) are contract names too: the keys under `operations:` in sync/*.asyncapi.yaml.
for (const f of fs.readdirSync(path.join(dd, "sync")).filter((f) => f.endsWith(".asyncapi.yaml"))) {
  const section = (read(path.join(dd, "sync", f)).split(/^operations:\s*$/m)[1] ?? "").split(/^\S/m)[0];
  for (const m of section.matchAll(/^ {2}([A-Za-z][A-Za-z0-9]*):\s*$/gm)) ops.set ? ops.set(m[1], { asyncapi: f }) : ops.add(m[1]);
}
const problems = [];
const bad = (where, msg) => problems.push(`${where}: ${msg}`);

const COLS = ["TC", "Covers", "EC", "Objective", "Level", "Technique", "Preconditions · data", "Steps", "Expected", "Contract", "Pri", "Sev", "Automation", "Env"];
const LEVELS = new Set(["Unit", "Integration", "Contract", "E2E", "Offline", "Idempotency", "Concurrency", "Security", "Performance", "Accessibility", "Localization", "Hardware", "UAT"]);
const TECH = ["Positive", "Negative", "Boundary", "Equivalence", "State transition", "Decision table", "Exploratory"];
const ENVS = ["Local", "CI", "Test", "Staging", "Hardware lab", "Pilot"];

const tcs = new Map();          // TC id → file
const acCovered = new Set();     // "FR-XXX-nnn AC-n"
const ecCovered = new Map();     // EC → [TC ids]
const nfrCovered = new Set();
const perFile = [];

const files = fs.existsSync(dir) ? fs.readdirSync(dir).filter((f) => /^TC-[A-Z]+\.md$/.test(f)).sort() : [];
for (const f of files) {
  const p = path.join(dir, f);
  const where0 = rel(p);
  const txt = read(p);
  if (!/Execution fields for every row: Actual result: — · Status: Not run · Last run: —/.test(txt)) bad(where0, "execution-fields line missing");
  let section = null, headerOk = false, count = 0;
  txt.split("\n").forEach((line, i) => {
    const where = `${where0}:${i + 1}`;
    const h = line.match(/^### ((?:N?FR)-[A-Z0-9]+-\d{3}) — /);
    if (h) {
      section = h[1]; headerOk = false;
      if (!frs.has(section) && !nfrs.has(section)) bad(where, `section ${section} is not a known FR/NFR`);
      return;
    }
    if (line.startsWith("| TC |")) {
      const cells = line.split("|").slice(1, -1).map((c) => c.trim());
      headerOk = cells.join("§") === COLS.join("§");
      if (!headerOk) bad(where, `table header must be: | ${COLS.join(" | ")} |`);
      return;
    }
    if (!line.startsWith("| TC-")) return;
    count++;
    const c = line.split("|").slice(1, -1).map((x) => x.trim());
    const id = c[0];
    if (c.length !== COLS.length) { bad(where, `${id}: ${c.length} cells, expected ${COLS.length} (a "|" inside a cell?)`); return; }
    if (!section) bad(where, `${id}: row outside an FR/NFR section`);
    c.forEach((v, k) => { if (!v) bad(where, `${id}: empty ${COLS[k]}`); });
    if (!/^TC-(NFR-[A-Z0-9]+|[A-Z]+)-\d{3}-\d{2}$/.test(id)) bad(where, `${id}: malformed TC ID`);
    if (tcs.has(id)) bad(where, `${id}: duplicate (also in ${tcs.get(id)})`);
    tcs.set(id, f);
    if (section && !id.startsWith(`TC-${section.replace(/^FR-/, "")}-`)) bad(where, `${id}: ID does not match section ${section}`);
    // Covers: "FR-ORD-002 AC-1 AC-3; FR-SYN-003 AC-2" or "NFR-PERF-001"
    for (const part of c[1].split(";").map((s) => s.trim()).filter(Boolean)) {
      const m = part.match(/^((?:N?FR)-[A-Z0-9]+-\d{3})((?:\s+AC-\d+)*)$/);
      if (!m) { bad(where, `${id}: Covers part "${part}" is not "FR-XXX-nnn AC-n …"`); continue; }
      const [, req, acs] = m;
      if (req.startsWith("NFR-")) { if (!nfrs.has(req)) bad(where, `${id}: unknown ${req}`); else nfrCovered.add(req); continue; }
      const fr = frs.get(req);
      if (!fr) { bad(where, `${id}: unknown ${req}`); continue; }
      for (const a of acs.match(/AC-\d+/g) ?? []) {
        if (!fr.acs.has(Number(a.slice(3)))) bad(where, `${id}: ${req} has no ${a}`);
        acCovered.add(`${req} ${a}`);
      }
    }
    if (c[2] !== "none")
      for (const e of c[2].split(/[,\s]+/).filter(Boolean)) {
        if (!/^EC-\d{3}$/.test(e) || !ecs.has(e)) bad(where, `${id}: unknown edge case "${e}"`);
        else ecCovered.set(e, [...(ecCovered.get(e) ?? []), id]);
      }
    for (const l of c[4].split(/\s*[·,/]\s*/)) if (!LEVELS.has(l)) bad(where, `${id}: unknown level "${l}"`);
    if (!TECH.some((t) => c[5].includes(t))) bad(where, `${id}: technique must name one of ${TECH.join(", ")}`);
    if (c[9] !== "UI-only") {
      const refs = [...c[9].matchAll(/`([^`]+)`/g)].map((m) => m[1]);
      if (!refs.length) bad(where, `${id}: Contract must name operationIds/events in backticks or be UI-only`);
      for (const r of refs) if (!ops.has(r) && !events.has(r)) bad(where, `${id}: unknown operation/event \`${r}\``);
    }
    if (!/^P[0-2]$/.test(c[10])) bad(where, `${id}: priority must be P0-P2`);
    if (!/^S[1-4]$/.test(c[11])) bad(where, `${id}: severity must be S1-S4`);
    if (!/^(To automate \([a-z0-9, ]+\)|Manual by design)$/.test(c[12])) bad(where, `${id}: automation must be "To automate (<suite>)" or "Manual by design"`);
    if (!ENVS.some((e) => c[13].includes(e))) bad(where, `${id}: environment must name one of ${ENVS.join(", ")}`);
  });
  perFile.push({ f, count });
}

// Coverage: every AC of every R1 P0/P1 FR, every R1 EC, every R1 NFR.
const byArea = new Map();
for (const [id, fr] of frs) {
  if (!isR1(fr.release) || !/^P[01]$/.test(fr.priority)) continue;
  const area = id.split("-")[1];
  const a = byArea.get(area) ?? { frs: 0, acs: 0, covered: 0 };
  a.frs++;
  for (const n of fr.acs) {
    a.acs++;
    if (acCovered.has(`${id} AC-${n}`)) a.covered++;
    else problems.push(`UNCOVERED ${id} AC-${n} (${fr.file})`);
  }
  byArea.set(area, a);
}
const r1ECs = [...ecs].filter(([, e]) => isR1(e.release));
for (const [id] of r1ECs) if (!ecCovered.has(id)) problems.push(`UNCOVERED ${id} (no TC names it in its EC cell)`);
const r1NFRs = [...nfrs].filter(([, n]) => isR1(n.release));
for (const [id] of r1NFRs) if (!nfrCovered.has(id)) problems.push(`UNCOVERED ${id} (no TC in TC-NFR.md)`);

const totalAC = [...byArea.values()].reduce((s, a) => s + a.acs, 0);
const coveredAC = [...byArea.values()].reduce((s, a) => s + a.covered, 0);
const summary = `Test cases: ${tcs.size} in ${files.length} files · R1 P0/P1 ACs covered: ${coveredAC}/${totalAC} · R1 edge cases covered: ${r1ECs.filter(([id]) => ecCovered.has(id)).length}/${r1ECs.length} · R1 NFRs covered: ${r1NFRs.filter(([id]) => nfrCovered.has(id)).length}/${r1NFRs.length}`;

if (!checkOnly && files.length) {
  let md = `${summary}.\n\n| Area | File | R1 P0/P1 FRs | ACs | ACs covered | Test cases |\n|---|---|---|---|---|---|\n`;
  for (const [area, a] of [...byArea].sort()) {
    const f = `TC-${area}.md`;
    const pf = perFile.find((x) => x.f === f);
    md += `| ${area} | ${pf ? `[${f}](${f})` : "—"} | ${a.frs} | ${a.acs} | ${a.covered} | ${pf?.count ?? 0} |\n`;
  }
  const nf = perFile.find((x) => x.f === "TC-NFR.md");
  md += `| NFR | ${nf ? "[TC-NFR.md](TC-NFR.md)" : "—"} | ${r1NFRs.length} NFRs | — | ${nfrCovered.size} | ${nf?.count ?? 0} |\n`;
  writeMarker(path.join(dir, "README.md"), "test-coverage", md);
}
for (const p of problems) console.log(p);
console.log(summary);
if (problems.length) { console.log(`TEST COVERAGE PROBLEMS: ${problems.length}`); process.exit(1); }
