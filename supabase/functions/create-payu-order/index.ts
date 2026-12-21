import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Content-Type': 'application/json',
};

const json = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: corsHeaders });

async function sha512Hex(input: string) {
  const bytes = await crypto.subtle.digest('SHA-512', new TextEncoder().encode(input));
  return Array.from(new Uint8Array(bytes))
    .map((byte) => byte.toString(16).padStart(2, '0'))
    .join('');
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (request.method !== 'POST') return json({ error: 'Method not allowed' }, 405);

  const merchantKey = Deno.env.get('PAYU_MERCHANT_KEY');
  const merchantSalt = Deno.env.get('PAYU_MERCHANT_SALT');
  if (!merchantKey || !merchantSalt) return json({ error: 'PayU is not configured' }, 500);

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const body = await request.json();
    const websiteMembership = body.websiteMembership === true;
    let userId: string | null = null;
    let firstname = String(body.firstname ?? '').trim().slice(0, 60);
    let email = String(body.email ?? '').trim().toLowerCase().slice(0, 60);
    let phone = String(body.phone ?? '').trim();
    let referralCode = String(body.referralCode ?? '').trim().slice(0, 64);

    if (websiteMembership) {
      phone = phone.replace(/\D/g, '').slice(-10);
      if (
        firstname.length < 2 ||
        !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email) ||
        !/^[6-9]\d{9}$/.test(phone)
      ) {
        return json({ error: 'Enter a valid name, email, and mobile number' }, 400);
      }
    } else {
      const authorization = request.headers.get('Authorization');
      if (!authorization?.startsWith('Bearer ')) {
        return json({ error: 'Authentication required' }, 401);
      }
      const anonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
      const userClient = createClient(supabaseUrl, anonKey, {
        global: { headers: { Authorization: authorization } },
      });
      const {
        data: { user },
        error: userError,
      } = await userClient.auth.getUser();
      if (userError || !user) return json({ error: 'Authentication required' }, 401);
      userId = user.id;
      firstname ||= String(user.user_metadata?.full_name ?? 'Alliance Member');
      email ||= String(user.email ?? '').toLowerCase();
    }

    const amount = websiteMembership ? 1199 : Number(body.amount);
    if (!Number.isFinite(amount) || amount < 1) {
      return json({ error: 'Invalid amount' }, 400);
    }

    const productinfo = websiteMembership
      ? 'Alliance Matrimony Membership'
      : 'Alliance Matrimony Premium';
    const amountStr = amount.toFixed(2);
    const txnid = `AM${Date.now()}${crypto.randomUUID().slice(0, 8)}`;
    const udf1 = websiteMembership ? 'website_membership' : userId!;

    if (websiteMembership) {
      const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
      if (!serviceRoleKey) {
        return json({ error: 'Membership checkout is not configured' }, 500);
      }
      const admin = createClient(supabaseUrl, serviceRoleKey);
      const { error } = await admin.from('membership_orders').insert({
        txnid,
        full_name: firstname,
        email,
        phone,
        referral_code: referralCode,
        amount_inr: amount,
        status: 'pending',
      });
      if (error) throw error;
    }

    if (referralCode) {
      const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
      if (!serviceRoleKey) {
        return json({ error: 'Referral rewards are temporarily unavailable' }, 500);
      }
      const admin = createClient(supabaseUrl, serviceRoleKey);
      const { error } = await admin.rpc('record_manual_referral_click', {
        p_referral_code: referralCode,
        p_email: email,
        p_phone: phone,
        p_order_reference: txnid,
        p_user_id: userId,
      });
      if (error) throw error;
    }

    const hashSequence = [
      merchantKey,
      txnid,
      amountStr,
      productinfo,
      firstname,
      email,
      udf1,
      '',
      '',
      '',
      '',
      '',
      '',
      '',
      '',
      '',
      merchantSalt,
    ].join('|');
    const hash = await sha512Hex(hashSequence);

    let appBaseUrl = Deno.env.get('APP_BASE_URL') ?? '';
    if (websiteMembership) {
      const returnUrl = new URL('https://www.alliancematrimony.online/payment-success.html');
      returnUrl.searchParams.set('email', email);
      if (body.profileCompletion === true) {
        returnUrl.searchParams.set('complete_profile', '1');
      }
      appBaseUrl = returnUrl.toString();
    }
    const callbackUrl = `${supabaseUrl}/functions/v1/payu-callback?app_base_url=${encodeURIComponent(appBaseUrl)}`;
    const payuEnv = Deno.env.get('PAYU_ENV') ?? 'test';
    const action =
      payuEnv === 'production' ? 'https://secure.payu.in/_payment' : 'https://test.payu.in/_payment';

    return json({
      action,
      key: merchantKey,
      txnid,
      amount: amountStr,
      productinfo,
      firstname,
      email,
      phone,
      surl: callbackUrl,
      furl: callbackUrl,
      drop_category: 'UPI',
      udf1,
      hash,
    });
  } catch (error) {
    console.error('Create PayU order error', error);
    return json({ error: 'Unable to create payment order' }, 500);
  }
});
