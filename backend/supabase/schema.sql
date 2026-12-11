-- Masar (working name) schema. PostgreSQL + PostGIS. Designed for Supabase, portable to plain Postgres.
-- Firebase is NOT used as a database. Auth: phone OTP (Supabase Auth). Push: FCM tokens stored in device_tokens.
create extension if not exists postgis;
create extension if not exists pgcrypto;

create type user_role as enum ('parent','driver','school_admin','operator_admin');
create type trip_kind as enum ('morning','afternoon');
create type trip_status as enum ('scheduled','active','completed','cancelled');
create type stop_event_kind as enum ('boarded','dropped','absent','arrived');

create table organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  kind text not null check (kind in ('school','operator')),
  city text,
  created_at timestamptz not null default now()
);

create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role user_role not null,
  full_name text not null,
  phone text unique,
  org_id uuid references organizations(id),
  created_at timestamptz not null default now()
);

create table vehicles (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  plate text not null,
  model text,
  seats int not null default 20,
  unique (org_id, plate)
);

create table drivers (
  profile_id uuid primary key references profiles(id) on delete cascade,
  vehicle_id uuid references vehicles(id),
  license_valid_until date,
  verified_at timestamptz,          -- set by school/operator admin after document check
  verified_by uuid references profiles(id)
);

create table students (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references organizations(id),
  full_name text not null,
  grade text,
  created_at timestamptz not null default now()
);

create table guardians (
  student_id uuid references students(id) on delete cascade,
  parent_id uuid references profiles(id) on delete cascade,
  relation text,
  primary key (student_id, parent_id)
);

create table routes (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  school_id uuid not null references organizations(id),
  name text not null,
  kind trip_kind not null,
  driver_id uuid references drivers(profile_id),
  vehicle_id uuid references vehicles(id),
  starts_at time
);

create table route_stops (
  id uuid primary key default gen_random_uuid(),
  route_id uuid not null references routes(id) on delete cascade,
  seq int not null,
  name text not null,
  location geography(Point,4326) not null,
  student_id uuid references students(id),   -- null for the school stop
  planned_offset_min int,
  unique (route_id, seq)
);

create table trips (
  id uuid primary key default gen_random_uuid(),
  route_id uuid not null references routes(id),
  trip_date date not null,
  status trip_status not null default 'scheduled',
  started_at timestamptz,
  ended_at timestamptz,
  unique (route_id, trip_date)
);

-- Live position. Keep only the latest row per trip in a hot table, history in trip_points.
create table trip_live (
  trip_id uuid primary key references trips(id) on delete cascade,
  location geography(Point,4326) not null,
  heading real,
  speed_mps real,
  updated_at timestamptz not null default now()
);

create table trip_points (
  id bigserial primary key,
  trip_id uuid not null references trips(id) on delete cascade,
  location geography(Point,4326) not null,
  recorded_at timestamptz not null default now()
);
create index on trip_points (trip_id, recorded_at);

create table stop_events (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references trips(id) on delete cascade,
  stop_id uuid references route_stops(id),
  student_id uuid references students(id),
  kind stop_event_kind not null,
  at timestamptz not null default now(),
  recorded_by uuid references profiles(id)
);

create table absences (
  student_id uuid references students(id) on delete cascade,
  day date not null,
  reported_by uuid references profiles(id),
  primary key (student_id, day)
);

