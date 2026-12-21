const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const { stripTypeScriptTypes } = require('node:module');
const { webcrypto } = require('node:crypto');

function setupFunction(path, rpcResult = { data: true, error: null }) {
  let handler;
  const rpcCalls = [];
  const inserts = [];
  const env = {
    PAYU_MERCHANT_KEY: 'test-key',
    PAYU_MERCHANT_SALT: 'test-salt',
    SUPABASE_URL: 'https://example.test',
    SUPABASE_ANON_KEY: 'anon',
    SUPABASE_SERVICE_ROLE_KEY: 'service',
    PAYU_ENV: 'test',
  };
  const source = fs.readFileSync(path, 'utf8').replace(/^import .*;\s*/gm, '');
  const code = stripTypeScriptTypes(source, { mode: 'strip' });
  const client = {
    auth: { getUser: async () => ({ data: { user: {
      id: 'user-id', email: 'member@example.test', user_metadata: { full_name: 'Member' },
    } }, error: null }) },
    from: () => ({ insert: async (record) => { inserts.push(record); return { error: null }; } }),
    rpc: async (name, args) => {
      rpcCalls.push({ name, args });
      return rpcResult;
    },
  };
  vm.runInNewContext(code, {
    createClient: () => client,
    serve: (fn) => { handler = fn; },
    Deno: {
      env: { get: (name) => env[name] ?? null },
      serve: (fn) => { handler = fn; },
    },
    Request,
    Response,
    URL,
    TextEncoder,
    crypto: webcrypto,
    console,
  });
  return {
    rpcCalls,
    inserts,
    post: (body, authorization = '') => handler(new Request('https://example.test', {
      method: 'POST',
      headers: authorization ? { Authorization: authorization } : {},
      body: JSON.stringify(body),
    })),
  };
}

test('PayU order creation accrues a manual referral reward without marking the order paid', async () => {
  const app = setupFunction('supabase\\functions\\create-payu-order\\index.ts');
  const response = await app.post({
    websiteMembership: true,
    firstname: 'Member',
    email: 'member@example.test',
    phone: '9876543210',
    referralCode: 'EXT123ABC',
  });
  const result = await response.json();

  assert.equal(response.status, 200);
  assert.equal(app.inserts.length, 1);
  assert.equal(app.inserts[0].status, 'pending');
  assert.equal(app.rpcCalls.length, 1);
  assert.equal(app.rpcCalls[0].name, 'record_manual_referral_click');
  assert.equal(app.rpcCalls[0].args.p_referral_code, 'EXT123ABC');
  assert.equal(app.rpcCalls[0].args.p_email, 'member@example.test');
  assert.equal(app.rpcCalls[0].args.p_phone, '9876543210');
  assert.equal(app.rpcCalls[0].args.p_order_reference, result.txnid);
});

test('authenticated app checkout ties the reward to the referred account', async () => {
  const app = setupFunction('supabase\\functions\\create-payu-order\\index.ts');
  const response = await app.post({
    amount: 1199,
    referralCode: 'EXT123ABC',
    phone: '9876543210',
  }, 'Bearer user-token');

  assert.equal(response.status, 200);
  assert.equal(app.rpcCalls.length, 1);
  assert.equal(app.rpcCalls[0].args.p_user_id, 'user-id');
  assert.equal(app.rpcCalls[0].args.p_email, 'member@example.test');
});

test('UPI membership Pay Now passes the referral code to the same reward record', async () => {
  const app = setupFunction('supabase\\functions\\activate-membership\\index.ts');
  const response = await app.post({
    email: 'member@example.test',
    phone: '9876543210',
    firstname: 'Member',
    referralCode: 'EXT123ABC',
  });
  const result = await response.json();

  assert.equal(response.status, 200);
  assert.equal(app.inserts.length, 1);
  assert.equal(app.inserts[0].status, 'pending');
  assert.equal('payment_reference' in app.inserts[0], false);
  assert.equal('paid_at' in app.inserts[0], false);
  assert.equal(app.rpcCalls.length, 1);
  assert.equal(app.rpcCalls[0].name, 'record_manual_referral_click');
  assert.equal(app.rpcCalls[0].args.p_referral_code, 'EXT123ABC');
  assert.equal(app.rpcCalls[0].args.p_order_reference, result.order_reference);
});

test('duplicate tracking errors are not returned as successful payment setup', async () => {
  const app = setupFunction(
    'supabase\\functions\\activate-membership\\index.ts',
    { data: null, error: new Error('database unavailable') },
  );
  const response = await app.post({
    email: 'member@example.test',
    phone: '9876543210',
    firstname: 'Member',
    referralCode: 'EXT123ABC',
  });

  assert.equal(response.status, 500);
  assert.equal((await response.json()).error, 'Unable to process request. Please try again.');
});

test('database reward is idempotent by contact and order and never grants verified purchase status', () => {
  const migration = fs.readFileSync(
    'supabase\\migrations\\20261220140000_manual_referral_pay_now_reward.sql',
    'utf8',
  );
  assert.match(migration, /UNIQUE INDEX IF NOT EXISTS manual_referral_signups_email_hash_uidx/);
  assert.match(migration, /UNIQUE INDEX IF NOT EXISTS manual_referral_signups_phone_hash_uidx/);
  assert.match(migration, /UNIQUE INDEX IF NOT EXISTS manual_referral_signups_reward_reference_uidx/);
  assert.match(migration, /manual_referral_revenue_digest\('email:' \|\| email_value\)/);
  assert.match(migration, /manual_referral_revenue_digest\('phone:' \|\| phone_value\)/);
  assert.match(migration, /reward_source = 'pay_now_click'/);
  assert.doesNotMatch(migration, /INSERT INTO public\.premium_purchases/i);
});
