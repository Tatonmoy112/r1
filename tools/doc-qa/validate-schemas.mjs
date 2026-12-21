// Compiles every JSON Schema under docs/13-detailed-design/{events,sync} and validates each schema's `examples`.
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
ajv.addKeyword({ keyword: "x-fr-ids" }); ajv.addKeyword({ keyword: "x-producer" }); ajv.addKeyword({ keyword: "x-consumers" });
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
console.log(failed ? `\nSCHEMA QA FAILED (${failed})` : `\nSCHEMA QA OK (${files.length} schemas, ${examples} examples)`);
process.exit(failed ? 1 : 0);
