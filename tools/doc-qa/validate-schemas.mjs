// Compiles every JSON Schema under docs/13-detailed-design/{events,sync} and validates each schema's `examples`.
// Event schemas (events/schemas/<context>/<name>.vN.json) must also follow design-conventions §3, and
// events/event-catalog.md's generated section is rebuilt from them.
import Ajv2020 from "ajv/dist/2020.js";
import addFormats from "ajv-formats";
import fs from "node:fs";
import path from "node:path";

const root = path.resolve(import.meta.dirname, "../../docs/13-detailed-design");
const files = [];
(function walk(d) { if (!fs.existsSync(d)) return; for (const e of fs.readdirSync(d, { withFileTypes: true })) {
  const p = path.join(d, e.name); if (e.isDirectory()) walk(p); else if (p.endsWith(".schema.json") || /\.v\d+\.json$/.test(p)) files.push(p); } })(root);
const ajv = new Ajv2020({ strict: false, allErrors: true });
addFormats(ajv);
for (const k of ["x-fr-ids", "x-producer", "x-consumers", "x-aggregate", "x-realtime-rooms", "x-release", "x-replaces"]) ajv.addKeyword({ keyword: k });
const schemas = files.map((f) => ({ f, s: JSON.parse(fs.readFileSync(f, "utf8")) }));
for (const { s } of schemas) if (s.$id) ajv.addSchema(s);
let failed = 0, examples = 0;
for (const { f, s } of schemas) {
  const rel = path.relative(root, f).replaceAll("\\", "/");
  let validate;
  try { validate = s.$id ? ajv.getSchema(s.$id) : ajv.compile(s); } catch (e) { failed++; console.log(`FAIL compile ${rel}: ${e.message}`); continue; }
  if (!validate) { failed++; console.log(`FAIL compile ${rel}`); continue; }
  for (const [i, ex] of (s.examples || []).entries()) {
    examples++;
    if (!validate(ex)) { failed++; console.log(`FAIL example ${rel}#${i}: ${ajv.errorsText(validate.errors)}`); }
  }
  if (/\.v\d+\.json$/.test(f) && !(s.examples || []).length) { failed++; console.log(`FAIL ${rel}: event schema has no examples`); }
}
// ---- event-specific rules + catalog
const CONTEXTS = ["platform", "org", "iam", "config", "catalog", "pricing", "ordering", "dining", "kitchen", "fulfillment", "billing", "payments", "cash", "customers", "notifications", "audit", "integrations", "sync", "reporting"];
const ROOMS = /^(t|t:b|t:b:st|t:b:tbl|t:b:sess|t:b:display|t:b:user|t:ord|none)$/;
const catText = fs.existsSync(path.join(root, "events/event-catalog.md")) ? fs.readFileSync(path.join(root, "events/event-catalog.md"), "utf8") : "";
const CONSUMERS = new Set([...(catText.split(/^## 3\./m)[1]?.split(/^## /m)[0] ?? "").matchAll(/^\| `([a-z_-]+)` \|/gm)].map((m) => m[1]));
const events = [];
for (const { f, s } of schemas.filter(({ f }) => /\.v\d+\.json$/.test(f))) {
  const rel = path.relative(root, f).replaceAll("\\", "/");
  const m = rel.match(/^events\/schemas\/([a-z_]+)\/([a-z_]+\.[a-z_]+\.[a-z_]+)\.v(\d+)\.json$/);
  const bad = (msg) => { failed++; console.log(`FAIL ${rel}: ${msg}`); };
  if (!m) { bad("path must be events/schemas/<context>/<context>.<aggregate>.<pastTense>.vN.json"); continue; }
  const [, dir, name, ver] = m;
  if (!name.startsWith(dir + ".")) bad(`file is in ${dir}/ but the event is ${name}`);
  if (!CONTEXTS.includes(dir)) bad(`unknown context prefix ${dir}`);
  if (s.$id !== `https://schemas.r1.local/events/${name}/v${ver}`) bad(`$id must be https://schemas.r1.local/events/${name}/v${ver}`);
  const typeConst = s.allOf?.flatMap((x) => [x?.properties?.type?.const]).find(Boolean) ?? s.properties?.type?.const;
  if (typeConst !== name) bad(`properties.type.const must be "${name}"`);
  const verConst = s.allOf?.flatMap((x) => [x?.properties?.version?.const]).find((v) => v !== undefined) ?? s.properties?.version?.const;
  if (verConst !== Number(ver)) bad(`properties.version.const must be ${ver}`);
  if (!s.allOf?.some((x) => x.$ref === "https://schemas.r1.local/events/envelope")) bad("must allOf the envelope ($ref https://schemas.r1.local/events/envelope)");
  if (!Array.isArray(s["x-fr-ids"]) || !s["x-fr-ids"].length) bad("x-fr-ids missing");
  if (typeof s["x-producer"] !== "string") bad("x-producer missing");
  if (!Array.isArray(s["x-consumers"]) || !s["x-consumers"].length) bad("x-consumers must list at least one consumer");
  else for (const c of s["x-consumers"]) if (CONSUMERS.size && !CONSUMERS.has(c)) bad(`consumer "${c}" is not in event-catalog §3`);
  if (typeof s["x-aggregate"] !== "string") bad("x-aggregate missing (aggregate type, ordering key)");
  const rooms = s["x-realtime-rooms"];
  if (!Array.isArray(rooms) || !rooms.length || !rooms.every((r) => ROOMS.test(r))) bad("x-realtime-rooms: list of t, t:b, t:b:st, t:b:tbl, t:b:sess, t:b:display, t:b:user, t:ord or [none]");
  if (!s.title || !s.description) bad("title and description required");
  events.push({ name, ver: Number(ver), ctx: dir, producer: s["x-producer"], consumers: s["x-consumers"] ?? [], agg: s["x-aggregate"], rooms: rooms ?? [], fr: s["x-fr-ids"] ?? [], release: s["x-release"] ?? "R1", replaces: s["x-replaces"], desc: s.title, file: rel.replace(/^events\//, "") });
}
const catPath = path.join(root, "events/event-catalog.md");
if (fs.existsSync(catPath)) {
  let c = fs.readFileSync(catPath, "utf8");
  const re = /(<!-- BEGIN GENERATED: event-index -->)[\s\S]*?(<!-- END GENERATED: event-index -->)/;
  const esc = (x) => String(x ?? "").replaceAll("|", "\\|");
  const body = events.length
    ? `Events: **${events.length}** (${[...new Set(events.map((e) => e.ctx))].length} contexts).\n\n| Event | v | Producer | Consumers | Aggregate (ordering key) | Realtime rooms | Release | FRs | Summary |\n|---|---|---|---|---|---|---|---|---|\n` +
      events.sort((a, b) => a.name.localeCompare(b.name) || a.ver - b.ver).map((e) => `| [\`${e.name}\`](${e.file}) | ${e.ver} | ${e.producer} | ${e.consumers.join(", ")} | ${e.agg} | ${e.rooms.map((r) => `\`${r}\``).join(" ")} | ${e.release} | ${e.fr.join(", ")} | ${esc(e.desc)} |`).join("\n")
    : "_No events yet._";
  const reR = /(<!-- BEGIN GENERATED: renames -->)[\s\S]*?(<!-- END GENERATED: renames -->)/;
  const ren = events.flatMap((e) => [].concat(e.replaces ?? []).map((old) => ({ old, name: e.name, ctx: e.ctx })));
  const renBody = ren.length ? `| Baseline name | Catalog name |\n|---|---|\n` + ren.sort((a, b) => a.old.localeCompare(b.old)).map((r) => `| \`${r.old}\` | \`${r.name}\` |`).join("\n") : "_No renames._";
  if (reR.test(c)) c = c.replace(reR, `$1\n${renBody}\n$2`);
  if (re.test(c)) { c = c.replace(re, `$1\n${body}\n$2`); fs.writeFileSync(catPath, c); }
  else { failed++; console.log("FAIL events/event-catalog.md: generated markers missing"); }
}
console.log(`events: ${events.length}`);
console.log(failed ? `\nSCHEMA QA FAILED (${failed})` : `\nSCHEMA QA OK (${files.length} schemas, ${examples} examples)`);
process.exit(failed ? 1 : 0);
