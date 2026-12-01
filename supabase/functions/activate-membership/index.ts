import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 
      'Content-Type': 'application/json',
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization, x-client-info, apikey',
    },
  });
}

serve(async (req) => {
  // Handle CORS preflight
  if (req.method === 'OPTIONS') {
    return new Response(null, {
      status: 204,
      headers: {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'POST, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type, Authorization, x-client-info, apikey',
      },
    });
  }

  if (req.method !== 'POST') {
    return json({ error: 'Method not allowed' }, 405);
  }

  try {
    const { email, phone, firstname } = await req.json();

    if (!email && !phone) {
      return json({ error: 'Email or phone is required' }, 400);
    }

    if (!email || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) {
      return json({ error: 'Valid email is required' }, 400);
    }

    if (!phone || !/^[6-9]\d{9}$/.test(phone)) {
      return json({ error: 'Valid phone is required' }, 400);
    }

    // Generate order reference
    const orderRef = `UPI-${Date.now()}-${Math.random().toString(36).substr(2, 9)}`;

    // Return success - user will sign up with this email/phone in the app
    // and auto-get premium access via checking for website membership
    return json({
      message: 'Ready for payment',
      order_reference: orderRef,
      email,
      phone,
      amount: 1199.00,
      currency: 'INR',
    }, 200);
  } catch (error) {
    console.error('Activate membership error:', error);
    return json({ error: 'Unable to process request' }, 500);
  }
});


