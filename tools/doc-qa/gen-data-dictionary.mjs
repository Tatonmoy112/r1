// Generates, from the DDL loaded in PGlite (COMMENT ON + catalog), in docs/13-detailed-design/data-model/:
//   data-dictionary.md  — every table and column
//   rls-policies.md     — RLS coverage, platform-global allowlist, privileged functions, grants, append-only tables
//   index-plan.md       — every index, with the principles it follows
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
  where c.relkind in ('r','p') and not c.relispartition and n.nspname not in ('pg_catalog','information_schema') and n.nspname not like 'pg_%'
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

// ---------------------------------------------------------------- rls-policies.md
const q = async (sql) => (await db.query(sql)).rows;
const userSchemas = `n.nspname not in ('pg_catalog','information_schema') and n.nspname not like 'pg_%'`;
const perSchema = await q(`
  select n.nspname s,
         count(*) total,
         count(*) filter (where c.relrowsecurity and c.relforcerowsecurity) rls_forced,
         count(*) filter (where not exists (select 1 from pg_attribute a where a.attrelid=c.oid and a.attname='tenant_id' and not a.attisdropped)) global
  from pg_class c join pg_namespace n on n.oid=c.relnamespace
  where c.relkind in ('r','p') and not c.relispartition and ${userSchemas} group by 1 order by 1`);
const globals = await q(`
  select n.nspname s, c.relname t, c.relrowsecurity rls, obj_description(c.oid,'pg_class') d
  from pg_class c join pg_namespace n on n.oid=c.relnamespace
  where c.relkind in ('r','p') and not c.relispartition and ${userSchemas}
    and not exists (select 1 from pg_attribute a where a.attrelid=c.oid and a.attname='tenant_id' and not a.attisdropped)
  order by 1,2`);
const policies = await q(`select qual, with_check, count(*) n from pg_policies group by 1,2 order by 3 desc`);
const definers = await q(`
  select n.nspname s, p.proname f, pg_get_function_identity_arguments(p.oid) args, pg_get_userbyid(p.proowner) owner,
         obj_description(p.oid,'pg_proc') d,
         (select string_agg(r.rolname, ', ' order by r.rolname) from pg_roles r
            where r.rolname like 'app\_%' and has_function_privilege(r.oid, p.oid, 'execute')) exec_by
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where p.prosecdef and ${userSchemas} order by 1,2`);
const appendOnly = await q(`
  select distinct n.nspname s, c.relname t
  from pg_trigger tg join pg_class c on c.oid=tg.tgrelid join pg_namespace n on n.oid=c.relnamespace
  join pg_proc p on p.oid=tg.tgfoid
  where p.proname='forbid_update_delete' and not tg.tgisinternal order by 1,2`);
const grants = await q(`
  select table_schema s, grantee g, privilege_type p, count(*) n
  from information_schema.role_table_grants
  where grantee in ('app_runtime','app_platform','app_readonly')
  group by 1,2,3 order by 1,2,3`);
const roles = await q(`select rolname, rolsuper, rolbypassrls, rolcanlogin from pg_roles where rolname like 'app\_%' order by 1`);

const tick = (b) => (b ? "yes" : "no");
let r = `# Row-Level Security & Access Policies (generated)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, D-02) · **Generated** from the DDL in [sql/](sql/) by \`tools/doc-qa/gen-data-dictionary.mjs\`. Do not edit by hand. The rules are in [design-conventions.md §1.7–1.9](../design-conventions.md); the tests are [tests/00_structure.sql](tests/00_structure.sql) and [tests/10_rls_isolation.sql](tests/10_rls_isolation.sql).

## 1. How tenant isolation works

1. The API resolves the tenant from the staff session, device credential, guest QR session or (for platform staff) an audited support-access grant. It **never** takes the tenant from the request body.
2. Every request runs in one transaction that starts with \`SET LOCAL app.tenant_id = '<uuid>'\` (and \`app.branch_id\` where known). \`SET LOCAL\` ends with the transaction, so a pooled connection never carries one tenant's context into the next request.
3. Every tenant-owned table has RLS **enabled and forced**, with one policy \`tenant_isolation\`: \`USING\` and \`WITH CHECK\` both \`tenant_id = core.current_tenant()\`. The single variant is \`plt.tenant\` (policy \`tenant_self\` on \`id\`): a tenant session sees only its own tenant row.
4. \`core.current_tenant()\` returns NULL when the setting is missing, so a request without a tenant sees **no rows** and cannot insert any (fail-closed, test T3).
5. Branch scoping (a cashier sees only their branch) is enforced by the application from role assignments, not by RLS, in R1 (Q-302).

## 2. Database roles

| Role | Superuser | BYPASSRLS | Used by |
|---|---|---|---|
${roles.map((x) => `| \`${x.rolname}\` | ${tick(x.rolsuper)} | ${tick(x.rolbypassrls)} | ${{ app_runtime: "API and worker for all tenant requests. Never granted DELETE.", app_platform: "Platform console, outbox relay, pre-tenant lookups (QR, device, pairing, slug), retention and training purges. Every use is audited.", app_readonly: "Reporting replicas and support read-only access (still subject to RLS)." }[x.rolname] ?? ""} |`).join("\n")}

