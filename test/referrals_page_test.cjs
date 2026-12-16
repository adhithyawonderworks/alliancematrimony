const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

function setup(response) {
  const html = fs.readFileSync('web\\referrals.html', 'utf8');
  const script = html.match(/<script>([\s\S]*?)<\/script>/)[1];
  const elements = new Map();
  function makeElement() {
    return {
      value: '', hidden: false, textContent: '', children: [], listeners: {},
      classList: { toggle() {} },
      addEventListener(event, callback) { this.listeners[event] = callback; },
      append(...children) { this.children.push(...children); },
      replaceChildren() { this.children = []; },
      reset() {},
      scrollIntoView() {},
    };
  }
  function element(id) {
    if (!elements.has(id)) {
      elements.set(id, makeElement());
      if (id === 'private-code-panel') elements.get(id).hidden = true;
    }
    return elements.get(id);
  }
  const auth = {
    signInWithPassword: async () => ({ error: null }),
    getSession: async () => ({ data: { session: { access_token: 'token' } }, error: null }),
    signOut: async () => ({ error: null }),
  };
  vm.runInNewContext(script, {
    window: { supabase: { createClient: () => ({ auth }) } },
    document: { getElementById: element, createElement: makeElement },
    fetch: async (_url, options) => typeof response === 'function' ? response(options) : response,
    URL, URLSearchParams,
  });
  return element;
}

test('admin page displays Play Store links for new and existing referral codes', async () => {
  const element = setup({
    ok: true,
    json: async () => ({ referrers: [{
      name: 'New', phone: '9876543210', district: 'Test district',
      code: 'RF123ABC', signups: 1, rewarded: 1, credits: 200,
    }, {
      name: 'Test', phone: '9876543210', district: 'Test district',
      code: 'EXT0123456789ABCDEF', signups: 1, rewarded: 1, credits: 200,
    }] }),
  });
  await element('login-form').listeners.submit({ preventDefault() {} });
  assert.equal(element('referral-panel').hidden, false);
  const record = element('records').children[0];
  const link = new URL(record.children[5].href);
  assert.equal(link.searchParams.get('id'), 'com.bnwdevs.alliancematrimony');
  assert.equal(new URLSearchParams(link.searchParams.get('referrer')).get('referral_code'), 'RF123ABC');
  assert.match(record.children[2].textContent, /₹200 accrued/);
  const oldLink = new URL(element('records').children[1].children[5].href);
  assert.equal(new URLSearchParams(oldLink.searchParams.get('referrer')).get('referral_code'), 'EXT0123456789ABCDEF');
});

test('new private revenue code stays visible until explicitly dismissed', async () => {
  const element = setup((options) => options.method === 'POST'
    ? { ok: true, json: async () => ({
      referrer: { name: 'Test', code: 'RF123ABC' },
      revenue_code: 'REVNA1B2',
    }) }
    : { ok: true, json: async () => ({ referrers: [] }) });
  element('name').value = 'Test';
  element('phone').value = '9876543210';
  element('district').value = 'Test District';
  await element('create-form').listeners.submit({ preventDefault() {} });
  assert.equal(element('private-code-panel').hidden, false);
  assert.equal(element('private-code').textContent, 'REVNA1B2');
  element('dismiss-private-code').listeners.click();
  assert.equal(element('private-code-panel').hidden, true);
  assert.equal(element('private-code').textContent, '');
});

test('admin gateway rejection leaves the management panel hidden', async () => {
  const element = setup({
    ok: false,
    json: async () => ({ error: 'Admin access required' }),
  });
  await element('login-form').listeners.submit({ preventDefault() {} });
  assert.equal(element('referral-panel').hidden, true);
  assert.equal(element('status').textContent, 'Admin access required');
});
