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
    const { email, phone, firstname } = await req.json();

    if (!email && !phone) {
      return json({ error: 'Email or phone is required' }, 400);
    }

    const admin = createClient(supabaseUrl, supabaseServiceKey);

    // Find user
    let user = null;
    if (email) {
      const { data: users } = await admin
        .from('auth.users')
        .select('id')
        .eq('email', email.toLowerCase())
        .single();
      if (users) user = users;
    }

    if (!user && phone) {
      const { data: profile } = await admin
        .from('matrimony_profiles')
        .select('user_id')
        .eq('phone_number', phone)
        .single();
      if (profile) {
        user = { id: profile.user_id };
      }
    }

    // Insert premium purchase record (auto-approve)
    const { error: insertError } = await admin.from('premium_purchases').insert({
      user_id: user?.id || null,
      amount: 1199.00,
      currency: 'INR',
      status: 'completed',
      payment_method: 'upi',
      order_reference: `UPI-${Date.now()}-${Math.random().toString(36).substr(2, 9)}`,
      purchased_at: new Date().toISOString(),
      expires_at: new Date(Date.now() + 5 * 365 * 24 * 60 * 60 * 1000).toISOString(),
    });

    if (insertError) {
      console.error('Insert error:', insertError);
      return json({ error: 'Failed to activate membership', details: insertError.message }, 500);
    }

    return json({
      message: 'Membership activated',
      user_id: user?.id,
      email,
      phone,
    }, 200);
  } catch (error) {
    console.error('Activate membership error:', error);
    return json({ error: 'Unable to activate membership', details: error.message }, 500);
  }
});
