// Parses and validates every *.asyncapi.yaml under docs/13-detailed-design.
import { Parser, fromFile } from "@asyncapi/parser";
import fs from "node:fs";
import path from "node:path";

const root = path.resolve(import.meta.dirname, "../../docs/13-detailed-design");
const files = [];
(function walk(d) { if (!fs.existsSync(d)) return; for (const e of fs.readdirSync(d, { withFileTypes: true })) {
  const p = path.join(d, e.name); if (e.isDirectory()) walk(p); else if (p.endsWith(".asyncapi.yaml")) files.push(p); } })(root);
const parser = new Parser();
let failed = 0;
for (const f of files) {
  const { document, diagnostics } = await fromFile(parser, f).parse();
  const errors = diagnostics.filter((d) => d.severity === 0);
  for (const d of errors) console.log(`FAIL ${path.relative(root, f)} ${d.path?.join(".")}: ${d.message}`);
  if (!document || errors.length) failed++; else console.log(`OK   ${path.relative(root, f)} (${document.channels().length} channels, ${document.operations().length} operations)`);
}
console.log(failed ? `\nASYNCAPI QA FAILED (${failed})` : `\nASYNCAPI QA OK (${files.length} files)`);
process.exit(failed ? 1 : 0);
