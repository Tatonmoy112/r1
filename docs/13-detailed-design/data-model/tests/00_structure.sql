-- =============================================================================
-- 00_structure.sql — structural conventions enforced on the whole schema
-- (design-conventions §1). Fails with an exception listing every violation.
-- =============================================================================
do $$
declare
  v text[] := '{}';
  r record;
  user_schemas text[] := array(
    select nspname from pg_namespace
    where nspname not in ('pg_catalog','information_schema','public') and nspname not like 'pg\_%');
begin
  -- 1. Every table has a comment
  for r in
    select n.nspname s, c.relname t from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where c.relkind in ('r','p') and n.nspname = any(user_schemas)
      and coalesce(obj_description(c.oid, 'pg_class'), '') = ''
  loop v := v || format('NO COMMENT %s.%s', r.s, r.t); end loop;

  -- 2. Tables without tenant_id must be declared PLATFORM-GLOBAL
  for r in
    select n.nspname s, c.relname t from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where c.relkind in ('r','p') and n.nspname = any(user_schemas)
      and not exists (select 1 from pg_attribute a where a.attrelid = c.oid and a.attname = 'tenant_id' and not a.attisdropped)
      and coalesce(obj_description(c.oid, 'pg_class'), '') not like '%PLATFORM-GLOBAL:%'
  loop v := v || format('NO TENANT_ID AND NOT PLATFORM-GLOBAL %s.%s', r.s, r.t); end loop;

  -- 3. Tenant tables: RLS enabled + forced + at least one policy
  for r in
    select n.nspname s, c.relname t, c.relrowsecurity rls, c.relforcerowsecurity frc,
           (select count(*) from pg_policy p where p.polrelid = c.oid) pol
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where c.relkind in ('r','p') and n.nspname = any(user_schemas)
      and exists (select 1 from pg_attribute a where a.attrelid = c.oid and a.attname = 'tenant_id' and not a.attisdropped)
  loop
    if not r.rls then v := v || format('RLS NOT ENABLED %s.%s', r.s, r.t); end if;
    if not r.frc then v := v || format('RLS NOT FORCED %s.%s', r.s, r.t); end if;
    if r.pol = 0 then v := v || format('NO POLICY %s.%s', r.s, r.t); end if;
  end loop;

  -- 4. id columns: uuid, no default (UUIDv7 supplied by the application, ADR-008)
  for r in
    select n.nspname s, c.relname t, format_type(a.atttypid, a.atttypmod) ty, a.atthasdef d
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
    join pg_attribute a on a.attrelid = c.oid and a.attname = 'id' and not a.attisdropped
    where c.relkind in ('r','p') and n.nspname = any(user_schemas)
  loop
    if r.ty <> 'uuid' then v := v || format('ID NOT UUID %s.%s (%s)', r.s, r.t, r.ty); end if;
    if r.d then v := v || format('ID HAS DEFAULT %s.%s', r.s, r.t); end if;
  end loop;

  -- 5. app_runtime never has DELETE
  for r in
    select n.nspname s, c.relname t from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where c.relkind in ('r','p') and n.nspname = any(user_schemas)
      and has_table_privilege('app_runtime', c.oid, 'DELETE')
  loop v := v || format('APP_RUNTIME HAS DELETE %s.%s', r.s, r.t); end loop;

  -- 6. Append-only tables (forbid trigger): no UPDATE for app_runtime, trigger covers UPDATE and DELETE
  for r in
    select distinct n.nspname s, c.relname t, c.oid
    from pg_trigger tg join pg_class c on c.oid = tg.tgrelid join pg_namespace n on n.oid = c.relnamespace
    join pg_proc p on p.oid = tg.tgfoid
    where p.proname = 'forbid_update_delete' and not tg.tgisinternal
  loop
    if has_table_privilege('app_runtime', r.oid, 'UPDATE') then v := v || format('APPEND-ONLY BUT UPDATE GRANTED %s.%s', r.s, r.t); end if;
  end loop;

  -- 7. Money columns are bigint (or core.money_minor)
  for r in
    select n.nspname s, c.relname t, a.attname col, format_type(a.atttypid, a.atttypmod) ty
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
    join pg_attribute a on a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped
    where c.relkind in ('r','p') and n.nspname = any(user_schemas) and a.attname like '%\_minor'
      and format_type(a.atttypid, a.atttypmod) not in ('bigint', 'core.money_minor')
  loop v := v || format('MONEY NOT BIGINT %s.%s.%s (%s)', r.s, r.t, r.col, r.ty); end loop;

  -- 8. Every tenant table that references another tenant table uses tenant_id in the FK (composite)
  for r in
    select n.nspname s, c.relname t, con.conname
    from pg_constraint con join pg_class c on c.oid = con.conrelid join pg_namespace n on n.oid = c.relnamespace
    join pg_class rc on rc.oid = con.confrelid
    where con.contype = 'f' and n.nspname = any(user_schemas)
      and exists (select 1 from pg_attribute a where a.attrelid = c.oid and a.attname = 'tenant_id')
      and exists (select 1 from pg_attribute a where a.attrelid = rc.oid and a.attname = 'tenant_id')
      and rc.relname <> 'tenant' and n.nspname <> 'core'  -- core: platform infrastructure (app_platform), tenant may be NULL
      and not exists (
        select 1 from unnest(con.conkey) k join pg_attribute a on a.attrelid = c.oid and a.attnum = k where a.attname = 'tenant_id')
  loop v := v || format('FK NOT TENANT-COMPOSITE %s.%s (%s)', r.s, r.t, r.conname); end loop;

  -- 9. Application roles never hold TRUNCATE, TRIGGER or REFERENCES (TRUNCATE bypasses row triggers)
  for r in
    select distinct table_schema s, table_name t, grantee g, privilege_type p
    from information_schema.role_table_grants
    where grantee in ('app_runtime','app_platform','app_readonly')
      and privilege_type in ('TRUNCATE','TRIGGER','REFERENCES')
  loop v := v || format('APP ROLE HAS %s %s.%s (%s)', r.p, r.s, r.t, r.g); end loop;

  -- 10. Every append-only table also blocks TRUNCATE
  for r in
    select distinct n.nspname s, c.relname t
    from pg_trigger tg join pg_class c on c.oid = tg.tgrelid join pg_namespace n on n.oid = c.relnamespace
    join pg_proc p on p.oid = tg.tgfoid
    where p.proname = 'forbid_update_delete' and not tg.tgisinternal
      and not exists (select 1 from pg_trigger t2 join pg_proc p2 on p2.oid = t2.tgfoid
                      where t2.tgrelid = c.oid and p2.proname = 'forbid_truncate')
  loop v := v || format('APPEND-ONLY WITHOUT TRUNCATE GUARD %s.%s', r.s, r.t); end loop;

  if array_length(v, 1) > 0 then
    raise exception E'STRUCTURE VIOLATIONS (%):\n%', array_length(v, 1), array_to_string(v, E'\n');
  end if;
  raise notice 'structure OK';
end $$;
