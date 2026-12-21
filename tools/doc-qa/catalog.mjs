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
      if (h) { cur = { title: h[2].trim(), release: "", priority: "", acs: new Set(), file: f }; frs.set(h[1], cur); continue; }
      if (line.startsWith("## ")) cur = null;
      if (!cur) continue;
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
