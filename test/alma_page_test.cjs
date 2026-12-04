const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

test('account dashboard signs in, refreshes counts, and clears them on sign out', async () => {
  const html = fs.readFileSync('web\\alma.html', 'utf8');
  const script = html.match(/<script>([\s\S]*?)<\/script>/)[1];
  const elements = new Map();
  const fields = ['total_accounts', 'male_accounts', 'female_accounts', 'male_divorced',
    'female_divorced', 'logins_today', 'paid_accounts', 'female_free_accounts'];
  const counts = Object.fromEntries(fields.map((field, index) => [field, index + 1]));
  const calls = [];
  function element(id) {
    if (!elements.has(id)) elements.set(id, {
      value: '', hidden: id === 'dashboard', textContent: '', listeners: {},
      addEventListener(event, callback) { this.listeners[event] = callback; },
    });
    return elements.get(id);
  }
  vm.runInNewContext(script, {
    document: { getElementById: element },
    fetch: async (url, options) => {
      calls.push({ url, options });
      return { ok: true, json: async () => url.includes('/auth/v1/') ? { access_token: 'admin-token' } : counts };
    },
  });
  element('email').value = 'admin@example.test';
  element('password').value = 'password';
  await element('login').listeners.submit({ preventDefault() {} });
  assert.equal(element('password').value, '');
  assert.equal(element('dashboard').hidden, false);
  assert.equal(element('total_accounts').textContent, '1');
  assert.equal(element('female_free_accounts').textContent, '8');
  assert.equal(JSON.parse(calls[1].options.body).action, 'account_summary');
  assert.equal(calls[1].options.headers.Authorization, 'Bearer admin-token');
  element('signout').listeners.click();
  assert.equal(element('dashboard').hidden, true);
  assert.equal(element('total_accounts').textContent, '');
});

test('account dashboard rejects incomplete statistics responses', async () => {
  const html = fs.readFileSync('web\\alma.html', 'utf8');
  const script = html.match(/<script>([\s\S]*?)<\/script>/)[1];
  const elements = new Map();
  function element(id) {
    if (!elements.has(id)) elements.set(id, {
      value: '', hidden: id === 'dashboard', textContent: '', listeners: {},
      addEventListener(event, callback) { this.listeners[event] = callback; },
    });
    return elements.get(id);
  }
  vm.runInNewContext(script, {
    document: { getElementById: element },
    fetch: async url => ({ ok: true, json: async () => url.includes('/auth/v1/') ? { access_token: 'token' } : {} }),
  });
  await element('login').listeners.submit({ preventDefault() {} });
  assert.equal(element('status').textContent, 'Invalid statistics response.');
  assert.equal(element('dashboard').hidden, true);
  assert.equal(element('password').value, '');
});
