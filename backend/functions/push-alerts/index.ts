// Sends an alert only for a trusted database webhook. Supabase remains the database.
import { SignJWT, importPKCS8 } from 'npm:jose@5.9.6';
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';

async function accessToken(sa: { client_email: string; private_key: string }): Promise<string> {
  const jwt = await new SignJWT({ scope: 'https://www.googleapis.com/auth/firebase.messaging' })
    .setProtectedHeader({ alg: 'RS256', typ: 'JWT' }).setIssuer(sa.client_email)
    .setAudience('https://oauth2.googleapis.com/token').setIssuedAt().setExpirationTime('5m')
    .sign(await importPKCS8(sa.private_key, 'RS256'));
  const reply = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: jwt }),
  });
  if (!reply.ok) throw new Error(`Google OAuth status ${reply.status}`);
  const { access_token } = await reply.json();
  if (typeof access_token !== 'string') throw new Error('Missing Google OAuth token');
  return access_token;
}

function matches(actual: string, expected: string): boolean {
  const enc = new TextEncoder();
  const left = enc.encode(actual), right = enc.encode(expected);
  if (left.length !== right.length) return false;
  let diff = 0;
  for (let i = 0; i < left.length; i++) diff |= left[i] ^ right[i];
  return diff === 0;
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return new Response(null, { status: 405 });
  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const secretReply = await fetch(`${supabaseUrl}/rest/v1/rpc/get_push_webhook_secret`, {
    method: 'POST',
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}`, 'Content-Type': 'application/json' },
    body: '{}',
  });
  if (!secretReply.ok) return new Response(null, { status: 502 });
  const webhook: unknown = await secretReply.json();
  if (typeof webhook !== 'string' || !matches(req.headers.get('x-masar-push') ?? '', webhook)) {
    return new Response(null, { status: 401 });
  }
  try {
    const { id } = await req.json();
    if (typeof id !== 'string' || !/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(id)) {
      return new Response(null, { status: 400 });
    }
    const sb = createClient(supabaseUrl, serviceKey);
    const { data: alert, error } = await sb.from('alerts').select('parent_id,org_id,severity').eq('id', id).maybeSingle();
    if (error) throw error;
    if (!alert) return new Response(null, { status: 404 });
    let userIds: string[] = [];
    if (alert.parent_id) userIds = [alert.parent_id];
    else if (alert.org_id) {
      const admins = await sb.from('profiles').select('id').eq('org_id', alert.org_id).in('role', ['school_admin', 'operator_admin']);
      if (admins.error) throw admins.error;
      userIds = admins.data.map((profile: { id: string }) => profile.id);
    }
    if (!userIds.length) return Response.json({ sent: 0 });
    const devices = await sb.from('device_tokens').select('token,user_id').in('user_id', userIds);
    if (devices.error) throw devices.error;
    if (!devices.data.length) return Response.json({ sent: 0 });

    const config = Deno.env.get('FIREBASE_SERVICE_ACCOUNT_B64');
    if (!config) throw new Error('Missing Firebase configuration');
    const sa = JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(config), (c) => c.charCodeAt(0))));
    const bearer = await accessToken(sa);
    const url = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;
    let sent = 0, failed = 0;
    for (const { token, user_id } of devices.data) {
      const r = await fetch(url, {
        method: 'POST', headers: { Authorization: `Bearer ${bearer}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({ message: { token, notification: {
          title: alert.severity === 'emergency' ? 'تنبيه عاجل من مسار' : 'إشعار جديد من مسار',
          body: 'افتح التطبيق للاطلاع على التفاصيل.',
        }, data: { alertId: id } } }),
      });
      if (r.ok) sent++;
      else {
        failed++;
        const body = await r.json().catch(() => ({}));
        const code = body.error?.details?.find((d: { errorCode?: string }) => d.errorCode)?.errorCode;
        if (code === 'UNREGISTERED') await sb.from('device_tokens').delete().eq('token', token).eq('user_id', user_id);
        console.warn('FCM request failed', r.status, code ?? 'unknown');
      }
    }
    return Response.json({ sent, failed }, { status: sent ? 200 : 502 });
  } catch (e) {
    console.error('Push failed:', e instanceof Error ? `${e.name}: ${e.message}` : JSON.stringify(e));
    return new Response(null, { status: 502 });
  }
});
