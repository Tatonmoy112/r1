// Shared loaders for the Wave B QA scripts (ux-coverage, test-coverage, contrast-check).
// Every loader reads the baseline or the Wave A contracts; nothing here writes files.
import fs from "node:fs";
import path from "node:path";
import YAML from "yaml";

export const docs = path.resolve(import.meta.dirname, "../../docs");
export const dd = path.join(docs, "13-detailed-design");
export const read = (p) => fs.readFileSync(p, "utf8");
export const rel = (p) => path.relative(docs, p).replaceAll("\\", "/");

/** FR catalog: id → { title, release, priority, acs:Set<number>, file } */
export function loadFRs() {
  const frs = new Map();
  const dir = path.join(docs, "04-requirements/functional");
  for (const f of fs.readdirSync(dir).filter((f) => f.endsWith(".md"))) {
    let cur = null;
    for (const line of read(path.join(dir, f)).split("\n")) {
      const h = line.match(/^### (FR-[A-Z]+-\d{3}) — (.+)$/);
      if (h) { cur = { title: h[2].trim(), release: "", priority: "", acs: new Set(), file: f, text: "" }; frs.set(h[1], cur); continue; }
      if (line.startsWith("## ")) cur = null;
      if (!cur) continue;
      cur.text += line + "\n";
      const r = line.match(/^`Release: (R[0-9][^·`]*?) · Priority: (P[0-9])/);
      if (r) { cur.release = r[1].trim(); cur.priority = r[2]; }
      const ac = line.match(/^ {2}- AC-(\d+)(?: \(CAND-\d+\))?:/);
      if (ac) cur.acs.add(Number(ac[1]));
    }
  }
  return frs;
}

const tableRows = (txt, idRe) =>
  txt.split("\n").filter((l) => idRe.test(l)).map((l) => l.split("|").slice(1, -1).map((c) => c.trim()));

/** Edge cases: id → { refs:[FR/NFR ids in order], release, priority } */
export function loadECs() {
  const ecs = new Map();
  for (const c of tableRows(read(path.join(docs, "10-quality/edge-cases.md")), /^\| EC-\d{3} \|/)) {
    const refs = [...c[3].matchAll(/\b(N?FR-[A-Z0-9]+-\d{3})\b/g)].map((m) => m[1]);
    ecs.set(c[0], { refs: [...new Set(refs)], release: c[c.length - 1], priority: c[c.length - 2] });
  }
  return ecs;
}

/** NFRs: id → { title, release } */
export function loadNFRs() {
  const nfrs = new Map();
  for (const c of tableRows(read(path.join(docs, "04-requirements/non-functional.md")), /^\| NFR-[A-Z0-9]+-\d{3} \|/))
    if (!nfrs.has(c[0])) nfrs.set(c[0], { title: c[1], target: c[2], release: c[c.length - 1] });
  return nfrs;
}

/** Screens: id → { title, roles, frs:[], release } */
export function loadSCRs() {
  const scrs = new Map();
  for (const c of tableRows(read(path.join(docs, "09-ui-ux/app-and-screen-inventory.md")), /^\| SCR-[A-Z]+-\d{3} \|/))
    scrs.set(c[0], { title: c[1], roles: c[3], frs: [...c[4].matchAll(/FR-[A-Z]+-\d{3}/g)].map((m) => m[0]), release: c[5] });
  return scrs;
}
export const isR1 = (release) => /\bR1\b/.test(release ?? "");

/** Permissions from permissions-matrix (same parsing as build-openapi.mjs) plus pseudo-permissions. */
export function loadPermissions() {
  const perms = new Set(["public", "guest-session", "device", "authenticated"]);
  for (const line of read(path.join(docs, "04-requirements/permissions-matrix.md")).split("\n")) {
    if (!line.startsWith("| `")) continue;
    for (const m of line.split("|")[1].matchAll(/`([a-z_]+(?:\.[a-z_]+)+)`/g)) perms.add(m[1]);
  }
  return perms;
}

/** operationId → { path, method, permission, offline, frs } */
export function loadOperations() {
  const ops = new Map();
  const dir = path.join(dd, "api/paths");
  for (const f of fs.readdirSync(dir).filter((f) => f.endsWith(".yaml"))) {
    const doc = YAML.parse(read(path.join(dir, f))) || {};
    for (const [p, item] of Object.entries(doc))
      for (const [method, op] of Object.entries(item ?? {}))
        if (op?.operationId)
          ops.set(op.operationId, { path: p, method, permission: op["x-permission"], offline: op["x-offline"], frs: op["x-fr-ids"] ?? [] });
  }
  return ops;
}

