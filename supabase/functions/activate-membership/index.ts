import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Content-Type': 'application/json',
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization, x-client-info, apikey',
};

function json(data: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(data), { status, headers: corsHeaders });
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405);

  try {
    const body = await req.json();
    const firstname = typeof body?.firstname === 'string' ? body.firstname.trim() : '';
    const email = typeof body?.email === 'string' ? body.email.trim().toLowerCase() : '';
    const phone = typeof body?.phone === 'string' ? body.phone.trim() : '';
    const referralCode = typeof body?.referralCode === 'string'
      ? body.referralCode.trim().slice(0, 64)
      : '';

    if (firstname.length < 2 || firstname.length > 60) {
      return json({ error: 'Enter your full name.' }, 400);
    }
    if (email.length > 60 || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) {
      return json({ error: 'Enter a valid email address.' }, 400);
    }
    if (!/^[6-9]\d{9}$/.test(phone)) {
      return json({ error: 'Enter a valid 10-digit mobile number.' }, 400);
    }

    const url = Deno.env.get('SUPABASE_URL');
    const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    if (!url || !serviceKey) throw new Error('Membership checkout is not configured');

    const orderRef = `UPI-${crypto.randomUUID()}`;
    const admin = createClient(url, serviceKey);
    const { error: orderError } = await admin.from('membership_orders').insert({
      txnid: orderRef,
      full_name: firstname,
      email,
      phone,
      referral_code: referralCode,
      amount_inr: 1199,
      status: 'pending',
    });
    if (orderError) throw orderError;

    if (referralCode) {
      const { error: rewardError } = await admin.rpc('record_manual_referral_click', {
        p_referral_code: referralCode,
        p_email: email,
        p_phone: phone,
        p_order_reference: orderRef,
        p_user_id: null,
      });
      if (rewardError) throw rewardError;
    }

    return json({ message: 'Ready for payment', order_reference: orderRef });
  } catch (error) {
    console.error('Activate membership error:', error);
    return json({ error: 'Unable to process request. Please try again.' }, 500);
  }
});
