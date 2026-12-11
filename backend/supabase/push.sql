create extension if not exists pg_net;

create table if not exists device_tokens (
  token text primary key,
  user_id uuid not null references profiles(id) on delete cascade default auth.uid(),
  platform text,
  created_at timestamptz not null default now()
);
alter table device_tokens enable row level security;
create policy dt_own on device_tokens for select using (user_id = auth.uid());
create policy dt_own_ins on device_tokens for insert with check (user_id = auth.uid());
create policy dt_own_del on device_tokens for delete using (user_id = auth.uid());
grant select, insert, delete on device_tokens to authenticated;

create or replace function push_alert_webhook() returns trigger language plpgsql security definer set search_path = public as $F$
declare wh text;
begin
  select decrypted_secret into wh from vault.decrypted_secrets where name = 'masar_push_webhook';
  if wh is not null then
    perform net.http_post(
      url := 'https://wdvwhtidcwanttvasaav.supabase.co/functions/v1/push-alerts',
      headers := jsonb_build_object('Content-Type','application/json','x-masar-push', wh),
      body := jsonb_build_object('id', new.id)
    );
  end if;
  return new;
end $F$;

drop trigger if exists alert_push on alerts;
create trigger alert_push after insert on alerts for each row execute function push_alert_webhook();

-- webhook shared secret, generated server-side; the value never leaves the database
delete from vault.secrets where name = 'masar_push_webhook';
select vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'masar_push_webhook', 'shared webhook secret for push-alerts edge function');

-- the edge function reads the expected webhook secret through this RPC (service role only)
create or replace function public.get_push_webhook_secret()
returns text language sql stable security definer set search_path = vault as $F$
  select decrypted_secret from vault.decrypted_secrets where name = 'masar_push_webhook' limit 1
$F$;
revoke execute on function public.get_push_webhook_secret() from public, anon, authenticated;
grant execute on function public.get_push_webhook_secret() to service_role;

-- upsert from the client needs update; the edge function runs as service_role
grant update on device_tokens to authenticated;
create policy dt_own_upd on device_tokens for update using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, update, delete on device_tokens to service_role;
grant select on alerts, profiles to service_role;
