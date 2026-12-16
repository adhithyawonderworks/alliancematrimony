const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const { stripTypeScriptTypes } = require('node:module');

function setup() {
  let handler;
  const admin = {
    auth: {
      getUser: async (token) => ({
        data: { user: token === 'invalid' ? null : {
          id: token,
          email_confirmed_at: token === 'unconfirmed' ? null : '2026-01-01',
          app_metadata: token === 'metadata-admin' ? { admin: true } : {},
        } },
        error: null,
      }),
    },
    from: (table) => {
      assert.equal(table, 'website_statistics_admins');
      return { select: () => ({ eq: (_field, id) => ({ maybeSingle: async () => ({
        data: id === 'stats-admin' ? { user_id: id } : null,
        error: null,
      }) }) }) };
    },
    rpc: async (name) => ({
      data: name === 'list_manual_referrers' ? [] :
        name === 'reset_manual_referral_revenue_code' ? 'REV-0123456789ABCDEF0123456789ABCDEF' :
          { referrer: { code: 'EXT0123456789ABCDEF' }, revenue_code: 'REV-0123456789ABCDEF0123456789ABCDEF' },
      error: null,
    }),
  };
  const source = fs.readFileSync('supabase\\functions\\admin-gateway\\index.ts', 'utf8')
    .replace(/^import .*;\s*/gm, '');
  vm.runInNewContext(stripTypeScriptTypes(source, { mode: 'strip' }), {
    createClient: () => admin, Request, Response, URL, console,
    Deno: {
      env: { get: (name) => name === 'ADMIN_API_KEY' ? undefined : 'test' },
      serve: (fn) => { handler = fn; },
    },
  });
  return (path, method, token, origin = 'https://www.alliancematrimony.online') =>
    handler(new Request('https://example.test/admin-gateway/' + path, {
      method,
      headers: { origin, authorization: 'Bearer ' + token, 'content-type': 'application/json' },
      ...(method === 'POST' ? { body: JSON.stringify({ name: 'Test', phone: '9876543210', district: 'Test' }) } : {}),
    }));
}

test('confirmed website admins can list and create manual referrals', async () => {
  const request = setup();
  assert.equal((await request('manual-referrers', 'GET', 'stats-admin')).status, 200);
  assert.equal((await request('manual-referrers', 'POST', 'stats-admin')).status, 201);
  assert.equal((await request('manual-referrers', 'GET', 'metadata-admin')).status, 200);
});

test('manual referrals reject non-admins, unconfirmed users and other origins', async () => {
  const request = setup();
  assert.equal((await request('manual-referrers', 'GET', 'member')).status, 403);
  assert.equal((await request('manual-referrers', 'GET', 'unconfirmed')).status, 403);
  assert.equal((await request('manual-referrers', 'POST', 'stats-admin', 'https://example.test')).status, 403);
  assert.equal((await request('manual-referrers/extra', 'GET', 'stats-admin')).status, 403);
  assert.equal((await request('users', 'GET', 'stats-admin')).status, 403);
});

test('only admins can reset a private revenue code for a valid referral ID', async () => {
  const request = setup();
  const path = 'manual-referrers/00000000-0000-0000-0000-000000000001/revenue-code';
  const response = await request(path, 'POST', 'stats-admin');
  assert.equal(response.status, 200);
  assert.equal((await response.json()).revenue_code, 'REV-0123456789ABCDEF0123456789ABCDEF');
  assert.equal((await request(path, 'POST', 'member')).status, 403);
  assert.equal((await request('manual-referrers/invalid/revenue-code', 'POST', 'stats-admin')).status, 400);
});