create table alerts (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid not null references profiles(id) on delete cascade,
  student_id uuid references students(id),
  title text not null,
  body text not null,
  severity text not null default 'info' check (severity in ('info','warning','emergency')),
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create table emergencies (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid references trips(id),
  raised_by uuid not null references profiles(id),
  location geography(Point,4326),
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);

create table device_tokens (
  profile_id uuid references profiles(id) on delete cascade,
  token text not null,
  platform text,
  primary key (profile_id, token)
);

-- Phase 2 (payments): plans, subscriptions, invoices. Not part of the first release.

-- ---------- helper functions (security definer, avoid RLS recursion) ----------
create or replace function my_role() returns user_role language sql stable security definer set search_path = public as
$$ select role from profiles where id = auth.uid() $$;

create or replace function my_org() returns uuid language sql stable security definer set search_path = public as
$$ select org_id from profiles where id = auth.uid() $$;

create or replace function is_guardian_of(sid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists(select 1 from guardians g where g.student_id = sid and g.parent_id = auth.uid()) $$;

create or replace function parent_can_see_trip(tid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists(
     select 1 from trips t join route_stops s on s.route_id = t.route_id
     join guardians g on g.student_id = s.student_id
     where t.id = tid and g.parent_id = auth.uid()) $$;

create or replace function driver_owns_trip(tid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists(select 1 from trips t join routes r on r.id = t.route_id where t.id = tid and r.driver_id = auth.uid()) $$;

-- ---------- row level security ----------
alter table organizations enable row level security;
alter table profiles enable row level security;
alter table vehicles enable row level security;
alter table drivers enable row level security;
alter table students enable row level security;
alter table guardians enable row level security;
alter table routes enable row level security;
alter table route_stops enable row level security;
alter table trips enable row level security;
alter table trip_live enable row level security;
alter table trip_points enable row level security;
alter table stop_events enable row level security;
alter table absences enable row level security;
alter table alerts enable row level security;
alter table emergencies enable row level security;
alter table device_tokens enable row level security;

-- profiles: self, plus admins of same org
create policy profiles_self on profiles for select using (id = auth.uid());
create policy profiles_admin on profiles for select using (my_role() in ('school_admin','operator_admin') and org_id = my_org());
create policy profiles_update_self on profiles for update using (id = auth.uid());

create policy org_read on organizations for select using (id = my_org() or my_role() = 'parent');

-- students: guardians see their children; school admins see their school
create policy students_parent on students for select using (is_guardian_of(id));
create policy students_admin on students for all using (my_role() = 'school_admin' and school_id = my_org());

create policy guardians_parent on guardians for select using (parent_id = auth.uid());
create policy guardians_admin on guardians for all using (my_role() = 'school_admin' and exists(select 1 from students s where s.id = student_id and s.school_id = my_org()));

-- routes and stops
create policy routes_admin on routes for all using (my_role() in ('school_admin','operator_admin') and (org_id = my_org() or school_id = my_org()));
create policy routes_driver on routes for select using (driver_id = auth.uid());
create policy routes_parent on routes for select using (exists(select 1 from route_stops s join guardians g on g.student_id = s.student_id where s.route_id = routes.id and g.parent_id = auth.uid()));
create policy stops_driver on route_stops for select using (exists(select 1 from routes r where r.id = route_id and r.driver_id = auth.uid()));
create policy stops_parent on route_stops for select using (student_id is null and exists(select 1 from route_stops me join guardians g on g.student_id = me.student_id where me.route_id = route_stops.route_id and g.parent_id = auth.uid()) or is_guardian_of(student_id));
create policy stops_admin on route_stops for all using (my_role() in ('school_admin','operator_admin') and exists(select 1 from routes r where r.id = route_id and (r.org_id = my_org() or r.school_id = my_org())));

-- trips and live location: driver writes, parent reads only trips that carry their child
create policy trips_driver on trips for all using (driver_owns_trip(id));
create policy trips_parent on trips for select using (parent_can_see_trip(id));
create policy trips_admin on trips for select using (my_role() in ('school_admin','operator_admin') and exists(select 1 from routes r where r.id = route_id and (r.org_id = my_org() or r.school_id = my_org())));

create policy live_driver on trip_live for all using (driver_owns_trip(trip_id)) with check (driver_owns_trip(trip_id));
create policy live_parent on trip_live for select using (parent_can_see_trip(trip_id) and exists(select 1 from trips t where t.id = trip_id and t.status = 'active'));
create policy live_admin on trip_live for select using (my_role() in ('school_admin','operator_admin'));

create policy points_driver on trip_points for insert with check (driver_owns_trip(trip_id));
create policy points_admin on trip_points for select using (my_role() in ('school_admin','operator_admin'));
-- Parents do not read raw history: only the live row.

create policy events_driver on stop_events for all using (driver_owns_trip(trip_id)) with check (driver_owns_trip(trip_id));
create policy events_parent on stop_events for select using (is_guardian_of(student_id));
create policy events_admin on stop_events for select using (my_role() in ('school_admin','operator_admin'));

create policy absences_parent on absences for all using (is_guardian_of(student_id)) with check (is_guardian_of(student_id));
create policy absences_driver on absences for select using (exists(select 1 from route_stops s join routes r on r.id = s.route_id where s.student_id = absences.student_id and r.driver_id = auth.uid()));
create policy absences_admin on absences for select using (my_role() = 'school_admin');

create policy alerts_own on alerts for select using (parent_id = auth.uid());
create policy alerts_mark_read on alerts for update using (parent_id = auth.uid());

create policy emerg_raise on emergencies for insert with check (raised_by = auth.uid());
create policy emerg_read on emergencies for select using (raised_by = auth.uid() or my_role() in ('school_admin','operator_admin'));

create policy tokens_own on device_tokens for all using (profile_id = auth.uid()) with check (profile_id = auth.uid());

create policy vehicles_org on vehicles for all using (my_role() in ('school_admin','operator_admin') and org_id = my_org());
create policy vehicles_driver on vehicles for select using (exists(select 1 from drivers d where d.vehicle_id = vehicles.id and d.profile_id = auth.uid()));
create policy vehicles_parent on vehicles for select using (exists(select 1 from routes r join route_stops s on s.route_id = r.id join guardians g on g.student_id = s.student_id where r.vehicle_id = vehicles.id and g.parent_id = auth.uid()));
create policy drivers_self on drivers for select using (profile_id = auth.uid());
create policy drivers_parent on drivers for select using (exists(select 1 from routes r join route_stops s on s.route_id = r.id join guardians g on g.student_id = s.student_id where r.driver_id = drivers.profile_id and g.parent_id = auth.uid()));
create policy drivers_admin on drivers for all using (my_role() in ('school_admin','operator_admin'));

-- Notification trigger idea (implemented as an Edge Function or pg_net call, then FCM):
--   on insert into stop_events -> insert alerts for each guardian -> push via FCM.
-- Retention: delete trip_points older than 30 days (scheduled job).
-- ---------- grants (RLS policies decide row access; anon gets nothing) ----------
grant usage on schema public to authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;
grant execute on all functions in schema public to authenticated;
revoke all on all tables in schema public from anon;
-- ---------- realtime for live trip position ----------
alter publication supabase_realtime add table trip_live;
alter publication supabase_realtime add table alerts;
-- ---------- demo seed (organisations only; people need auth users first) ----------
insert into organizations (name, kind, city) values
 ('Demo International School','school','Riyadh'),
 ('Demo Transport Co.','operator','Riyadh');
-- Fix: policy recursion between routes and route_stops. Use security-definer helpers.
create or replace function parent_on_route(rid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists(select 1 from route_stops s join guardians g on g.student_id = s.student_id where s.route_id = rid and g.parent_id = auth.uid()) $$;
create or replace function driver_on_route(rid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists(select 1 from routes r where r.id = rid and r.driver_id = auth.uid()) $$;
create or replace function admin_on_route(rid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select my_role() in ('school_admin','operator_admin') and exists(select 1 from routes r where r.id = rid and (r.org_id = my_org() or r.school_id = my_org())) $$;
grant execute on all functions in schema public to authenticated;
drop policy routes_parent on routes;
drop policy stops_driver on route_stops;
drop policy stops_parent on route_stops;
drop policy stops_admin on route_stops;
drop policy trips_admin on trips;
create policy routes_parent on routes for select using (parent_on_route(id));
create policy stops_driver on route_stops for select using (driver_on_route(route_id));
create policy stops_parent on route_stops for select using (parent_on_route(route_id));
create policy stops_admin on route_stops for all using (admin_on_route(route_id));
create policy trips_admin on trips for select using (admin_on_route(route_id));
-- Fix 2: tenant isolation for admins, revoke access when the session is gone.
create or replace function session_alive() returns boolean language sql stable security definer set search_path = public, auth as
$$ select exists(select 1 from auth.sessions s where s.id = nullif(auth.jwt()->>'session_id','')::uuid and (s.not_after is null or s.not_after > now())) $$;
create or replace function admin_on_trip(tid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists(select 1 from trips t where t.id = tid and admin_on_route(t.route_id)) $$;
create or replace function admin_manages_driver(pid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select my_role() in ('school_admin','operator_admin') and (
     exists(select 1 from profiles p where p.id = pid and p.org_id = my_org())
  or exists(select 1 from routes r where r.driver_id = pid and (r.org_id = my_org() or r.school_id = my_org()))) $$;
create or replace function parent_of_school(oid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists(select 1 from students s join guardians g on g.student_id = s.id where s.school_id = oid and g.parent_id = auth.uid()) $$;
grant execute on all functions in schema public to authenticated;
drop policy live_admin on trip_live;
drop policy points_admin on trip_points;
drop policy events_admin on stop_events;
drop policy emerg_read on emergencies;
drop policy absences_admin on absences;
drop policy drivers_admin on drivers;
drop policy org_read on organizations;
create policy live_admin on trip_live for select using (admin_on_trip(trip_id));
create policy points_admin on trip_points for select using (admin_on_trip(trip_id));
create policy events_admin on stop_events for select using (admin_on_trip(trip_id));
create policy emerg_read on emergencies for select using (raised_by = auth.uid() or (trip_id is not null and admin_on_trip(trip_id)));
create policy absences_admin on absences for select using (my_role() = 'school_admin' and exists(select 1 from students s where s.id = student_id and s.school_id = my_org()));
create policy drivers_admin on drivers for all using (admin_manages_driver(profile_id)) with check (admin_manages_driver(profile_id));
create policy org_read on organizations for select using (id = my_org() or parent_of_school(id));
-- Restrictive guard on every table: a signed-out / revoked session loses access immediately.
do $$ declare t text; begin
  for t in select unnest(array['organizations','profiles','vehicles','drivers','students','guardians','routes','route_stops','trips','trip_live','trip_points','stop_events','absences','alerts','emergencies','device_tokens']) loop
    execute format('drop policy if exists session_alive_guard on %I', t);
    execute format('create policy session_alive_guard on %I as restrictive for all to authenticated using ((select session_alive())) with check ((select session_alive()))', t);
  end loop; end $$;
alter table trip_live add column lat double precision generated always as (st_y(location::geometry)) stored;
alter table trip_live add column lon double precision generated always as (st_x(location::geometry)) stored;
alter table route_stops add column lat double precision generated always as (st_y(location::geometry)) stored;
alter table route_stops add column lon double precision generated always as (st_x(location::geometry)) stored;
-- School/operator admins can see the vehicle and driver name of routes they manage (needed by the dashboard).
create or replace function admin_manages_vehicle(vid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists(select 1 from routes r where r.vehicle_id = vid and admin_on_route(r.id)) $$;
grant execute on all functions in schema public to authenticated;
create policy vehicles_admin_routes on vehicles for select using (admin_manages_vehicle(id));
create policy profiles_admin_drivers on profiles for select using (admin_manages_driver(id));
-- In-app alerts: every boarded/dropped/absent/arrived event alerts the child's guardians.
create or replace function notify_guardians() returns trigger language plpgsql security definer set search_path = public as $$
declare nm text;
begin
  select full_name into nm from students where id = new.student_id;
  insert into alerts (parent_id, student_id, title, body, severity)
  select g.parent_id, new.student_id,
    case new.kind when 'boarded' then 'تم صعود ' || nm
                  when 'dropped' then 'نزل ' || nm || ' من الحافلة'
                  when 'absent' then 'سُجّل غياب ' || nm
                  else 'وصلت الحافلة' end,
    case new.kind when 'boarded' then 'صعد ' || nm || ' الحافلة الساعة ' || to_char(new.at at time zone 'Asia/Riyadh', 'HH12:MI') || '.'
                  when 'dropped' then 'نزل ' || nm || ' من الحافلة الساعة ' || to_char(new.at at time zone 'Asia/Riyadh', 'HH12:MI') || '.'
                  when 'absent' then 'لم يحضر ' || nm || ' اليوم عند نقطة الاستلام.'
                  else 'وصلت الحافلة إلى نقطة ' || nm || '.' end,
    case new.kind when 'absent' then 'warning' else 'info' end
  from guardians g where g.student_id = new.student_id;
  return new;
end $$;
drop trigger if exists stop_event_alerts on stop_events;
create trigger stop_event_alerts after insert on stop_events for each row when (new.student_id is not null) execute function notify_guardians();
-- Parent-reported absences
create table if not exists absences (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references students(id) on delete cascade,
  day date not null default current_date,
  created_at timestamptz not null default now(),
  unique (student_id, day)
);
alter table absences enable row level security;

create or replace function driver_of_student(sid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists (
  select 1 from trips t
  join route_stops rs on rs.route_id = t.route_id
  where t.status = 'active' and rs.student_id = sid and driver_on_route(t.route_id)
) $$;

create policy absences_guardian on absences for select using (exists (select 1 from guardians g where g.student_id = absences.student_id and g.parent_id = auth.uid()));
create policy absences_guardian_ins on absences for insert with check (exists (select 1 from guardians g where g.student_id = absences.student_id and g.parent_id = auth.uid()));
create policy absences_guardian_del on absences for delete using (exists (select 1 from guardians g where g.student_id = absences.student_id and g.parent_id = auth.uid()));
create policy absences_driver on absences for select using (driver_of_student(student_id));
grant select, insert, delete on absences to authenticated;

-- Emergency alerts from the driver to the school
alter table alerts add column if not exists org_id uuid references organizations(id);
alter table alerts alter column parent_id drop not null;
create policy alerts_admin on alerts for select using (org_id is not null and org_id = (select org_id from profiles where id = auth.uid()));

create or replace function raise_emergency(tid uuid) returns void language plpgsql security definer set search_path = public as $$
declare r record;
begin
  select t.route_id, ro.school_id into r from trips t join routes ro on ro.id = t.route_id where t.id = tid;
  if r.route_id is null or not driver_on_route(r.route_id) then raise exception 'not your trip'; end if;
  insert into alerts (org_id, title, body, severity) values (r.school_id, 'بلاغ طوارئ', 'أرسل السائق بلاغ طوارئ أثناء الرحلة. تواصل معه فورا.', 'emergency');
end $$;
-- Join codes: a school gives a code to a guardian; the guardian links the child in the app.
create table if not exists join_codes (
  code text primary key,
  student_id uuid not null references students(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table join_codes enable row level security;
-- No direct access: only the RPC below may read codes.

create or replace function join_child(c text) returns text language plpgsql security definer set search_path = public as $$
declare sid uuid; nm text;
begin
  select student_id into sid from join_codes where code = upper(trim(c));
  if sid is null then return 'not_found'; end if;
  if not session_alive() then return 'denied'; end if;
  insert into guardians (parent_id, student_id) values (auth.uid(), sid) on conflict do nothing;
  select full_name into nm from students where id = sid;
  return nm;
end $$;
grant execute on function join_child(text) to authenticated;

insert into join_codes (code, student_id)
select 'DEMO-1234', s.id from students s where s.full_name = 'سارة' limit 1
on conflict (code) do nothing;
create or replace function add_student(nm text, gr text, rid uuid, stop_name text, lat double precision, lon double precision)
returns uuid language plpgsql security definer set search_path = public as $$
declare sid uuid; org uuid; mx int;
begin
  org := my_org();
  if rid is not null and not admin_on_route(rid) then raise exception 'not your route'; end if;
  if rid is null and my_role() not in ('school_admin','operator_admin') then raise exception 'denied'; end if;
  if rid is not null then
    select school_id into org from routes where id = rid;
  end if;
  insert into students (school_id, full_name, grade) values (org, trim(nm), nullif(trim(gr),'')) returning id into sid;
  if rid is not null and stop_name is not null and trim(stop_name) <> '' then
    select max(seq) into mx from route_stops where route_id = rid;
    -- keep the school stop last: push a trailing school stop one forward
    update route_stops set seq = mx + 1 where route_id = rid and seq = mx and student_id is null;
    insert into route_stops (route_id, seq, name, location, student_id)
    values (rid, mx, trim(stop_name), st_setsrid(st_makepoint(lon, lat), 4326)::geography, sid);
  end if;
  return sid;
end $$;
-- Per-child guardian settings (approach alert) and planned pickup times per stop
alter table route_stops add column if not exists pickup_time time;

create table if not exists guardian_settings (
  guardian_id uuid not null references profiles(id) on delete cascade,
  student_id uuid not null references students(id) on delete cascade,
  approach_min int not null default 5 check (approach_min between 1 and 60),
  primary key (guardian_id, student_id)
);
alter table guardian_settings enable row level security;
create policy gs_own on guardian_settings for all using (guardian_id = auth.uid() and exists (select 1 from guardians g where g.student_id = guardian_settings.student_id and g.parent_id = auth.uid())) with check (guardian_id = auth.uid() and exists (select 1 from guardians g where g.student_id = guardian_settings.student_id and g.parent_id = auth.uid()));
grant select, insert, update on guardian_settings to authenticated;

-- planned times for the demo route (6:30 school start, 4 min between stops)
update route_stops rs set pickup_time = ('06:30'::time - (((select max(seq) from route_stops r2 where r2.route_id = rs.route_id) - rs.seq) * interval '4 minutes'))::time
where pickup_time is null;
alter table guardian_settings alter column guardian_id set default auth.uid();
create or replace function add_route(nm text, driver uuid, veh uuid, lat double precision, lon double precision, kd text default 'morning')
returns uuid language plpgsql security definer set search_path = public as $$
declare rid uuid; org uuid;
begin
  org := my_org();
  if my_role() not in ('school_admin','operator_admin') then raise exception 'denied'; end if;
  if driver is not null and not admin_manages_driver(driver) then raise exception 'not your driver'; end if;
  if veh is not null and not admin_manages_vehicle(veh) then raise exception 'not your vehicle'; end if;
  insert into routes (org_id, school_id, name, kind, driver_id, vehicle_id, starts_at)
  values (org, org, trim(nm), kd::trip_kind, driver, veh, '06:30'::time) returning id into rid;
  insert into route_stops (route_id, seq, name, location, student_id)
  values (rid, 1, (select name from organizations where id = org), st_setsrid(st_makepoint(lon, lat), 4326)::geography, null);
  return rid;
end $$;
grant execute on function add_route(text, uuid, uuid, double precision, double precision, text) to authenticated;
drop function if exists add_route(text, uuid, uuid, double precision, double precision);

-- Push: one FCM token per signed-in device; only its owner may write it.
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
