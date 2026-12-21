-- 990_hardening.sql — loaded last. Tightens privileges that per-schema `grant all` statements would otherwise give.
-- [NFR-SEC-001, ADR-009, design-conventions §1.9]
--
-- Why: TRUNCATE does not fire row-level triggers, so a role with TRUNCATE could empty an append-only
-- financial or audit table without passing core.forbid_update_delete(). TRIGGER would let a role disable
-- that trigger. REFERENCES is never needed by application roles. Schema changes run as the migration owner.

do $$
declare s text;
begin
  for s in
    select nspname from pg_namespace
    where nspname not in ('pg_catalog','information_schema','public') and nspname not like 'pg\_%'
  loop
    execute format('revoke truncate, trigger, references on all tables in schema %I from app_runtime, app_platform, app_readonly', s);
  end loop;
end $$;

-- Defence in depth: block TRUNCATE on every append-only table even for privileged sessions,
-- except the documented purge path (app_platform + SET LOCAL app.retention_purge = on).
create or replace function core.forbid_truncate() returns trigger
  language plpgsql as $$
begin
  if current_setting('app.retention_purge', true) = 'on' and pg_has_role(current_user, 'app_platform', 'MEMBER') then
    return null;
  end if;
  raise exception 'TRUNCATE is not allowed on append-only table %.%', tg_table_schema, tg_table_name
    using errcode = 'insufficient_privilege';
end $$;
comment on function core.forbid_truncate() is 'BEFORE TRUNCATE statement trigger added to every table that carries core.forbid_update_delete(). Same purge exception as that function. [ADR-009, BR-AUD-001]';

do $$
declare r record;
begin
  for r in
    select distinct n.nspname s, c.relname t
    from pg_trigger tg join pg_class c on c.oid = tg.tgrelid join pg_namespace n on n.oid = c.relnamespace
    join pg_proc p on p.oid = tg.tgfoid
    where p.proname = 'forbid_update_delete' and not tg.tgisinternal
  loop
    execute format('create trigger trg_%s_no_truncate before truncate on %I.%I for each statement execute function core.forbid_truncate()',
                   r.t, r.s, r.t);
  end loop;
end $$;