/** Event type names from events/schemas. */
export function loadEvents() {
  const evs = new Set();
  (function walk(d) {
    for (const e of fs.readdirSync(d, { withFileTypes: true })) {
      const p = path.join(d, e.name);
      if (e.isDirectory()) walk(p);
      else if (/\.v\d+\.json$/.test(p)) evs.add(path.basename(p).replace(/\.v\d+\.json$/, ""));
    }
  })(path.join(dd, "events/schemas"));
  return evs;
}

/** Replace the text between <!-- name:start --> and <!-- name:end --> markers. */
export function writeMarker(file, name, body) {
  const txt = read(file);
  const re = new RegExp(`(<!-- ${name}:start -->)[\\s\\S]*?(<!-- ${name}:end -->)`);
  if (!re.test(txt)) throw new Error(`${rel(file)}: markers ${name} missing`);
  const next = txt.replace(re, `$1\n${body.trim()}\n$2`);
  if (next !== txt) fs.writeFileSync(file, next);
}

/** Test cases: { ids:Set, acCovered:Set("FR-X-nnn AC-n"), ecCovered:Set, byReq:Map(req → count) } */
export function loadTCs() {
  const dir = path.join(dd, "test-cases");
  const out = { ids: new Set(), acCovered: new Set(), ecCovered: new Set(), byReq: new Map() };
  if (!fs.existsSync(dir)) return out;
  for (const f of fs.readdirSync(dir).filter((f) => /^TC-[A-Z]+\.md$/.test(f)))
    for (const l of read(path.join(dir, f)).split("\n").filter((l) => l.startsWith("| TC-"))) {
      const c = l.split("|").slice(1, -1).map((x) => x.trim());
      out.ids.add(c[0]);
      for (const part of (c[1] ?? "").split(";")) {
        const m = part.trim().match(/^(N?FR-[A-Z0-9]+-\d{3})((?:\s+AC-\d+)*)/);
        if (!m) continue;
        out.byReq.set(m[1], (out.byReq.get(m[1]) ?? 0) + 1);
        for (const a of m[2].match(/AC-\d+/g) ?? []) out.acCovered.add(`${m[1]} ${a}`);
      }
      for (const e of (c[2] ?? "").match(/EC-\d{3}/g) ?? []) out.ecCovered.add(e);
    }
  return out;
}

/** Expand an FR list cell like "FR-IAM-001..005, 007, 008; FR-SYN-001..012" into IDs. */
export function expandIds(cell) {
  const ids = [];
  let prefix = null;
  for (const m of cell.matchAll(/(N?FR-[A-Z0-9]+-)?(\d{3})(?:\s*(?:\.\.|–|-)\s*(\d{3}))?/g)) {
    if (m[1]) prefix = m[1];
    if (!prefix) continue;
    const from = Number(m[2]), to = m[3] ? Number(m[3]) : from;
    for (let n = from; n <= to; n++) ids.push(prefix + String(n).padStart(3, "0"));
  }
  return [...new Set(ids)];
}

/** WBS §2 features: [{ epic, feature, ids:[FR/NFR], size }] */
export function loadWBSFeatures() {
  const txt = read(path.join(docs, "12-project-management/wbs-and-mvp-backlog.md"));
  const sec = txt.split(/^## 2\. /m)[1]?.split(/^## 3\. /m)[0] ?? "";
  const out = [];
  let epic = "";
  for (const l of sec.split("\n").filter((l) => l.startsWith("| ") && !l.startsWith("| Epic") && !l.startsWith("|---"))) {
    const c = l.split("|").slice(1, -1).map((x) => x.trim());
    if (c[0]) epic = c[0].replaceAll("*", "");
    out.push({ epic, feature: c[1], ids: expandIds(c[2] ?? ""), raw: c[2] ?? "", size: c[3] ?? "" });
  }
  return out;
}

/** Open questions that block R1: [{ id, text }] */
export function loadOpenBlockingQs() {
  const rows = tableRows(read(path.join(docs, "12-project-management/open-questions.md")), /^\| Q-\d{3} \|/);
  return rows.filter((c) => c.length >= 8 && /^Y\b/.test(c[3]) && /^Open/.test(c[c.length - 1])).map((c) => ({ id: c[0], text: c.join(" ") }));
}
