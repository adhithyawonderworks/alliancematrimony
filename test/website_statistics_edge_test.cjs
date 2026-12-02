const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const { stripTypeScriptTypes } = require('node:module');
const { isIP } = require('node:net');

function setup() {
  let handler;
  const rows = [];
  const ranges = [];
  const admin = {
    auth: { getUser: async (token) => ({ data: { user: token === 'admin'
      ? { id: 'admin-id', email_confirmed_at: '2026-01-01' }
      : token === 'member' ? { id: 'member-id', email_confirmed_at: '2026-01-01' } : null }, error: null }) },
    from(table) {
      if (table === 'website_statistics_admins') {
        return { select: () => ({ eq: (_field, id) => ({ maybeSingle: async () => ({
          data: id === 'admin-id' ? { user_id: id } : null, error: null,
        }) }) }) };
      }
      return {
        insert: async (row) => { rows.push(row); return { error: null }; },
        select: () => {
          const filters = [];
          const matching = () => rows.filter((row) => filters.every(([field, value]) => row[field] === value));
          const query = {
            eq(field, value) { filters.push([field, value]); return this; },
            gte(_field, value) { ranges.push(value); return this; },
            lt(_field, value) { ranges.push(value); return this; },
            order() { return this; },
            range: async () => ({ data: matching(), count: matching().length, error: null }),
            then(resolve, reject) { return Promise.resolve({ count: matching().length, error: null }).then(resolve, reject); },
          };
          return query;
        },
      };
    },
  };
  const source = fs.readFileSync('supabase\\functions\\website-statistics\\index.ts', 'utf8')
    .replace(/^import .*;\s*/gm, '');
  vm.runInNewContext(stripTypeScriptTypes(source, { mode: 'strip' }), {
    createClient: () => admin, isIP, Request, Response, console,
    Deno: { env: { get: () => 'test' }, serve: (fn) => { handler = fn; } },
  });
  return {
    rows, ranges,
    post: (body, options = {}) => handler(new Request('https://example.test', {
      method: 'POST',
      headers: { origin: options.origin || 'https://www.alliancematrimony.online',
        ...(options.token ? { authorization: `Bearer ${options.token}` } : {}), ...options.headers },
      body: JSON.stringify(body),
    })),
  };
}

test('records page visits without contact data or URL query parameters', async () => {
  const app = setup();
  const response = await app.post({ action: 'visit', path: '/membership.html', email: 'ignored@example.test' },
    { headers: { 'x-forwarded-for': '203.0.113.1', 'cf-ipcountry': 'IN' } });
  assert.equal(response.status, 200);
  assert.equal(app.rows[0].ip_address, '203.0.113.1');
  assert.equal(app.rows[0].country, 'IN');
  assert.equal(app.rows[0].contact_email, '');
  assert.equal((await app.post({ action: 'visit', path: '/?token=secret' })).status, 400);
  assert.equal((await app.post({ action: 'visit', path: '/' }, { origin: 'https://evil.example' })).status, 403);
});

test('records contact details only for valid membership submissions', async () => {
  const app = setup();
  assert.equal((await app.post({ action: 'membership_submission', path: '/membership.html',
    name: 'Test Member', email: 'test@example.test', phone: '9876543210' })).status, 200);
  assert.equal(app.rows[0].contact_name, 'Test Member');
  assert.equal(app.rows[0].contact_email, 'test@example.test');
  assert.equal((await app.post({ action: 'membership_submission', path: '/', name: '', email: '', phone: '' })).status, 400);
  assert.equal(app.rows.length, 1);
});

test('statistics require an authorized account and use India calendar dates', async () => {
  const app = setup();
  await app.post({ action: 'visit', path: '/membership.html' });
  await app.post({ action: 'visit', path: '/' });
  await app.post({ action: 'membership_submission', path: '/membership.html',
    name: 'Test Member', email: 'test@example.test', phone: '9876543210' });
  const request = { action: 'statistics', date: '2026-12-02', page: 0 };
  assert.equal((await app.post(request)).status, 401);
  assert.equal((await app.post(request, { token: 'member' })).status, 403);
  const response = await app.post(request, { token: 'admin' });
  assert.equal(response.status, 200);
  const stats = await response.json();
  assert.equal(stats.membership_visits, 1);
  assert.equal(stats.visits, 2);
  assert.equal(stats.total, 3);
  assert.ok(app.ranges.includes('2026-12-01T18:30:00.000Z'));
  assert.ok(app.ranges.includes('2026-12-02T18:30:00.000Z'));
  assert.equal((await app.post({ ...request, date: '2026-02-30' }, { token: 'admin' })).status, 400);
});

test('website tracker records only the path and submitted membership details', async () => {
  const calls = [];
  const window = { location: { pathname: '/membership.html', search: '?private=secret' } };
  vm.runInNewContext(fs.readFileSync('web\\visitor-tracker.js', 'utf8'), {
    window, console, fetch: async (_url, options) => {
      calls.push(JSON.parse(options.body));
      return { ok: true };
    },
  });
  window.trackMembershipSubmission({ firstname: 'Test Member', email: 'test@example.test', phone: '9876543210' });
  assert.equal(calls.length, 2);
  assert.equal(calls[0].action, 'visit');
  assert.equal(calls[0].path, '/membership.html');
  assert.equal(calls[0].email, undefined);
  assert.equal(calls[1].action, 'membership_submission');
  assert.equal(calls[1].email, 'test@example.test');
});
