// Design coverage (Phase 2): maps every R1 FR to the design artefacts that implement it and fails on gaps.
//   tables     — FR tags in COMMENT ON TABLE/COLUMN of data-model/sql/*.sql
//   operations — x-fr-ids of api/paths/*.yaml
//   events     — x-fr-ids of events/schemas/**/*.vN.json
//   protocol   — FR ids cited in sync/offline-sync-protocol.md
// Exceptions (UI-only, NFR-only, …) come from the "Coverage exceptions" table of docs/13-detailed-design/README.md.
// Writes docs/13-detailed-design/design-coverage.md and design-coverage.json (read by docqa --gen for the
// traceability matrix). Usage: node design-coverage.mjs [--check-only]
import fs from "node:fs";
import path from "node:path";
import YAML from "yaml";

const docs = path.resolve(import.meta.dirname, "../../docs");
const dd = path.join(docs, "13-detailed-design");
const checkOnly = process.argv.includes("--check-only");
const FR_RE = /\b(?:FR|NFR)-[A-Z]+-\d{3}\b/g;

// R1 FRs from the requirements catalog
const catalog = fs.readFileSync(path.join(docs, "04-requirements/README.md"), "utf8");
const r1 = new Map();
for (const m of catalog.matchAll(/^\|\s*\[?(FR-[A-Z]+-\d{3})\]?(?:\([^)]*\))?\s*\|\s*([^|]*?)\s*\|\s*(R\d)\s*\|/gm)) if (m[3] === "R1") r1.set(m[1], m[2]);

const add = (map, fr, x) => { if (!map.has(fr)) map.set(fr, new Set()); map.get(fr).add(x); };
const tables = new Map(), ops = new Map(), events = new Map(), proto = new Map();

// tables
const sqlDir = path.join(dd, "data-model/sql");
for (const f of fs.readdirSync(sqlDir).filter((f) => f.endsWith(".sql"))) {
  const sql = fs.readFileSync(path.join(sqlDir, f), "utf8");
  for (const m of sql.matchAll(/comment on (table|column)\s+([a-z_]+)\.("?[a-z_]+"?)(?:\.[a-z_]+)?\s+is\s+'((?:[^']|'')*)'/gi))
    for (const fr of m[4].match(FR_RE) ?? []) add(tables, fr, `${m[2]}.${m[3].replaceAll('"', "")}`);
}
// operations
const pathsDir = path.join(dd, "api/paths");
for (const f of fs.readdirSync(pathsDir).filter((f) => f.endsWith(".yaml"))) {
  const doc = YAML.parse(fs.readFileSync(path.join(pathsDir, f), "utf8")) || {};
  for (const item of Object.values(doc)) for (const op of Object.values(item ?? {}))
    if (op && typeof op === "object" && op.operationId) for (const fr of op["x-fr-ids"] ?? []) add(ops, fr, op.operationId);
}
// events
(function walk(d) {
  if (!fs.existsSync(d)) return;
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    const p = path.join(d, e.name);
    if (e.isDirectory()) walk(p);
    else if (/\.v\d+\.json$/.test(p)) {
      const s = JSON.parse(fs.readFileSync(p, "utf8"));
      const name = path.basename(p).replace(/\.v\d+\.json$/, "");
      for (const fr of s["x-fr-ids"] ?? []) add(events, fr, name);
    }
  }
})(path.join(dd, "events/schemas"));
// protocol sections
const protoFile = path.join(dd, "sync/offline-sync-protocol.md");
if (fs.existsSync(protoFile)) {
  let section = "";
  for (const line of fs.readFileSync(protoFile, "utf8").split("\n")) {
    const h = line.match(/^##\s+(\d+(?:\.\d+)?)/);
    if (h) section = h[1];
    for (const fr of line.match(FR_RE) ?? []) add(proto, fr, `§${section || "0"}`);
  }
}
// exceptions
const readme = fs.readFileSync(path.join(dd, "README.md"), "utf8");
const exSection = readme.split(/^## Coverage exceptions/m)[1]?.split(/^## /m)[0] ?? "";
const exceptions = new Map();
for (const m of exSection.matchAll(/^\|\s*(FR-[A-Z]+-\d{3})\s*\|\s*([^|]+?)\s*\|/gm)) exceptions.set(m[1], m[2]);

// evaluate
const rows = [];
const problems = [];
for (const [fr, title] of r1) {
  const t = [...(tables.get(fr) ?? [])].sort(), o = [...(ops.get(fr) ?? [])].sort(), e = [...(events.get(fr) ?? [])].sort(), p = [...(proto.get(fr) ?? [])].sort();
  const covered = t.length + o.length + e.length + p.length > 0;
  const ex = exceptions.get(fr);
  if (!covered && !ex) problems.push(`UNCOVERED ${fr} ${title}`);
  rows.push({ fr, title, tables: t, operations: o, events: e, protocol: p, exception: ex ?? null });
}
for (const fr of exceptions.keys()) if (!r1.has(fr)) problems.push(`EXCEPTION ${fr} is not an R1 FR`);
const unknown = new Set([...tables.keys(), ...ops.keys(), ...events.keys(), ...proto.keys()].filter((fr) => fr.startsWith("FR-") && !catalog.includes(fr)));
for (const fr of unknown) problems.push(`UNKNOWN ${fr} is referenced by a design artefact but is not in the requirements catalog`);

// operationIds named in design documents must exist in the contract
const allOps = new Set([...ops.values()].flatMap((x) => [...x]));
for (const f of fs.readdirSync(pathsDir).filter((f) => f.endsWith(".yaml"))) {
  const doc = YAML.parse(fs.readFileSync(path.join(pathsDir, f), "utf8")) || {};
  for (const item of Object.values(doc)) for (const op of Object.values(item ?? {})) if (op?.operationId) allOps.add(op.operationId);
}
const prefixes = [...new Set([...allOps].map((o) => o.split("_")[0]))].join("|");
(function walkMd(d) {
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    const p = path.join(d, e.name);
    if (e.isDirectory()) walkMd(p);
    else if (p.endsWith(".md") && !/api-guide\.md$|design-coverage\.md$/.test(p)) {
      const txt = fs.readFileSync(p, "utf8");
      for (const m of txt.matchAll(new RegExp("`((?:" + prefixes + ")_[a-z][A-Za-z0-9]*)`", "g")))
        if (!allOps.has(m[1])) problems.push(`UNKNOWN OPERATION ${m[1]} in ${path.relative(dd, p).replaceAll("\\", "/")}`);
    }
  }
})(dd);

// event names named in design documents must exist as schemas (wildcards like `cash.shift.*` are skipped;
// names listed in an event-catalog "Renames" row as baseline names are allowed)
const allEvents = new Set([...events.values()].flatMap((x) => [...x]));
(function walkEv(d) { for (const e of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, e.name);
  if (e.isDirectory()) walkEv(p); else if (/\.v\d+\.json$/.test(p)) allEvents.add(path.basename(p).replace(/\.v\d+\.json$/, "")); } })(path.join(dd, "events/schemas"));
