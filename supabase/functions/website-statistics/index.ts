import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { isIP } from 'node:net';

const origins = new Set(['https://www.alliancematrimony.online', 'https://alliancematrimony.online']);
const url = Deno.env.get('SUPABASE_URL');
const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
if (!url || !key) throw new Error('Website statistics is not configured');
const admin = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });

function response(origin: string, body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json',
      'Cache-Control': 'no-store',
      'Access-Control-Allow-Origin': origin,
      'Access-Control-Allow-Headers': 'authorization, apikey, content-type',
      'Access-Control-Allow-Methods': 'POST, OPTIONS',
      'Vary': 'Origin',
    },
  });
}

function locationHeader(request: Request, name: string) {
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
  if (!origins.has(origin)) return new Response('Forbidden', { status: 403 });
  if (request.method === 'OPTIONS') return response(origin, {});
  if (request.method !== 'POST') return response(origin, { error: 'Method not allowed' }, 405);

  try {
    const body = await request.json();
    if (body.action === 'visit' || body.action === 'membership_submission') {
      const path = typeof body.path === 'string' ? body.path : '';
      if (!/^\/[a-zA-Z0-9._/-]{0,199}$/.test(path) || path.includes('..')) {
        return response(origin, { error: 'Invalid page' }, 400);
      }
      const name = typeof body.name === 'string' ? body.name.trim() : '';
      const email = typeof body.email === 'string' ? body.email.trim().toLowerCase() : '';
      const phone = typeof body.phone === 'string' ? body.phone.trim() : '';
      if (body.action === 'membership_submission' &&
          (name.length < 2 || name.length > 60 || email.length > 60 ||
           !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email) || !/^[6-9]\d{9}$/.test(phone))) {
        return response(origin, { error: 'Invalid contact details' }, 400);
      }
      const forwarded = (request.headers.get('x-forwarded-for') ?? '').split(',')[0].trim();
      const connecting = (request.headers.get('cf-connecting-ip') ?? '').trim();
      const ip = isIP(connecting) ? connecting : isIP(forwarded) ? forwarded : null;
      const { error } = await admin.from('website_visit_events').insert({
        event_type: body.action, page_path: path, ip_address: ip,
        country: locationHeader(request, 'cf-ipcountry'),
        region: locationHeader(request, 'cf-region'),
        city: locationHeader(request, 'cf-ipcity'),
        contact_name: body.action === 'membership_submission' ? name : '',
        contact_email: body.action === 'membership_submission' ? email : '',
        contact_phone: body.action === 'membership_submission' ? phone : '',
      });
      if (error) throw error;
      return response(origin, { recorded: true });
    }

    if (body.action === 'statistics') {
      const accessToken = request.headers.get('authorization')?.match(/^Bearer\s+(.+)$/i)?.[1];
      if (!accessToken) return response(origin, { error: 'Authentication required' }, 401);
      const { data: auth, error: authError } = await admin.auth.getUser(accessToken);
      if (authError || !auth.user || !auth.user.email_confirmed_at) {
        return response(origin, { error: 'Authentication required' }, 401);
      }
      const { data: allowed, error: allowedError } = await admin.from('website_statistics_admins')
        .select('user_id').eq('user_id', auth.user.id).maybeSingle();
      if (allowedError) throw allowedError;
      if (!allowed) return response(origin, { error: 'Administrator access required' }, 403);

      const date = typeof body.date === 'string' ? body.date : '';
      const page = body.page;
      const filters = statisticsFilters(body.filters);
      if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || !Number.isInteger(page) || page < 0 || page > 10000) {
        return response(origin, { error: 'Invalid date or page' }, 400);
      }
      if (!filters) return response(origin, { error: 'Invalid filters' }, 400);
      const start = new Date(`${date}T00:00:00+05:30`);
      if (Number.isNaN(start.getTime()) || new Date(start.getTime() + 19800000).toISOString().slice(0, 10) !== date) {
        return response(origin, { error: 'Invalid date' }, 400);
      }
      const end = new Date(start.getTime() + 86400000);
      const from = start.toISOString();
      const to = end.toISOString();
      const { data, error } = await admin.rpc('filtered_website_statistics', {
        p_from: from, p_to: to, p_page: page,
        p_name: filters.name, p_email: filters.email, p_phone: filters.phone,
        p_location: filters.location, p_exclude_ip: filters.excludeIp,
      });
      if (error) throw error;
      if (!data) throw new Error('Website statistics returned no data');
      return response(origin, data);
    }
    return response(origin, { error: 'Unknown action' }, 400);
  } catch (error) {
    console.error('Website statistics error', error);
    return response(origin, { error: 'Unable to process website statistics' }, 500);
  }
});
