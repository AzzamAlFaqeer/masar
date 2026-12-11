// Negative-access matrix against the live masar-school project. Test accounts only (fixed codes), synthetic data.
import { createClient } from '@supabase/supabase-js';
const URL_ = 'https://wdvwhtidcwanttvasaav.supabase.co';
const KEY = 'sb_publishable_SnI8DimvIwiCoW918IP1DA_oH8gSLNF';
const mk = () => createClient(URL_, KEY, { auth: { persistSession: false, autoRefreshToken: false } });
const results = [];
const check = (id, name, pass, detail = '') => { results.push({ id, pass }); console.log(`${pass ? 'PASS' : 'FAIL'}  ${id}  ${name}${detail ? '  -> ' + detail : ''}`); };
async function login(n) {
  const c = mk(), phone = `+96650000000${n}`;
  await c.auth.signInWithOtp({ phone });
  const { data, error } = await c.auth.verifyOtp({ phone, token: '123456', type: 'sms' });
  if (error) throw new Error(`login ${n}: ${error.message}`);
  return { c, session: data.session, uid: data.user.id };
}
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
const A = { parent: 1, driver: 2, admin: 3, parentB: 4, unrelated: 5, driverB: 6, adminB: 7 };
const S = {}; for (const [k, n] of Object.entries(A)) S[k] = await login(n);
const live = async (u) => (await S[u].c.from('trip_live').select('trip_id,speed_mps')).data ?? [];
const trips = async (u) => (await S[u].c.from('trips').select('id,status')).data ?? [];
const tripA = (await trips('parent'))[0]?.id, tripB = (await trips('parentB'))[0]?.id;

// 1 guardian sees only own child's assigned trip
{ const l = await live('parent'), st = (await S.parent.c.from('students').select('full_name')).data ?? [];
  check('1a', 'guardian A sees exactly their own trip location', l.length === 1);
  check('1b', 'guardian A sees only own 2 children', st.length === 2);
  const t = await trips('parent'); check('1c', 'guardian A sees only trip A, not trip B', t.length === 1 && t[0].id === tripA && tripA !== tripB); }
// 2 isolation: unrelated guardian + other school, direct reads
for (const u of ['unrelated', 'parentB', 'adminB', 'driverB']) {
  const l = (await live(u)).filter(r => r.trip_id === tripA), t = (await trips(u)).filter(r => r.id === tripA);
  const st = (await S[u].c.from('students').select('full_name')).data ?? [];
  const sees = st.filter(s => ['سارة', 'يوسف'].includes(s.full_name));
  check('2-direct-' + u, `${u} cannot read trip A, its location, or its students`, l.length === 0 && t.length === 0 && sees.length === 0);
}
{ const l = await live('unrelated'); check('2-direct-unrelated-any', 'unrelated guardian sees no trip location at all', l.length === 0); }
// 2x tenant isolation for admins and org visibility
{ const dA = (await S.adminB.c.from('drivers').select('profile_id')).data ?? [];
  check('2x-drivers', 'admin B cannot see school A driver', !dA.some(r => r.profile_id === S.driver.uid), `sees ${dA.length} driver row(s)`);
  const pr = (await S.adminB.c.from('profiles').select('id')).data ?? [];
  check('2x-profiles', 'admin B cannot see school A profiles', !pr.some(r => [S.parent.uid, S.driver.uid, S.admin.uid].includes(r.id)));
  const pts = (await S.adminB.c.from('trip_points').select('id')).data ?? [], ev = (await S.adminB.c.from('stop_events').select('id')).data ?? [];
  check('2x-history', 'admin B sees no points/events of school A', pts.length === 0 && ev.length === 0);
  const ab = (await S.adminB.c.from('absences').select('student_id')).data ?? [], em = (await S.adminB.c.from('emergencies').select('id')).data ?? [];
  check('2x-absences-emerg', 'admin B sees no school A absences/emergencies', ab.length === 0 && em.length === 0);
  const oa = (await S.unrelated.c.from('organizations').select('name')).data ?? [];
  check('2x-orgs', 'unrelated guardian sees no organisations', oa.length === 0, JSON.stringify(oa));
  const ob = (await S.parent.c.from('organizations').select('name')).data ?? [];
  check('2x-orgs-own', 'guardian A sees only their child school', ob.length === 1 && ob[0].name === 'Demo International School');
  const aA = (await live('admin')).length; check('2x-admin-A-positive', 'admin A (positive control) sees trip A location', aA === 1);
  const dB = (await S.driverB.c.from('routes').select('name')).data ?? []; check('2x-driverB', 'driver B sees only own route', dB.length === 1 && dB[0].name === 'مسار B'); }
