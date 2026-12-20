const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

function setup(response) {
  const html = fs.readFileSync('web\\myrevenue.html', 'utf8');
  const script = html.match(/<script>([\s\S]*?)<\/script>/)[1];
  const elements = new Map();
  const calls = [];
  function element(id) {
    if (!elements.has(id)) elements.set(id, {
      value: '', hidden: false, textContent: '', listeners: {},
      classList: { add() {}, remove() {} },
      addEventListener(event, callback) { this.listeners[event] = callback; },
    });
    return elements.get(id);
  }
  vm.runInNewContext(script, {
    document: { getElementById: element },
    fetch: async (url, options) => { calls.push({ url, options }); return response; },
    Intl, Date, Number,
  });
  for (const [id, value] of Object.entries({
    phone: '9876543210', code: 'REVNA1B2', month: '2026-12',
  })) element(id).value = value;
  return { html, element, calls };
}

test('shows name and monthly earnings without asking for name or district', async () => {
  const { html, element, calls } = setup({
    ok: true, json: async () => ({ name: 'Test Referrer', amount_inr: 400, paid_referrals: 2 }),
  });
  assert.doesNotMatch(html, /id="(?:name|district)"/);
  await element('form').listeners.submit({ preventDefault() {} });
  assert.equal(element('result').hidden, false);
  assert.equal(element('result-heading').textContent,
    'Test Referrer, your revenue from registrations for 2026-12 is');
  assert.match(element('amount').textContent, /400/);
  assert.equal(element('count').textContent, '2 rewarded referrals');
  assert.equal(calls[0].url.includes('REVN'), false);
  const body = JSON.parse(calls[0].options.body);
  assert.deepEqual(Object.keys(body).sort(), ['month', 'phone', 'revenue_code']);
  assert.equal(body.revenue_code, element('code').value);
});

test('shows zero income and rejects an incomplete server response', async () => {
  const success = setup({
    ok: true, json: async () => ({ name: 'Test Referrer', amount_inr: 0, paid_referrals: 0 }),
  });
  await success.element('form').listeners.submit({ preventDefault() {} });
  assert.equal(success.element('result').hidden, false);
  assert.equal(success.element('count').textContent, '0 rewarded referrals');

  const missingName = setup({ ok: true, json: async () => ({ amount_inr: 0, paid_referrals: 0 }) });
  await missingName.element('form').listeners.submit({ preventDefault() {} });
  assert.equal(missingName.element('result').hidden, true);
  assert.equal(missingName.element('status').textContent, 'Invalid revenue response.');
});

test('hides prior revenue when the code does not match', async () => {
  const { element } = setup({
    ok: false, json: async () => ({ error: 'The details or revenue code do not match.' }),
  });
  await element('form').listeners.submit({ preventDefault() {} });
  assert.equal(element('result').hidden, true);
  assert.equal(element('status').textContent, 'The details or revenue code do not match.');
});