## 3. Coverage by schema

| Schema | Tables | RLS enabled + forced | Platform-global (no \`tenant_id\`) |
|---|---|---|---|
${perSchema.map((x) => `| \`${x.s}\` | ${x.total} | ${x.rls_forced} | ${x.global} |`).join("\n")}
| **Total** | **${perSchema.reduce((a, x) => a + Number(x.total), 0)}** | **${perSchema.reduce((a, x) => a + Number(x.rls_forced), 0)}** | **${perSchema.reduce((a, x) => a + Number(x.global), 0)}** |

Policy expressions in use (test T1 rejects any other):

| USING | WITH CHECK | Tables |
|---|---|---|
${policies.map((x) => `| \`${x.qual}\` | \`${x.with_check}\` | ${x.n} |`).join("\n")}

## 4. Platform-global tables (allowlist)

These tables have no \`tenant_id\`. Each must carry \`PLATFORM-GLOBAL:\` in its table comment explaining why (enforced by test 00_structure).

| Table | RLS | Reason (from the table comment) |
|---|---|---|
${globals.map((x) => `| \`${x.s}.${x.t}\` | ${tick(x.rls)} | ${esc((x.d ?? "").replace(/^.*?PLATFORM-GLOBAL:\s*/s, ""))} |`).join("\n")}

## 5. Privileged (SECURITY DEFINER) functions

These are the only paths that read across tenants before a tenant context exists. Each returns the minimum needed to set the context (usually a tenant id and a principal id), is owned by a BYPASSRLS role, and is granted to the roles listed.

| Function | Owner | Executable by | Purpose |
|---|---|---|---|
${definers.map((x) => `| \`${x.s}.${x.f}(${x.args})\` | \`${x.owner}\` | ${x.exec_by ?? "—"} | ${esc(x.d)} |`).join("\n") || "| — | | | |"}

## 6. Append-only tables

Protected by the trigger \`core.forbid_update_delete()\`. UPDATE is always rejected. DELETE is allowed only to \`app_platform\` with \`SET LOCAL app.retention_purge = on\`, for retention jobs and the training-data purge (FR-PLT-016); each purge writes an audit event.

${appendOnly.map((x) => `\`${x.s}.${x.t}\``).join(" · ")}

## 7. Table privileges by role

Number of tables in each schema on which the role holds each privilege. TRUNCATE, TRIGGER and REFERENCES are never held (990_hardening).

| Schema | \`app_runtime\` | \`app_platform\` | \`app_readonly\` |
|---|---|---|---|
${[...new Set(grants.map((x) => x.s))].map((sc) => `| \`${sc}\` | ${["app_runtime", "app_platform", "app_readonly"].map((g) => grants.filter((x) => x.s === sc && x.g === g).map((x) => `${x.p} ${x.n}`).join(", ") || "—").join(" | ")} |`).join("\n")}
`;
fs.writeFileSync(path.join(base, "rls-policies.md"), r);
console.log(`rls policies: ${globals.length} platform-global tables, ${definers.length} definer functions, ${appendOnly.length} append-only tables`);


// ---------------------------------------------------------------- index-plan.md
const idx = await q(`
  select n.nspname s, c.relname t, i.relname ix, x.indisunique uq, x.indisprimary pk,
         pg_get_indexdef(x.indexrelid) def, pg_get_expr(x.indpred, x.indrelid) pred
  from pg_index x join pg_class c on c.oid=x.indrelid join pg_namespace n on n.oid=c.relnamespace
  join pg_class i on i.oid=x.indexrelid
  where ${userSchemas} and c.relkind in ('r','p') and not c.relispartition
  order by 1,2,3`);
const fkNoIndex = await q(`
  select n.nspname s, c.relname t, con.conname,
         (select string_agg(a.attname, ', ' order by k.ord) from unnest(con.conkey) with ordinality k(att, ord)
            join pg_attribute a on a.attrelid=c.oid and a.attnum=k.att) cols
  from pg_constraint con join pg_class c on c.oid=con.conrelid join pg_namespace n on n.oid=c.relnamespace
  where con.contype='f' and ${userSchemas} and not c.relispartition
    -- covered when an index's leading columns (as many as the FK has) include every FK column except tenant_id/branch_id
    -- (the referenced uuid is unique on its own); FKs on tenant_id/branch_id alone are not listed (parents never deleted)
    and not exists (select 1 from pg_index x where x.indrelid=c.oid
                    and (x.indkey::int2[])[0:array_length(con.conkey,1)-1] @> array(
                          select k from unnest(con.conkey) k join pg_attribute a on a.attrelid=c.oid and a.attnum=k
                          where a.attname not in ('tenant_id','branch_id'))::int2[])
    and exists (select 1 from unnest(con.conkey) k join pg_attribute a on a.attrelid=c.oid and a.attnum=k where a.attname not in ('tenant_id','branch_id'))
  order by 1,2,3`);
const colsOf = (def) => (def.match(/USING \w+ \((.*)\)( WHERE.*)?$/)?.[1] ?? def).replace(/ WHERE .*/, "");
let ip = `# Index Plan (generated)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, D-02) · **Generated** from the DDL in [sql/](sql/) by \`tools/doc-qa/gen-data-dictionary.mjs\`. Do not edit by hand. Why each index exists is in the context document's §6 (e.g. [ord.md](ord.md#6-indexes-retention-and-partitioning)).