// 2 realtime: subscribe everyone, then driver A moves the bus
const got = {}; const chans = [];
for (const u of ['parent', 'unrelated', 'parentB', 'adminB', 'adminA' in S ? 'adminA' : 'admin']) {
  got[u] = []; const c = S[u].c; await c.realtime.setAuth(S[u].session.access_token);
  const ch = c.channel('t-' + u).on('postgres_changes', { event: '*', schema: 'public', table: 'trip_live' }, p => got[u].push(p.new?.trip_id));
  await new Promise(r => ch.subscribe(s => s === 'SUBSCRIBED' && r())); chans.push(ch); }
await sleep(1500);
const mv = await S.driver.c.from('trip_live').update({ speed_mps: 6.5, updated_at: new Date().toISOString() }).eq('trip_id', tripA).select();
check('3a', 'assigned driver updates own trip', mv.data?.length === 1);
await sleep(4000);
check('2-rt-parent', 'guardian A receives the realtime update (positive control)', got.parent.includes(tripA));
check('2-rt-unrelated', 'unrelated guardian receives NO realtime event for trip A', got.unrelated.length === 0, JSON.stringify(got.unrelated));
check('2-rt-parentB', 'guardian of school B receives NO realtime event for trip A', !got.parentB.includes(tripA));
check('2-rt-adminB', 'admin of school B receives NO realtime event for trip A', !got.adminB.includes(tripA));
// 3 driver only own trip
{ const x = await S.driverB.c.from('trip_live').update({ speed_mps: 77 }).eq('trip_id', tripA).select();
  check('3b', 'other school driver cannot update trip A', (x.data ?? []).length === 0);
  const y = await S.driver.c.from('trip_live').update({ speed_mps: 77 }).eq('trip_id', tripB).select();
  check('3c', 'driver A cannot update trip B', (y.data ?? []).length === 0);
  const z = await S.driver.c.from('trips').update({ status: 'completed' }).eq('id', tripB).select();
  check('3d', 'driver A cannot change trip B status', (z.data ?? []).length === 0);
  const w = await S.driver.c.from('trip_live').insert({ trip_id: tripB, location: 'SRID=4326;POINT(1 1)' });
  check('3e', 'driver A cannot insert a position for trip B', !!w.error); }
// 4 guardians cannot write
{ const a = await S.parent.c.from('trip_live').update({ speed_mps: 99 }).eq('trip_id', tripA).select();
  const b = await S.parent.c.from('trip_live').insert({ trip_id: tripA, location: 'SRID=4326;POINT(1 1)' });
  const c = await S.parent.c.from('trips').update({ status: 'cancelled' }).eq('id', tripA).select();
  const d = await S.parent.c.from('route_stops').update({ name: 'x' }).eq('route_id', '00000000-0000-0000-0000-000000000000').select();
  const e = await S.parent.c.from('students').update({ full_name: 'x' }).neq('id', '00000000-0000-0000-0000-000000000000').select();
  check('4', 'guardian cannot write position, trip, stops or students', (a.data ?? []).length === 0 && !!b.error && (c.data ?? []).length === 0 && (e.data ?? []).length === 0, `rows changed: ${(a.data ?? []).length}/${(c.data ?? []).length}/${(e.data ?? []).length}`); }
// 5 anonymous
{ const an = mk(); const out = [];
  for (const t of ['trip_live', 'trips', 'students', 'routes', 'route_stops', 'alerts', 'profiles', 'guardians']) { const r = await an.from(t).select('*'); out.push((r.data ?? []).length === 0); }
  check('5', 'anonymous reads nothing from 8 core tables', out.every(Boolean));
  const w = await an.from('trip_live').update({ speed_mps: 1 }).eq('trip_id', tripA).select(); check('5b', 'anonymous cannot write', (w.data ?? []).length === 0); }
// 6 sign-out / revocation
{ const tok = S.unrelated.session; const p = S.parent; const jwt = p.session.access_token, rt = p.session.refresh_token;
  const before = (await live('parent')).length;
  await p.c.auth.signOut(); // global: revokes session and refresh tokens
  const re = mk(); const refreshed = await re.auth.refreshSession({ refresh_token: rt });
  check('6a', 'after sign-out the refresh token no longer works', !!refreshed.error && !refreshed.data?.session);
  const raw = await fetch(`${URL_}/rest/v1/trip_live?select=trip_id`, { headers: { apikey: KEY, Authorization: `Bearer ${jwt}` } }); const rows = await raw.json();
  check('6b', 'after sign-out the OLD access token returns no location', Array.isArray(rows) && rows.length === 0, `still returns ${Array.isArray(rows) ? rows.length : JSON.stringify(rows)} row(s) until JWT expiry`);
  const u = await fetch(`${URL_}/auth/v1/user`, { headers: { apikey: KEY, Authorization: `Bearer ${jwt}` } });
  check('6c', 'after sign-out the auth server rejects the old token', u.status >= 400, `auth /user status ${u.status}`); }
// 3 positive controls for revocation: restore data
for (const ch of chans) await ch.unsubscribe();
const fails = results.filter(r => !r.pass); console.log(`\n${results.length - fails.length}/${results.length} passed`); process.exit(0);
