// Loads docs/13-detailed-design/data-model/sql/*.sql (sorted) into PGlite (real PostgreSQL, WASM),
// then runs tests/*.sql. Any error fails. Usage: node validate-sql.mjs [--only 000,010,...]
import { PGlite } from "@electric-sql/pglite";
import fs from "node:fs";
import path from "node:path";

const base = path.resolve(import.meta.dirname, "../../docs/13-detailed-design/data-model");
const onlyArg = process.argv.indexOf("--only");
const only = onlyArg > 0 ? process.argv[onlyArg + 1].split(",") : null;
const list = (dir) => (fs.existsSync(dir) ? fs.readdirSync(dir).filter((f) => f.endsWith(".sql")).sort() : []);
const sqlFiles = list(path.join(base, "sql")).filter((f) => !only || only.some((p) => f.startsWith(p)));
const testFiles = only ? [] : list(path.join(base, "tests"));

const db = new PGlite();
let failed = 0;
for (const f of sqlFiles) {
  try { await db.exec(fs.readFileSync(path.join(base, "sql", f), "utf8")); console.log(`OK   sql/${f}`); }
  catch (e) { failed++; console.log(`FAIL sql/${f}: ${e.message}${e.position ? ` (pos ${e.position})` : ""}`); break; }
}
if (!failed) for (const f of testFiles) {
  try { await db.exec(fs.readFileSync(path.join(base, "tests", f), "utf8")); console.log(`PASS tests/${f}`); }
  catch (e) { failed++; console.log(`FAIL tests/${f}: ${e.message}`); }
  await db.exec("rollback; reset role; reset all;").catch(() => {});
}
if (!failed && sqlFiles.length) {
  const r = await db.query(`
    select count(*) filter (where c.relkind='r') tables,
           count(*) filter (where c.relkind='r' and c.relrowsecurity) rls_tables
    from pg_class c join pg_namespace n on n.oid=c.relnamespace
    where n.nspname not in ('pg_catalog','information_schema','pg_toast') and n.nspname not like 'pg_%'`);
  console.log(`tables: ${r.rows[0].tables}, with RLS: ${r.rows[0].rls_tables}`);
}
console.log(failed ? `\nSQL QA FAILED (${failed})` : `\nSQL QA OK (${sqlFiles.length} files, ${testFiles.length} test files)`);
process.exit(failed ? 1 : 0);
