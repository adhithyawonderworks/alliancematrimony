import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const headers = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Content-Type': 'application/json',
  'Cache-Control': 'no-store',
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers });

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers });
  if (request.method !== 'POST') return json({ error: 'Method not allowed.' }, 405);

  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return json({ error: 'Invalid request.' }, 400);
  }
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    return json({ error: 'Invalid request.' }, 400);
  }
  const name = typeof body.name === 'string' ? body.name.trim() : '';
  const phone = typeof body.phone === 'string' ? body.phone.trim() : '';
  const district = typeof body.district === 'string' ? body.district.trim() : '';
  const code = typeof body.revenue_code === 'string' ? body.revenue_code.trim().toUpperCase() : '';
  const month = typeof body.month === 'string' ? body.month : '';
  const phoneDigits = phone.replace(/[^0-9]/g, '');
  if (name.length > 100 || district.length > 100 ||
      phone.length > 25 || !/^\+?[0-9 ()-]+$/.test(phone) ||
      phoneDigits.length < 6 || phoneDigits.length > 15 ||
      !/^(?:REVN[A-Z0-9]{4}|REV-[0-9A-F]{32})$/.test(code) ||
      !/^(20\d{2}|2100)-(0[1-9]|1[0-2])$/.test(month)) {
    return json({ error: 'Enter a valid phone, revenue code and month.' }, 400);
  }

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
  try {
    const { data, error } = await admin.rpc('lookup_manual_referral_revenue', {
      p_name: name, p_phone: phone, p_district: district,
      p_revenue_code: code, p_month: month + '-01',
    });
    if (error) throw error;
    if (data?.status === 'rate_limited') {
      return json({ error: 'Too many attempts for this phone number. Try again in 15 minutes.' }, 429);
    }
    if (data?.status === 'invalid') return json({ error: 'The details or revenue code do not match.' }, 404);
    if (data?.status !== 'ok' || !data.revenue) throw new Error('Invalid revenue lookup response');
    return json(data.revenue);
  } catch (error) {
    console.error('Referral revenue lookup failed', error);
    return json({ error: 'Could not load revenue. Please try again.' }, 500);
  }
});
