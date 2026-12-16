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
    name: 'Test', phone: '9876543210', district: 'Test District',
    code: 'REV-0123456789ABCDEF0123456789ABCDEF', month: '2026-12',
  })) element(id).value = value;
  return { element, calls };
}

test('shows selected month revenue without putting the private code in the URL', async () => {
  const { element, calls } = setup({
    ok: true, json: async () => ({ amount_inr: 400, paid_referrals: 2 }),
  });
  await element('form').listeners.submit({ preventDefault() {} });
  assert.equal(element('result').hidden, false);
  assert.equal(element('result-month').textContent, '2026-12');
  assert.match(element('amount').textContent, /400/);
  assert.equal(element('count').textContent, '2 paid referrals');
  assert.equal(calls[0].url.includes('REV-'), false);
  assert.equal(JSON.parse(calls[0].options.body).revenue_code, element('code').value);
});

test('hides prior revenue when the code does not match', async () => {
  const { element } = setup({
    ok: false, json: async () => ({ error: 'The details or revenue code do not match.' }),
  });
  await element('form').listeners.submit({ preventDefault() {} });
  assert.equal(element('result').hidden, true);
  assert.equal(element('status').textContent, 'The details or revenue code do not match.');
});
