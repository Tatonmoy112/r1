-- 40_seed_and_config.sql — consistency of the platform seed, settings registry, audit partitions (cfg, aud, iam, ntf)
-- Runs inside one transaction that is rolled back, so its fixtures never leak into other test files.
-- Every check raises on failure. Run by tools/doc-qa/validate-sql.mjs after all sql/*.sql are loaded.
begin;
select aud.ensure_audit_partitions(current_date, 3) as made_now; select aud.ensure_audit_partitions((current_date + interval '6 months')::date, 1) as made_later;
do $$
declare r record; n int;
begin
  -- every role-template permission exists and is TENANT realm; seed counts
  select count(*) into n from iam.role_template_permission rtp join iam.permission p on p.code = rtp.permission_code where p.realm <> 'TENANT';
  if n > 0 then raise exception 'platform permission in tenant template: %', n; end if;
  -- every setting default validates basic type
  for r in select key, value_type, default_value, requires_feature_code from cfg.setting_definition loop
    if r.value_type = 'BOOLEAN' and jsonb_typeof(r.default_value) <> 'boolean' then raise exception 'bad default %', r.key; end if;
    if r.value_type in ('INTEGER','MONEY','PERCENT') and jsonb_typeof(r.default_value) <> 'number' then raise exception 'bad default %', r.key; end if;
    if r.value_type in ('ENUM','TIME') and jsonb_typeof(r.default_value) <> 'string' then raise exception 'bad default %', r.key; end if;
  end loop;
  -- ENUM defaults are in their enum
  for r in select key from cfg.setting_definition where value_type = 'ENUM' and not (value_schema->'enum') @> jsonb_build_array(default_value) loop
    raise exception 'enum default not allowed %', r.key; end loop;
  -- template settings exist
  for r in select s->>'key' k from cfg.business_template t, jsonb_array_elements(t.content->'settings') s
           where not exists (select 1 from cfg.setting_definition d where d.key = s->>'key') loop
    raise exception 'template key missing %', r.k; end loop;
  -- template settings at an allowed level
  for r in select s->>'key' k, s->>'level' l from cfg.business_template t, jsonb_array_elements(t.content->'settings') s
           join cfg.setting_definition d on d.key = s->>'key' where not (s->>'level' = any(d.allowed_levels)) loop
    raise exception 'template level not allowed % %', r.k, r.l; end loop;
  -- template role codes exist
  for r in select x k from cfg.business_template t, jsonb_array_elements_text(t.content->'role_templates') x
           where not exists (select 1 from iam.role_template rt where rt.code = x) loop
    raise exception 'template role missing %', r.k; end loop;
  -- notification escalation keys exist
  for r in select code, escalation_setting_key k from ntf.notification_type where escalation_setting_key is not null
           and not exists (select 1 from cfg.setting_definition d where d.key = escalation_setting_key) loop
    raise exception 'escalation key missing % %', r.code, r.k; end loop;
  raise notice 'features=% permissions=% (tenant=%, platform=%) role_templates=% template_grants=% settings=% business_templates=% notification_types=%',
    (select count(*) from plt.feature), (select count(*) from iam.permission),
    (select count(*) from iam.permission where realm='TENANT'), (select count(*) from iam.permission where realm='PLATFORM'),
    (select count(*) from iam.role_template), (select count(*) from iam.role_template_permission),
    (select count(*) from cfg.setting_definition), (select count(*) from cfg.business_template), (select count(*) from ntf.notification_type);
end $$;
-- append-only + RLS behaviour of G4 tables as app_runtime
insert into plt.tenant (id, slug, legal_name, trade_name) values ('11111111-1111-7111-8111-111111111111','t-one','T1 Ltd','T1'),('22222222-2222-7222-8222-222222222222','t-two','T2 Ltd','T2');
set role app_runtime;
set app.tenant_id = '11111111-1111-7111-8111-111111111111';
insert into aud.audit_entry (id, tenant_id, actor_kind, actor_label, action) values ('0190f6d1-0000-7000-8000-000000000001','11111111-1111-7111-8111-111111111111','SYSTEM','job','config.setting.changed');
do $$ begin
  begin update aud.audit_entry set note = 'x'; raise exception 'audit update allowed'; exception when insufficient_privilege then null; end;
  begin insert into aud.audit_entry (id, tenant_id, actor_kind, actor_label, action) values ('0190f6d1-0000-7000-8000-000000000002','22222222-2222-7222-8222-222222222222','SYSTEM','job','x.y.z'); raise exception 'cross-tenant audit insert allowed';
  exception when insufficient_privilege then null; end;
  begin perform 1 from aud.audit_entry_default; raise exception 'direct partition access allowed'; exception when insufficient_privilege then null; end;
  if (select count(*) from aud.audit_entry) <> 1 then raise exception 'audit visibility wrong'; end if;
end $$;
insert into cfg.config_version (tenant_id, current_version) values ('11111111-1111-7111-8111-111111111111', 1);
set app.tenant_id = '22222222-2222-7222-8222-222222222222';
do $$ begin
  if (select count(*) from aud.audit_entry) <> 0 then raise exception 'tenant 2 sees tenant 1 audit'; end if;
  if (select count(*) from cfg.config_version) <> 0 then raise exception 'tenant 2 sees tenant 1 config_version'; end if;
  if (select count(*) from cfg.setting_definition) = 0 then raise exception 'runtime cannot read setting definitions'; end if;
  begin insert into cfg.setting_definition (id,key,owner_context,name,value_type,default_value,allowed_levels,fr_refs) values (gen_random_uuid(),'x.y','x','{"en":"x"}','BOOLEAN','true','{TENANT}','{X}'); raise exception 'runtime wrote registry';
  exception when insufficient_privilege then null; end;
end $$;
reset role; reset app.tenant_id;
do $$ begin
  if not exists (select 1 from pg_trigger t join pg_class c on c.oid=t.tgrelid where c.relname like 'audit_entry_y%' and t.tgname like '%truncate_guard') then
    raise exception 'late partition lacks truncate guard'; end if;
end $$;
reset role;
rollback;
