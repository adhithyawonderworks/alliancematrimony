import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { isIP } from 'node:net';

const origins = new Set(['https://www.alliancematrimony.online', 'https://alliancematrimony.online']);
const url = Deno.env.get('SUPABASE_URL');
const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
if (!url || !key) throw new Error('App statistics is not configured');
const admin = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });

function reply(origin: string, body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: {
    'Content-Type': 'application/json',
    'Cache-Control': 'no-store',
    'Access-Control-Allow-Origin': origin,
    'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    'Vary': 'Origin',
  } });
}

function location(request: Request, name: string) {
  return (request.headers.get(name) ?? '').trim().slice(0, 100);
}

function statisticsFilters(value: unknown) {
  if (value === undefined) value = {};
  if (!value || typeof value !== 'object' || Array.isArray(value)) return null;
  const input = value as Record<string, unknown>;
  const filters: Record<string, string> = {};
  for (const key of ['name', 'email', 'phone', 'location', 'excludeIp']) {
    const item = input[key] === undefined ? '' : input[key];
    if (typeof item !== 'string' || item.length > 100) return null;
    filters[key] = item.trim();
  }
  return filters;
}

Deno.serve(async (request) => {
  const origin = request.headers.get('origin') ?? '';
  if (origin && !origins.has(origin)) return new Response('Forbidden', { status: 403 });
  if (request.method === 'OPTIONS') return reply(origin, {});
  if (request.method !== 'POST') return reply(origin, { error: 'Method not allowed' }, 405);
  try {
    const token = request.headers.get('authorization')?.match(/^Bearer\s+(.+)$/i)?.[1];
    if (!token) return reply(origin, { error: 'Authentication required' }, 401);
    const { data: auth, error: authError } = await admin.auth.getUser(token);
    if (authError || !auth.user) return reply(origin, { error: 'Authentication required' }, 401);
    const body = await request.json();
    if (body.action === 'signup' || body.action === 'login') {
      const { data: claims, error: claimsError } = await admin.auth.getClaims(token);
      if (claimsError || typeof claims?.claims?.session_id !== 'string' ||
          !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(claims.claims.session_id)) {
        return reply(origin, { error: 'Invalid session' }, 401);
      }
      const forwarded = (request.headers.get('x-forwarded-for') ?? '').split(',')[0].trim();
      const connecting = (request.headers.get('cf-connecting-ip') ?? '').trim();
      const ip = isIP(connecting) ? connecting : isIP(forwarded) ? forwarded : null;
      const { error } = await admin.from('app_auth_events').insert({
        user_id: auth.user.id,
        session_id: claims.claims.session_id,
        event_type: body.action,
        ip_address: ip,
        country: location(request, 'cf-ipcountry'),
        region: location(request, 'cf-region'),
        city: location(request, 'cf-ipcity'),
        email: auth.user.email ?? '',
        phone: auth.user.phone || String(auth.user.user_metadata?.membership_phone ?? ''),
      });
      if (error && error.code !== '23505') throw error;
      return reply(origin, { recorded: true });
    }

    if (body.action !== 'statistics' && body.action !== 'account_summary') {
      return reply(origin, { error: 'Unknown action' }, 400);
    }
    if (!origin || !auth.user.email_confirmed_at) return reply(origin, { error: 'Administrator access required' }, 403);
    const { data: allowed, error: allowedError } = await admin.from('website_statistics_admins')
      .select('user_id').eq('user_id', auth.user.id).maybeSingle();
    if (allowedError) throw allowedError;
    if (!allowed) return reply(origin, { error: 'Administrator access required' }, 403);
    if (body.action === 'account_summary') {
      const { data, error } = await admin.rpc('alma_account_statistics');
      if (error) throw error;
      if (!data) throw new Error('Account statistics returned no data');
      return reply(origin, data);
    }
    const { date, page, type } = body;
    const filters = statisticsFilters(body.filters);
    if (typeof date !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(date) ||
        !Number.isInteger(page) || page < 0 || page > 10000 || !['signup', 'login'].includes(type)) {
      return reply(origin, { error: 'Invalid date, page or type' }, 400);
    }
    if (!filters) return reply(origin, { error: 'Invalid filters' }, 400);
    const start = new Date(`${date}T00:00:00+05:30`);
    if (Number.isNaN(start.getTime()) || new Date(start.getTime() + 19800000).toISOString().slice(0, 10) !== date) {
      return reply(origin, { error: 'Invalid date' }, 400);
    }
    const end = new Date(start.getTime() + 86400000);
    const { data, error } = await admin.rpc('filtered_app_statistics', {
      p_from: start.toISOString(), p_to: end.toISOString(), p_page: page, p_type: type,
      p_name: filters.name, p_email: filters.email, p_phone: filters.phone,
      p_location: filters.location, p_exclude_ip: filters.excludeIp,
    });
    if (error) throw error;
    if (!data) throw new Error('App statistics returned no data');
    return reply(origin, data);
  } catch (error) {
    console.error('App statistics error', error);
    return reply(origin, { error: 'Unable to process app statistics' }, 500);
  }
});
