// Generates docs/13-detailed-design/data-model/data-dictionary.md from the DDL loaded in PGlite (COMMENT ON + catalog).
import { PGlite } from "@electric-sql/pglite";
import fs from "node:fs";
import path from "node:path";

const base = path.resolve(import.meta.dirname, "../../docs/13-detailed-design/data-model");
const sqlDir = path.join(base, "sql");
if (!fs.existsSync(sqlDir)) { console.log("no sql yet"); process.exit(0); }
const db = new PGlite();
for (const f of fs.readdirSync(sqlDir).filter((f) => f.endsWith(".sql")).sort()) await db.exec(fs.readFileSync(path.join(sqlDir, f), "utf8"));
const esc = (s) => (s ?? "").replaceAll("|", "\\|").replaceAll("\n", " ");
const tables = (await db.query(`
  select n.nspname s, c.relname t, obj_description(c.oid,'pg_class') d, c.relrowsecurity rls, c.oid
  from pg_class c join pg_namespace n on n.oid=c.relnamespace
  where c.relkind in ('r','p') and n.nspname not in ('pg_catalog','information_schema') and n.nspname not like 'pg_%'
  order by 1,2`)).rows;
let out = `# Data Dictionary (generated)\n\n> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, D-02) · **Generated** from the DDL in [sql/](sql/) by \`tools/doc-qa/gen-data-dictionary.mjs\`. Do not edit by hand: change the \`COMMENT ON\` in the SQL and regenerate.\n\nTables: **${tables.length}** · with row-level security: **${tables.filter((t) => t.rls).length}**.\n`;
let schema = "";
for (const t of tables) {
  if (t.s !== schema) { schema = t.s; out += `\n## Schema \`${schema}\`\n`; }
  const cols = (await db.query(`
    select a.attname n, format_type(a.atttypid,a.atttypmod) ty, a.attnotnull nn, pg_get_expr(d.adbin,d.adrelid) def, col_description(a.attrelid,a.attnum) c
    from pg_attribute a left join pg_attrdef d on d.adrelid=a.attrelid and d.adnum=a.attnum
    where a.attrelid=$1 and a.attnum>0 and not a.attisdropped order by a.attnum`, [t.oid])).rows;
  out += `\n### \`${t.s}.${t.t}\`${t.rls ? " · RLS" : ""}\n\n${esc(t.d) || "_No description._"}\n\n| Column | Type | Null | Default | Description |\n|---|---|---|---|---|\n`;
  for (const c of cols) out += `| \`${c.n}\` | ${esc(c.ty)} | ${c.nn ? "NOT NULL" : "null"} | ${c.def ? `\`${esc(c.def)}\`` : ""} | ${esc(c.c)} |\n`;
}
fs.writeFileSync(path.join(base, "data-dictionary.md"), out);
console.log(`data dictionary: ${tables.length} tables`);
