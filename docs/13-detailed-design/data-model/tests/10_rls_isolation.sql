-- tests/10_rls_isolation.sql — tenant isolation, fail-closed context, append-only, idempotency.
-- Run by tools/doc-qa/validate-sql.mjs after all sql/*.sql are loaded (as the PGlite superuser).
-- [NFR-SEC-001, ADR-003, ADR-008, design-conventions §1.7–1.8]

-- ---------------------------------------------------------------------------
-- T1  Every tenant table's policies all use exactly tenant_id = core.current_tenant() (plt.tenant: id = …)
--     in both USING and WITH CHECK, apply to every command, and are not role-scoped exemptions.
-- ---------------------------------------------------------------------------
do $$
declare r record; bad text := ''; expr text;
begin
  for r in
    select p.schemaname, p.tablename, p.policyname, p.cmd, p.permissive, p.roles, p.qual, p.with_check
    from pg_policies p
    where p.schemaname not in ('pg_catalog','information_schema')
  loop
    -- the single allowed variant: plt.tenant is keyed by id (a tenant sees only its own row)
    expr := case when (r.schemaname, r.tablename) = ('plt','tenant')
                 then '(id = core.current_tenant())' else '(tenant_id = core.current_tenant())' end;
    if r.cmd <> 'ALL' or r.permissive <> 'PERMISSIVE'
       or r.qual is distinct from expr
       or r.with_check is distinct from expr
       or r.roles <> '{public}' then
      bad := bad || format(E'\n  %I.%I policy %s: cmd=%s using=%s check=%s roles=%s',
                           r.schemaname, r.tablename, r.policyname, r.cmd, r.qual, r.with_check, r.roles);
    end if;
  end loop;
  if bad <> '' then raise exception 'T1 non-standard RLS policies:%', bad; end if;
end $$;

-- T2  app_runtime, app_readonly and app_migrator can never bypass RLS; app_platform is the only BYPASSRLS application role.
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'app_runtime' and (rolbypassrls or rolsuper)) then
    raise exception 'T2 app_runtime must not be superuser or BYPASSRLS';
  end if;
  if exists (select 1 from pg_roles where rolname = 'app_readonly' and (rolbypassrls or rolsuper)) then
    raise exception 'T2 app_readonly must not be superuser or BYPASSRLS';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'app_migrator')
     or exists (select 1 from pg_roles where rolname = 'app_migrator' and (rolbypassrls or rolsuper)) then
    raise exception 'T2 app_migrator must exist and must not be superuser or BYPASSRLS (CR-007)';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Fixture: two tenants (A, B), one brand each, inserted as superuser.
-- ---------------------------------------------------------------------------
insert into plt.tenant (id, slug, legal_name, trade_name)
values ('01900000-0000-7000-8000-00000000000a', 'tenant-a', 'Tenant A Ltd', 'A Kitchen'),
       ('01900000-0000-7000-8000-00000000000b', 'tenant-b', 'Tenant B Ltd', 'B Kitchen');
insert into org.brand (id, tenant_id, code, name)
values ('01900000-0000-7000-8000-0000000000a1', '01900000-0000-7000-8000-00000000000a', 'A', '{"en":"A"}'),
       ('01900000-0000-7000-8000-0000000000b1', '01900000-0000-7000-8000-00000000000b', 'B', '{"en":"B"}');

set role app_runtime;

-- T3  Fail-closed: no tenant context => no rows, and inserts are rejected.
do $$
declare n int;
begin
  select count(*) into n from org.brand;
  if n <> 0 then raise exception 'T3 expected 0 rows without tenant context, got %', n; end if;
  begin
    insert into org.brand (id, tenant_id, code, name)
    values ('01900000-0000-7000-8000-0000000000c1', '01900000-0000-7000-8000-00000000000a', 'C', '{"en":"C"}');
    raise exception 'T3 insert without tenant context was accepted';
  exception when insufficient_privilege then null;  -- RLS WITH CHECK violation (42501)
  end;
end $$;

-- T4  Tenant A sees only its own rows and cannot read, write or move rows of tenant B.
set app.tenant_id = '01900000-0000-7000-8000-00000000000a';
do $$
declare n int;
begin
  select count(*) into n from org.brand;
  if n <> 1 then raise exception 'T4 tenant A should see exactly 1 brand, got %', n; end if;
  select count(*) into n from org.brand where tenant_id = '01900000-0000-7000-8000-00000000000b';
  if n <> 0 then raise exception 'T4 tenant A can read tenant B rows'; end if;

  update org.brand set code = 'HACK' where id = '01900000-0000-7000-8000-0000000000b1';
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'T4 tenant A updated a tenant B row'; end if;

  begin
    insert into org.brand (id, tenant_id, code, name)
    values ('01900000-0000-7000-8000-0000000000c2', '01900000-0000-7000-8000-00000000000b', 'X', '{"en":"X"}');
    raise exception 'T4 tenant A inserted a row for tenant B';
  exception when insufficient_privilege then null;
  end;

  begin
    update org.brand set tenant_id = '01900000-0000-7000-8000-00000000000b'
    where id = '01900000-0000-7000-8000-0000000000a1';
    raise exception 'T4 tenant A moved its row to tenant B';
  exception when insufficient_privilege then null;
  end;
end $$;

-- T5  app_runtime has no DELETE anywhere (archive instead).
do $$
begin
  delete from org.brand where id = '01900000-0000-7000-8000-0000000000a1';
  raise exception 'T5 app_runtime was able to DELETE';
exception when insufficient_privilege then null;
end $$;

-- T6  Outbox is append-only for the application: insert yes, update/delete no.
do $$
begin
  insert into core.outbox_event (id, tenant_id, event_type, event_version, aggregate_type, aggregate_id,
                                 aggregate_version, occurred_at, payload)
  values ('01900000-0000-7000-8000-0000000000e1', '01900000-0000-7000-8000-00000000000a',
          'org.brand.created', 1, 'brand', '01900000-0000-7000-8000-0000000000a1', 1, now(), '{}');
  begin
    update core.outbox_event set payload = '{"x":1}' where id = '01900000-0000-7000-8000-0000000000e1';
    raise exception 'T6 app_runtime updated an outbox event';
  exception when insufficient_privilege then null;
  end;
end $$;

-- T7  Idempotency key is unique per (tenant, principal, key); a reused key is a PK violation.
do $$
begin
  insert into core.idempotency_record (tenant_id, principal_id, idempotency_key, operation_id, request_hash)
  values ('01900000-0000-7000-8000-00000000000a', '01900000-0000-7000-8000-0000000000f1',
          '01900000-0000-7000-8000-0000000000f2', 'ord_submitOrder', '\x01');
  begin
    insert into core.idempotency_record (tenant_id, principal_id, idempotency_key, operation_id, request_hash)
    values ('01900000-0000-7000-8000-00000000000a', '01900000-0000-7000-8000-0000000000f1',
            '01900000-0000-7000-8000-0000000000f2', 'ord_submitOrder', '\x02');
    raise exception 'T7 duplicate idempotency key accepted';
  exception when unique_violation then null;
  end;
end $$;

-- T8  Tenant B cannot see tenant A's idempotency records or outbox events.
set app.tenant_id = '01900000-0000-7000-8000-00000000000b';
do $$
declare n int;
begin
  select count(*) into n from core.idempotency_record;
  if n <> 0 then raise exception 'T8 tenant B sees tenant A idempotency records'; end if;
  select count(*) into n from core.outbox_event;
  if n <> 0 then raise exception 'T8 tenant B sees tenant A outbox events'; end if;
end $$;

reset app.tenant_id;
reset role;

-- T9  TRUNCATE of an append-only table is blocked even for a privileged session without the purge flag,
--     and app_platform holds no TRUNCATE privilege on any append-only table (990_hardening).
--     Uses every append-only table that no foreign key references (FK-referenced tables reject TRUNCATE anyway).
do $$
declare r record; n int := 0;
begin
  for r in
    select distinct c.oid, n.nspname s, c.relname t
    from pg_trigger tg join pg_class c on c.oid = tg.tgrelid join pg_namespace n on n.oid = c.relnamespace
    join pg_proc p on p.oid = tg.tgfoid
    where p.proname = 'forbid_update_delete' and not tg.tgisinternal
  loop
    if has_table_privilege('app_platform', r.oid, 'TRUNCATE') then
      raise exception 'T9 app_platform holds TRUNCATE on %.%', r.s, r.t;
    end if;
    continue when exists (select 1 from pg_constraint where contype = 'f' and confrelid = r.oid);
    n := n + 1;
    begin
      execute format('truncate %I.%I', r.s, r.t);
      raise exception 'T9 TRUNCATE of append-only %.% was accepted', r.s, r.t;
    exception when insufficient_privilege then null;
    end;
  end loop;
  if n = 0 then raise exception 'T9 found no unreferenced append-only table to test'; end if;
end $$;
