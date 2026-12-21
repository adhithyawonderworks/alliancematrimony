const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

function inlineScript(path) {
  return fs.readFileSync(path, 'utf8').match(/<script>([\s\S]*?)<\/script>/)[1];
}

test('only app profile completion links redirect to the membership form', () => {
  const script = inlineScript('web\\membership.html');
  const destinations = [];
  for (const search of ['?profile_completion=1&name=Test', '']) {
    vm.runInNewContext(script, {
      URLSearchParams,
      window: { location: { search, hash: '', replace: value => destinations.push(value) } },
    });
  }
  assert.equal(destinations[0], '/membershipnew.html?profile_completion=1&name=Test');
  assert.match(destinations[1], /^https:\/\/play\.google\.com\//);
});

function membershipPage(search, hash = '') {
  const elements = new Map();
  const calls = [];
  function element(id) {
    if (!elements.has(id)) elements.set(id, {
      value: '', readOnly: false, hidden: false, textContent: '', listeners: {},
      addEventListener(event, callback) { this.listeners[event] = callback; },
    });
    return elements.get(id);
  }
  const location = { search, hash, pathname: '/membershipnew.html', href: '' };
  vm.runInNewContext(inlineScript('web\\membershipnew.html'), {
    URLSearchParams,
    document: { getElementById: element },
    window: { location, open() {} },
    history: { replaceState() {} },
    navigator: { userAgent: 'Android' },
    supabase: { createClient: () => ({ functions: {
      invoke: async (name, options) => {
        calls.push({ name, body: options.body });
        return { data: { order_reference: 'UPI-test' } };
      },
    } }) },
    setTimeout() {},
  });
  return { element, calls };
}

test('prefilled app details and website referral code are submitted for payment', async () => {
  const page = membershipPage('?profile_completion=1&name=Test+User&email=test%40example.test&phone=9876543210&referral_code=EXT123ABC');
  assert.equal(page.element('name').value, 'Test User');
  assert.equal(page.element('name').readOnly, true);
  assert.equal(page.element('email').readOnly, true);
  assert.equal(page.element('phone').readOnly, true);
  await page.element('form').listeners.submit({ preventDefault() {} });
  assert.equal(page.calls[0].name, 'activate-membership');
  assert.equal(page.calls[0].body.phone, '9876543210');
  assert.equal(page.calls[0].body.email, 'test@example.test');
  assert.equal(page.calls[0].body.referralCode, 'EXT123ABC');
});

test('prefilled fragment details are locked but missing fields stay editable', () => {
  const page = membershipPage('', '#name=Test+User&phone=9876543210');
  assert.equal(page.element('name').readOnly, true);
  assert.equal(page.element('email').readOnly, false);
  assert.equal(page.element('phone').readOnly, true);
});

test('direct visitors can enter their details', () => {
  const page = membershipPage('');
  assert.equal(page.element('name').readOnly, false);
  assert.equal(page.element('email').readOnly, false);
  assert.equal(page.element('phone').readOnly, false);
});