## 1. Principles

1. **Tenant first.** Every lookup index on a tenant table starts with \`tenant_id\` (and \`branch_id\` where queries are branch-scoped), so RLS filters and index range scans line up.
2. **Uniqueness is scoped.** Business keys are unique per tenant or per branch (\`uq_<table>_<what>\`), never globally, except hashed secrets (tokens, pairing codes), which are globally unique.
3. **Partial indexes for live work queues** (open shifts, open checks, pending print jobs, unsynced items) keep hot indexes small: \`WHERE status IN (…)\` or \`WHERE closed_at IS NULL\`.
4. **Business invariants as partial unique indexes** where possible: one open shift per register, one open business day per branch, one active invoice series per register, one live pairing code per device.
5. **Composite tenant FKs** \`(tenant_id, x_id)\` are backed by an index whose leading columns are the FK columns. Section 4 lists the FKs without one, each to be confirmed as low-volume or added during Phase 3 load tests.
6. **No speculative indexes.** Reporting reads come from \`rpt\` projections, not from operational tables. New indexes are added from measured query plans (NFR-PERF), not guesses.

## 2. Summary

| Schema | Tables | Indexes | Unique (incl. PK) | Partial |
|---|---|---|---|---|
`;
const schemas = [...new Set(idx.map((x) => x.s))];
for (const sc of schemas) {
  const xs = idx.filter((x) => x.s === sc);
  ip += `| \`${sc}\` | ${new Set(xs.map((x) => x.t)).size} | ${xs.length} | ${xs.filter((x) => x.uq).length} | ${xs.filter((x) => x.pred).length} |\n`;
}
ip += `| **Total** | **${new Set(idx.map((x) => x.s + "." + x.t)).size}** | **${idx.length}** | **${idx.filter((x) => x.uq).length}** | **${idx.filter((x) => x.pred).length}** |\n\n## 3. Indexes by table\n\nPrimary keys are omitted.\n`;
for (const sc of schemas) {
  ip += `\n### Schema \`${sc}\`\n\n| Table | Index | Kind | Columns | Condition |\n|---|---|---|---|---|\n`;
  for (const x of idx.filter((x) => x.s === sc && !x.pk))
    ip += `| \`${x.t}\` | \`${x.ix}\` | ${x.uq ? "unique" : "index"} | ${esc(colsOf(x.def))} | ${x.pred ? `\`${esc(x.pred)}\`` : ""} |\n`;
}
const isActor = (c) => /(_by_user_id|(^|, )(actor_)?user_id|approval_id|device_id|support_grant_id|_user_id)$/.test(c);
const actorFks = fkNoIndex.filter((x) => isActor(x.cols));
const otherFks = fkNoIndex.filter((x) => !isActor(x.cols));
ip += `\n## 4. Foreign keys without a supporting index\n\nPostgreSQL does not index FK columns automatically. An FK counts as covered when an index's leading columns include its key column(s); \`tenant_id\`/\`branch_id\` are ignored because the referenced uuid is unique on its own. Parents are never deleted (rows are archived) and keys never change, so an uncovered FK costs nothing on writes; it only matters for joins *from* the parent.\n\n### 4.1 Attribution references (${actorFks.length}) — intentionally unindexed\n\nColumns that record *who/what* did something (\`*_by_user_id\`, \`device_id\`, \`approval_id\`, \`support_grant_id\`). Queries by actor go through \`aud.audit_entry\` and the \`rpt\` projections, which are indexed for it.\n\n${[...new Set(actorFks.map((x) => x.cols.replace(/^tenant_id, (branch_id, )?/, "")))].sort().map((c) => `\`${c}\``).join(" · ")}\n\n### 4.2 Other references (${otherFks.length}) — review with measured plans in Phase 3\n\n| Table | Constraint | Columns |\n|---|---|---|\n${otherFks.map((x) => `| \`${x.s}.${x.t}\` | \`${x.conname}\` | ${x.cols} |`).join("\n") || "| — | | |"}\n`;
fs.writeFileSync(path.join(base, "index-plan.md"), ip);
console.log(`index plan: ${idx.length} indexes; uncovered FKs: ${actorFks.length} attribution, ${otherFks.length} to review`);
