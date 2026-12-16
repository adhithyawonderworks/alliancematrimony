const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const { stripTypeScriptTypes } = require('node:module');

function setup(result) {
  let handler;
  const calls = [];
  const source = fs.readFileSync('supabase\\functions\\referral-revenue\\index.ts', 'utf8')
    .replace(/^import .*;\s*/gm, '');
  vm.runInNewContext(stripTypeScriptTypes(source, { mode: 'strip' }), {
    createClient: () => ({ rpc: async (name, args) => {
      calls.push({ name, args });
      return { data: result, error: null };
    } }),
    Request, Response, console,
    Deno: { env: { get: () => 'test' }, serve: (fn) => { handler = fn; } },
  });
  return {
    calls,
    post: (body) => handler(new Request('https://example.test', {
      method: 'POST', body: JSON.stringify(body),
    })),
  };
}
const valid = {
  name: 'Test', phone: '9876543210', district: 'Test District',
  revenue_code: 'revna1b2', month: '2026-12',
};

test('valid private code requests only the selected month', async () => {
  const app = setup({ status: 'ok', revenue: { paid_referrals: 2, amount_inr: 400 } });
  const response = await app.post(valid);
  assert.equal(response.status, 200);
  assert.equal((await response.json()).amount_inr, 400);
  assert.equal(app.calls[0].args.p_month, '2026-12-01');
  assert.equal(app.calls[0].name, 'lookup_manual_referral_revenue');
  assert.equal(app.calls[0].args.p_revenue_code, 'REVNA1B2');
  assert.equal(response.headers.get('cache-control'), 'no-store');
});

test('phone and private code are sufficient when optional details are blank', async () => {
  const app = setup({ status: 'ok', revenue: { paid_referrals: 0, amount_inr: 0 } });
  const response = await app.post({ ...valid, name: '', district: '' });
  assert.equal(response.status, 200);
  assert.equal((await response.json()).amount_inr, 0);
});

test('rejects invalid codes, months and unknown credentials without revenue', async () => {
  const app = setup({ status: 'invalid' });
  assert.equal((await app.post({ ...valid, revenue_code: 'EXT123' })).status, 400);
  assert.equal((await app.post({ ...valid, month: '2026-13' })).status, 400);
  const response = await app.post(valid);
  assert.equal(response.status, 404);
  assert.equal((await response.json()).error, 'The details or revenue code do not match.');
  assert.equal(app.calls.length, 1);
});

test('accepts existing long codes and reports rate limits', async () => {
  const app = setup({ status: 'rate_limited' });
  const response = await app.post({
    ...valid, revenue_code: 'REV-0123456789ABCDEF0123456789ABCDEF',
  });
  assert.equal(response.status, 429);
  assert.match((await response.json()).error, /15 minutes/);
});