const renamed = new Set((fs.readFileSync(path.join(dd, "events/event-catalog.md"), "utf8").split(/^## 6\./m)[1] ?? "").match(/[a-z_]+\.[a-z_]+\.[a-z_]+/g) ?? []);
const notEvents = new Set([
  ...(fs.readFileSync(path.join(docs, "04-requirements/permissions-matrix.md"), "utf8").match(/[a-z_]+\.[a-z_]+\.[a-z_]+/g) ?? []),
  ...(fs.readFileSync(path.join(dd, "data-model/sql/900_seed.sql"), "utf8").match(/[a-z_]+\.[a-z_]+\.[a-z_]+/g) ?? []),
]);
// schema.table.column names from the generated data dictionary
{ let tbl = "";
  for (const line of fs.readFileSync(path.join(dd, "data-model/data-dictionary.md"), "utf8").split("\n")) {
    const t = line.match(/^### `([a-z_]+\.[a-z_]+)`/); if (t) tbl = t[1];
    const c = line.match(/^\| `([a-z_]+)` \|/); if (c && tbl) notEvents.add(`${tbl}.${c[1]}`);
  } }
const CTX = "platform|org|iam|config|catalog|pricing|ordering|dining|kitchen|fulfillment|billing|payments|cash|customers|notifications|audit|integrations|sync|reporting";
(function walkMd2(d) {
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    const p = path.join(d, e.name);
    if (e.isDirectory()) walkMd2(p);
    else if (p.endsWith(".md") && !/event-catalog\.md$|design-coverage\.md$|data-dictionary\.md$|13-detailed-design[\\/]README\.md$/.test(p)) {
      // lines about R2/R3 scope may name events that are not designed yet
      const txt = fs.readFileSync(p, "utf8").split("\n").filter((l) => !/\bR[23]\b/.test(l)).join("\n");
      for (const m of txt.matchAll(new RegExp("`((?:" + CTX + ")\\.[a-z_]+\\.[a-z_]+)`", "g")))
        if (!allEvents.has(m[1]) && !renamed.has(m[1]) && !notEvents.has(m[1])) problems.push(`UNKNOWN EVENT ${m[1]} in ${path.relative(dd, p).replaceAll("\\", "/")}`);
    }
  }
})(dd);

const n = (k) => rows.filter((r) => r[k].length).length;
const summary = `R1 FRs: ${rows.length} · with a table: ${n("tables")} · with an operation: ${n("operations")} · with an event: ${n("events")} · in the sync protocol: ${n("protocol")} · exceptions: ${rows.filter((r) => r.exception).length} · uncovered: ${problems.filter((p) => p.startsWith("UNCOVERED")).length}`;

if (!checkOnly) {
  const cell = (xs, max = 6) => (xs.length ? xs.slice(0, max).map((x) => `\`${x}\``).join(" ") + (xs.length > max ? ` +${xs.length - max}` : "") : "—");
  let md = `# Design Coverage (generated)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2) · **Generated** by \`tools/doc-qa/design-coverage.mjs\` from FR tags in the DDL comments, \`x-fr-ids\` of operations and events, and FR references in the sync protocol. Do not edit by hand.

${summary}.

An R1 FR without any artefact must be listed in the [README coverage exceptions](README.md#coverage-exceptions) with a reason; otherwise QA fails.

| FR | Requirement | Tables | Operations | Events | Sync protocol | Exception |
|---|---|---|---|---|---|---|
`;
  for (const r of rows) md += `| <a id="${r.fr.toLowerCase()}"></a>${r.fr} | ${r.title.replaceAll("|", "\\|")} | ${cell(r.tables)} | ${cell(r.operations)} | ${cell(r.events)} | ${r.protocol.join(" ") || "—"} | ${r.exception ? r.exception.replaceAll("|", "\\|") : ""} |\n`;
  fs.writeFileSync(path.join(dd, "design-coverage.md"), md);
  fs.writeFileSync(path.join(dd, "design-coverage.json"), JSON.stringify(Object.fromEntries(rows.map((r) => [r.fr, { tables: r.tables.length, operations: r.operations.length, events: r.events.length, protocol: r.protocol.length, exception: !!r.exception }])), null, 1) + "\n");
}
for (const p of problems) console.log(p);
console.log(summary);
process.exit(problems.length ? 1 : 0);
