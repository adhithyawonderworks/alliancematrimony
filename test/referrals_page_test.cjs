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
    };
  }
  function element(id) {
    if (!elements.has(id)) elements.set(id, makeElement());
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
    fetch: async () => response,
    URL, URLSearchParams,
  });
  return element;
}

test('admin page displays a Play Store link containing the referral code', async () => {
  const element = setup({
    ok: true,
    json: async () => ({ referrers: [{
      name: 'Test', phone: '9876543210', district: 'Test district',
      code: 'EXT0123456789ABCDEF', signups: 1, rewarded: 1, credits: 200,
    }] }),
  });
  await element('login-form').listeners.submit({ preventDefault() {} });
  assert.equal(element('referral-panel').hidden, false);
  const record = element('records').children[0];
  const link = new URL(record.children[5].href);
  assert.equal(link.searchParams.get('id'), 'com.bnwdevs.alliancematrimony');
  assert.equal(new URLSearchParams(link.searchParams.get('referrer')).get('referral_code'), 'EXT0123456789ABCDEF');
  assert.match(record.children[2].textContent, /₹200 accrued/);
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
