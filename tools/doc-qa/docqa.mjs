// Documentation QA + generators.
// Usage: node docqa.mjs <docsDir> [--gen]
import fs from "node:fs";
import path from "node:path";

const root = path.resolve(process.argv[2]);
const GEN = process.argv.includes("--gen");
const rel = (p) => path.relative(root, p).replaceAll("\\", "/");

const files = [];
(function walk(d) {
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    const p = path.join(d, e.name);
    if (e.isDirectory()) walk(p); else if (p.endsWith(".md")) files.push(p);
  }
})(root);
const text = Object.fromEntries(files.map((f) => [f, fs.readFileSync(f, "utf8")]));
const problems = [];
const warn = (msg) => problems.push(msg);

// ---------- 1. Relative links ----------
let linkCount = 0;
for (const f of files) {
  const t = text[f].replace(/```[\s\S]*?```/g, "");
  for (const m of t.matchAll(/\]\(([^)\s]+)\)/g)) {
    let target = m[1];
    if (/^(https?:|mailto:|#)/.test(target)) continue;
    target = target.split("#")[0];
    if (!target) continue;
    linkCount++;
    const abs = path.resolve(path.dirname(f), decodeURIComponent(target));
    if (!fs.existsSync(abs)) warn(`BROKEN LINK ${rel(f)} -> ${m[1]}`);
  }
}

// ---------- 2. Catalog ----------
const catalogFile = path.join(root, "04-requirements", "README.md");
const catalog = new Map(); // FR id -> {title, relz, pri}
for (const m of text[catalogFile].matchAll(/^\| (FR-[A-Z]+-\d{3}) \| (.+?) \| (R\d) \| (P\d\*?) \|/gm))
  catalog.set(m[1], { title: m[2], relz: m[3], pri: m[4] });
const nfr = new Set([...text[catalogFile].matchAll(/^\| (NFR-[A-Z0-9]+-\d{3}) \|/gm)].map((m) => m[1]));

// ---------- 3. FR headings ----------
const frDefs = new Map(); // id -> [files]
const funcDir = path.join(root, "04-requirements", "functional");
for (const f of files.filter((f) => f.startsWith(funcDir))) {
  for (const m of text[f].matchAll(/^###\s+(FR-[A-Z]+-\d{3})\b/gm)) {
    if (!frDefs.has(m[1])) frDefs.set(m[1], []);
    frDefs.get(m[1]).push(f);
  }
}
for (const id of catalog.keys()) {
  const d = frDefs.get(id);
  if (!d) warn(`FR MISSING SPEC ${id}`);
  else if (d.length > 1) warn(`FR DUPLICATE SPEC ${id} in ${d.map(rel).join(", ")}`);
}
for (const id of frDefs.keys()) if (!catalog.has(id)) warn(`FR NOT IN CATALOG (heading) ${id} in ${frDefs.get(id).map(rel).join(", ")}`);

// ---------- 4. References to unknown FR / NFR ----------
for (const f of files) {
  for (const m of text[f].matchAll(/\b(FR-[A-Z]+-\d{3})\b/g)) if (!catalog.has(m[1])) warn(`UNKNOWN FR REF ${m[1]} in ${rel(f)}`);
  for (const m of text[f].matchAll(/\b(NFR-[A-Z0-9]+-\d{3})\b/g)) if (!nfr.has(m[1])) warn(`UNKNOWN NFR REF ${m[1]} in ${rel(f)}`);
}
// NFR spec headings
const nfrFile = path.join(root, "04-requirements", "non-functional.md");
if (text[nfrFile]) for (const id of nfr) if (!new RegExp(`^#+ .*${id}\\b`, "m").test(text[nfrFile])) warn(`NFR MISSING SPEC ${id}`);

// ---------- 5. BR definitions ----------
const brDefs = new Map(); // id -> {file, rule, appliesTo, tag}
for (const f of files.filter((f) => f.startsWith(funcDir))) {
  for (const m of text[f].matchAll(/^\|\s*(BR-[A-Z]+-\d{3})\s*\|([^\n]*)$/gm)) {
    const cells = m[2].split("|").map((s) => s.trim());
    if (brDefs.has(m[1])) warn(`BR DUPLICATE ${m[1]} in ${rel(f)} and ${rel(brDefs.get(m[1]).file)}`);
    else brDefs.set(m[1], { file: f, rule: cells[0], tag: cells[1] || "", applies: cells[2] || "" });
  }
}
for (const f of files) for (const m of text[f].matchAll(/\b(BR-[A-Z]+-\d{3})\b/g))
  if (!brDefs.has(m[1])) warn(`UNDEFINED BR REF ${m[1]} in ${rel(f)}`);

// ---------- 6. EC ----------
const ecFile = path.join(root, "10-quality", "edge-cases.md");
const ecRows = new Map(); // EC -> row text
if (text[ecFile]) for (const m of text[ecFile].matchAll(/^\|\s*(EC-\d{3})\s*\|([^\n]*)$/gm)) {
  if (ecRows.has(m[1])) warn(`EC DUPLICATE ${m[1]}`);
  ecRows.set(m[1], m[2]);
}
for (const [ec, row] of ecRows) if (!/FR-|NFR-/.test(row)) warn(`EC WITHOUT FR/NFR LINK ${ec}`);
for (const f of files) for (const m of text[f].matchAll(/\b(EC-\d{3})\b/g)) if (ecRows.size && !ecRows.has(m[1])) warn(`UNDEFINED EC REF ${m[1]} in ${rel(f)}`);

// ---------- 7. Q / R / ADR ----------
const qFile = path.join(root, "12-project-management", "open-questions.md");
const rFile = path.join(root, "12-project-management", "risk-register.md");
const defsIn = (file, re) => new Set(text[file] ? [...text[file].matchAll(re)].map((m) => m[1]) : []);
const qDefs = defsIn(qFile, /^\|\s*(Q-\d{3})\s*\|/gm);
const rDefs = defsIn(rFile, /^\|\s*(R-\d{3})\s*\|/gm);
const qRefs = new Map(), rRefs = new Map();
for (const f of files) {
  for (const m of text[f].matchAll(/\b(Q-\d{3})\b/g)) { if (!qRefs.has(m[1])) qRefs.set(m[1], new Set()); qRefs.get(m[1]).add(rel(f)); }
  for (const m of text[f].matchAll(/(?<![A-Z]-)\b(R-\d{3})\b/g)) { if (!rRefs.has(m[1])) rRefs.set(m[1], new Set()); rRefs.get(m[1]).add(rel(f)); }
}
for (const [q, fs_] of qRefs) if (!qDefs.has(q)) warn(`UNDEFINED Q ${q} in ${[...fs_].join(", ")}`);
for (const [r, fs_] of rRefs) if (!rDefs.has(r)) warn(`UNDEFINED R ${r} in ${[...fs_].join(", ")}`);
const adrFiles = fs.existsSync(path.join(root, "11-adr")) ? fs.readdirSync(path.join(root, "11-adr")) : [];
for (const f of files) for (const m of text[f].matchAll(/\bADR-(\d{3})\b/g))
  if (!adrFiles.some((a) => a.startsWith(`ADR-${m[1]}-`))) warn(`MISSING ADR FILE ADR-${m[1]} (ref in ${rel(f)})`);

// ---------- 8. Assumptions without Q/R ----------
for (const f of files) {
  const lines = text[f].split("\n");
  lines.forEach((ln, i) => {
    if (/\[(Assumption|Open)\b/.test(ln) && !/`\[(Open|Assumption)|\[Assumption\]\/\[Open\]/.test(ln) && !/\b(Q|R)-\d{3}\b/.test(ln) && !/^\|\s*\*\*\[(Assumption|Open)\]\*\*/.test(ln) && !/Tag \| Meaning|Every \[/.test(ln))
      warn(`UNTRACKED ${ln.includes("[Open") ? "OPEN" : "ASSUMPTION"} ${rel(f)}:${i + 1}`);
  });
}

// ---------- 8b. Stage 3: answered questions must not stay Open ----------
{
  const { answers } = await import("./answers.mjs");
  const qt = text[qFile] || "";
  // answered = primaries in answers + members whose status says "Answered"
  const answered = new Set(Object.keys(answers));
  for (const m of qt.matchAll(/^\|\s*(Q-\d{3})\s*\|[^\n]*\|\s*Answered[^|]*\|\s*$/gm)) answered.add(m[1]);
  for (const id of Object.keys(answers)) if (!new RegExp(`^\\| 2026-12-21 \\| ${id} \\|`, "m").test(qt)) warn(`ANSWER LOG MISSING ${id}`);
  for (const f of files) {
    if (f === qFile) continue;
    text[f].split("\n").forEach((ln, i) => {
      for (const m of ln.matchAll(/\[(Open|Assumption)[^\]]*?\b(Q-\d{3})\b[^\]]*\]/g))
        if (answered.has(m[2])) warn(`STALE ${m[1].toUpperCase()} TAG FOR ANSWERED ${m[2]} ${rel(f)}:${i + 1}`);
    });
  }
}

// ---------- 9. Generators ----------
if (GEN) {
  const wfDir = path.join(root, "05-workflows");
  const wfFiles = files.filter((f) => f.startsWith(wfDir) && !f.endsWith("README.md"));
  const archFiles = files.filter((f) => f.includes(`${path.sep}07-architecture${path.sep}`) || f.includes(`${path.sep}11-adr${path.sep}ADR-`));
  const scrFile = path.join(root, "09-ui-ux", "app-and-screen-inventory.md");
  const scrRows = text[scrFile] ? [...text[scrFile].matchAll(/^\|\s*(SCR-[A-Z]+-\d{3})\s*\|([^\n]*)$/gm)] : [];
  const mentions = (fileList, id) => fileList.filter((f) => new RegExp(`\\b${id}\\b`).test(text[f]));
  const link = (from, f, label) => `[${label}](${path.relative(from, f).replaceAll("\\", "/")})`;
  const tmDir = path.join(root, "12-project-management");
  // Phase 2 design coverage (tools/doc-qa/design-coverage.mjs writes design-coverage.json)
  const dcFile = path.join(root, "13-detailed-design", "design-coverage.json");
  const dc = fs.existsSync(dcFile) ? JSON.parse(fs.readFileSync(dcFile, "utf8")) : {};
  const designCell = (id) => {
    const d = dc[id];
    if (!d) return "—";
    const parts = [d.tables && `T${d.tables}`, d.operations && `O${d.operations}`, d.events && `E${d.events}`, d.protocol && `S${d.protocol}`].filter(Boolean).join(" ");
    return `[${parts || "exception"}](../13-detailed-design/design-coverage.md#${id.toLowerCase()})`;
  };
  // Phase 2 test cases (D-08): Covers cells of TC rows in 13-detailed-design/test-cases/TC-*.md
  const tcDir = path.join(root, "13-detailed-design", "test-cases");
  const tcCount = new Map(); // FR/NFR id → { n, file }
  if (fs.existsSync(tcDir))
    for (const f of fs.readdirSync(tcDir).filter((f) => /^TC-[A-Z]+\.md$/.test(f)))
      for (const ln of fs.readFileSync(path.join(tcDir, f), "utf8").split("\n").filter((l) => l.startsWith("| TC-")))
        for (const m of new Set((ln.split("|")[2] ?? "").match(/\bN?FR-[A-Z0-9]+-\d{3}\b/g) ?? []))
          tcCount.set(m, { n: (tcCount.get(m)?.n ?? 0) + 1, file: tcCount.get(m)?.file ?? f });
  const tcCell = (id) => { const t = tcCount.get(id); return t ? `[${t.n}](../13-detailed-design/test-cases/${t.file})` : "—"; };
  const rows = [];
  for (const [id, c] of catalog) {
    const spec = frDefs.get(id)?.[0];
    const wf = mentions(wfFiles, id).map((f) => link(tmDir, f, path.basename(f, ".md").slice(0, 2))).join(" ");
    const ec = [...ecRows].filter(([, row]) => new RegExp(`\\b${id}\\b`).test(row)).map(([e]) => e).join(", ");
    const arch = mentions(archFiles, id).map((f) => { const b = path.basename(f, ".md"); return link(tmDir, f, b.startsWith("ADR-") ? b.slice(0, 7) : b); }).join(" ");
    const scr = scrRows.filter((m) => new RegExp(`\\b${id}\\b`).test(m[2])).map((m) => m[1]).join(", ");
    rows.push(`| ${id} | ${c.title} | ${c.relz} | ${c.pri} | ${spec ? link(tmDir, spec, path.basename(spec, ".md")) : "**MISSING**"} | ${wf || "—"} | ${ec || "—"} | ${arch || "—"} | ${scr || "—"} | ${designCell(id)} | ${tcCell(id)} | — |`);
  }
  const covered = (col) => rows.filter((r) => r.split(" | ")[col] !== "—").length;
  const r1 = [...catalog.values()].filter((c) => c.relz === "R1").length;
  const tm = `# Requirements Traceability Matrix

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · **Generated** from the docs by the doc-QA script (do not edit by hand; regenerate after changes) · Related: [requirements catalog](../04-requirements/README.md), [edge-cases](../10-quality/edge-cases.md), [test-strategy](../10-quality/test-strategy.md), [delivery-lifecycle](delivery-lifecycle.md)

Each requirement is traced forward to its workflows, edge cases, architecture/ADR coverage and screens. During stages 2–8 of each feature the **Test cases** and **Code / PR** columns are filled in (test cases are written in stage 2 *Document*; code links are added in stage 4 *Execute*; verification evidence in stage 8 *Verify*).

**Coverage summary (generated):** ${catalog.size} FRs (${r1} in R1) · with spec: ${[...catalog.keys()].filter((k) => frDefs.has(k)).length} · referenced by a workflow: ${covered(5)} · by an edge case: ${covered(6)} · by architecture/ADR: ${covered(7)} · by a screen: ${covered(8)} · R1 FRs with design artefacts: ${covered(9)} · with test cases: ${covered(10)}.

Workflow links are labeled by workflow number (01–12, see [workflows index](../05-workflows/README.md)). **Design** (Phase 2, R1 only) counts the artefacts implementing the FR: T = tables, O = API operations, E = events, S = sync-protocol sections; it links to [design-coverage](../13-detailed-design/design-coverage.md). **Test cases** counts the D-08 test cases whose *Covers* cell names the requirement and links to its [test-case file](../13-detailed-design/test-cases/README.md).

| FR | Requirement | Rel | Pri | Spec | Workflows | Edge cases | Architecture / ADR | Screens | Design | Test cases | Code / PR |
|---|---|---|---|---|---|---|---|---|---|---|---|
${rows.join("\n")}

## Non-functional requirements

| NFR | Spec | Referenced by (architecture / ADR / quality) | Test cases |
|---|---|---|---|
${[...nfr].map((n) => `| ${n} | [non-functional](../04-requirements/non-functional.md) | ${files.filter((f) => (f.includes("07-architecture") || f.includes("11-adr") || f.includes("10-quality")) && new RegExp(`\\b${n}\\b`).test(text[f])).map((f) => link(tmDir, f, path.basename(f, ".md").replace(/^(ADR-\\d{3}).*/, "$1"))).join(" ") || "—"} | ${tcCell(n)} |`).join("\n")}
`;
  fs.writeFileSync(path.join(tmDir, "traceability-matrix.md"), tm);

  const brDir = path.join(root, "04-requirements");
  const byArea = new Map();
  for (const [id, b] of brDefs) { const a = id.split("-")[1]; if (!byArea.has(a)) byArea.set(a, []); byArea.get(a).push([id, b]); }
  let br = `# Business Rules Index

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · **Generated** index of all business rules defined in the [functional requirement files](functional/) (do not edit by hand; edit the rule in its FR file and regenerate) · Related: [requirements catalog](README.md), [permissions-matrix](permissions-matrix.md)

Business rules are owned by the FR file of their area; this index lets reviewers and testers see every rule in one place. **Total rules: ${brDefs.size}.**
`;
  for (const [a, list] of [...byArea].sort()) {
    br += `\n## BR-${a}\n\n| ID | Rule | Tag | Applies to | Defined in |\n|---|---|---|---|---|\n`;
    for (const [id, b] of list) br += `| ${id} | ${b.rule} | ${b.tag} | ${b.applies} | [${path.basename(b.file, ".md")}](${path.relative(brDir, b.file).replaceAll("\\", "/")}) |\n`;
  }
  fs.writeFileSync(path.join(brDir, "business-rules.md"), br);
  console.log("generated traceability-matrix.md and business-rules.md");
}

// ---------- Report ----------
console.log(`files: ${files.length}, relative links checked: ${linkCount}, catalog FRs: ${catalog.size}, NFRs: ${nfr.size}, BRs: ${brDefs.size}, ECs: ${ecRows.size}, Q defs: ${qDefs.size}, R defs: ${rDefs.size}`);
const grouped = {};
for (const p of problems) { const k = p.split(" ").slice(0, 2).join(" "); (grouped[k] ||= []).push(p); }
for (const [k, list] of Object.entries(grouped)) { console.log(`\n== ${k} (${list.length})`); list.slice(0, 60).forEach((p) => console.log("  " + p)); if (list.length > 60) console.log(`  … ${list.length - 60} more`); }
console.log(`\nTOTAL PROBLEMS: ${problems.length}`);
