-- Org-level settings: theme/branding, SMS provider connection, subscription record.
-- School scope: school_admin manages theme + SMS for OWN org. Platform scope: operator_admin
-- manages everything across ALL orgs (dedicated control panel), incl. subscriptions.
-- Secrets (provider API keys) live only in Supabase Vault via save_sms_credentials(); never in this table.

create table if not exists org_settings (
  org_id uuid primary key references organizations(id) on delete cascade,
  -- theme / branding (school scope)
  app_name text not null default 'مسار',
  color_primary text not null default '#10282C' check (color_primary ~ '^#[0-9A-Fa-f]{6}$'),
  color_accent  text not null default '#F2B33D' check (color_accent  ~ '^#[0-9A-Fa-f]{6}$'),
  color_bg      text not null default '#F6F0E6' check (color_bg      ~ '^#[0-9A-Fa-f]{6}$'),
  -- SMS provider connection (school scope to configure; real sends need a paid provider account)
  sms_provider text not null default 'none' check (sms_provider in ('none','taqnyat','twilio','unifonic')),
  sms_sender_name text,
  sms_enabled boolean not null default false,
  sms_credentials_secret_id uuid,             -- vault secret id; value never exposed to clients
  -- subscription record (platform scope only; schools see it read-only)
  subscription_plan text not null default 'trial' check (subscription_plan in ('trial','basic','pro','enterprise')),
  subscription_status text not null default 'active' check (subscription_status in ('active','past_due','cancelled','expired')),
  subscription_valid_until date,
  updated_at timestamptz not null default now()
);

alter table org_settings enable row level security;

-- read: admins of the org (school scope) and platform (all orgs)
create policy org_settings_read on org_settings for select
  using (my_role() = 'operator_admin'
         or (my_role() = 'school_admin' and org_id = my_org()));

-- write: school admin own org; platform any org (subscription columns still platform-only via trigger)
create policy org_settings_write on org_settings for insert
  with check (my_role() = 'operator_admin'
              or (my_role() = 'school_admin' and org_id = my_org()));
create policy org_settings_update on org_settings for update
  using (my_role() = 'operator_admin'
         or (my_role() = 'school_admin' and org_id = my_org()));

-- platform-only subscription columns + SMS enablement guard
create or replace function org_settings_guard() returns trigger
  language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' then
    if (new.subscription_plan is distinct from old.subscription_plan
        or new.subscription_status is distinct from old.subscription_status
        or new.subscription_valid_until is distinct from old.subscription_valid_until)
       and my_role() is distinct from 'operator_admin' then
      raise exception 'subscription fields are managed by the platform (operator_admin) only';
    end if;
  end if;
  if new.sms_enabled and (new.sms_provider = 'none' or new.sms_credentials_secret_id is null or new.sms_sender_name is null) then
    raise exception 'cannot enable SMS before provider, sender name and API key are all saved';
  end if;
  new.updated_at := now();
  return new;
end $$;

drop trigger if exists org_settings_guard on org_settings;
create trigger org_settings_guard before insert or update on org_settings
  for each row execute function org_settings_guard();

-- Save the provider API key into Vault and attach it to the caller's org. Key never returns to the client.
create or replace function save_sms_credentials(p_provider text, p_sender_name text, p_api_key text)
  returns void language plpgsql security definer set search_path = public as $$
declare
  oid uuid;
  sid uuid;
begin
  if my_role() not in ('school_admin','operator_admin') then
    raise exception 'not allowed';
  end if;
  if p_provider not in ('taqnyat','twilio','unifonic') then
    raise exception 'unknown provider';
  end if;
  oid := my_org();
  -- idempotent: replace any previously saved key for this org (vault secret names are unique)
  delete from vault.secrets where name = 'sms-' || oid::text;
  sid := vault.create_secret(p_api_key, 'sms-' || oid::text, 'SMS provider API key for org ' || oid::text);
  insert into org_settings (org_id, sms_provider, sms_sender_name, sms_credentials_secret_id)
  values (oid, p_provider, p_sender_name, sid)
  on conflict (org_id) do update
    set sms_provider = excluded.sms_provider,
        sms_sender_name = excluded.sms_sender_name,
        sms_credentials_secret_id = excluded.sms_credentials_secret_id;
end $$;

revoke all on function save_sms_credentials(text, text, text) from public;
grant execute on function save_sms_credentials(text, text, text) to authenticated;

-- Public branding (theme) for apps before login. View exposes ONLY branding columns.
create or replace view org_theme_public as
  select org_id, app_name, color_primary, color_accent, color_bg from org_settings;
grant select on org_theme_public to anon, authenticated;

-- Platform-wide visibility for the control panel
create policy org_platform_read on organizations for select using (my_role() = 'operator_admin');
create policy profiles_platform_read on profiles for select using (my_role() = 'operator_admin');

-- seed demo orgs
insert into org_settings (org_id) values
  ('10a58bb2-2c28-422c-b1d2-22884cd695e6'),
  ('0622c834-c0fd-4f09-8814-586e9aa517aa')
on conflict (org_id) do nothing;

grant select, insert, update on org_settings to authenticated;

-- platform can register new schools from the control panel
create policy org_platform_write on organizations for insert with check (my_role() = 'operator_admin');
