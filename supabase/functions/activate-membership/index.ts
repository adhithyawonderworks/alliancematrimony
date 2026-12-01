import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const supabaseUrl = Deno.env.get('SUPABASE_URL');
const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

serve(async (req) => {
  if (req.method !== 'POST') {
    return json({ error: 'Method not allowed' }, 405);
  }

  try {
    const { email, phone } = await req.json();

    if (!email && !phone) {
      return json({ error: 'Email or phone is required' }, 400);
    }

    const admin = createClient(supabaseUrl, supabaseServiceKey);

    // Create premium purchase record (without checking if user exists - they'll match later on signup/login)
    const orderRef = `UPI-${Date.now()}-${Math.random().toString(36).substr(2, 9)}`;
    const expiresAt = new Date(Date.now() + 5 * 365 * 24 * 60 * 60 * 1000).toISOString();

    const { data, error: insertError } = await admin.from('premium_purchases').insert({
      email: email ? email.toLowerCase() : null,
      phone: phone || null,
      amount: 1199.00,
      currency: 'INR',
      status: 'completed',
      payment_method: 'upi',
      order_reference: orderRef,
      purchased_at: new Date().toISOString(),
      expires_at: expiresAt,
    }).select().single();

    if (insertError) {
      console.error('Insert error:', insertError);
      return json({ error: 'Failed to process', details: insertError.message }, 500);
    }

    return json({
      message: 'Ready for payment',
      order_reference: orderRef,
      email,
      phone,
    }, 200);
  } catch (error) {
    console.error('Activate membership error:', error);
    return json({ error: 'Unable to process', details: error.message }, 500);
  }
});

