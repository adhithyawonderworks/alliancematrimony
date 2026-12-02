const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

for (const kind of ['website', 'app']) {
  test(`${kind} statistics refreshes the current date, filters and page`, async () => {
    const file = kind === 'website' ? 'web\\statistics.html' : 'web\\appstatistics.html';
    const html = fs.readFileSync(file, 'utf8');
    assert.match(html, /<button id="refresh" type="button">Refresh<\/button>/);
    const script = html.match(/<script>([\s\S]*?)<\/script>/)[1];
    const elements = new Map(), calls = [];
    let total = 101, fail = false;
    function element(id) {
      if (!elements.has(id)) elements.set(id, {
        value: '', hidden: false, textContent: '', disabled: false,
        listeners: {},
        addEventListener(event, callback) { this.listeners[event] = callback; },
        replaceChildren() {},
      });
      return elements.get(id);
    }
    vm.runInNewContext(script, {
      document: { getElementById: element },
      Intl, Date,
      URLSearchParams,
      URL,
      window: { location: { search:'', pathname: kind === 'website' ? '/statistics.html' : '/appstatistics.html', origin:'https://www.alliancematrimony.online' }, open() { return null; } },
      fetch: async (url, options) => {
        if (url.includes('/auth/v1/')) return { ok: true, json: async () => ({ access_token: 'test' }) };
        calls.push(JSON.parse(options.body));
        if (fail) return { ok: false, json: async () => ({ error: 'Refresh failed' }) };
        return { ok: true, json: async () => ({ events: [], total, visits: total, membership_visits: 1 }) };
      },
    });
    const flush = () => new Promise(resolve => setImmediate(resolve));
    await element('login').listeners.submit({ preventDefault() {} });
    element('date').value = '2026-12-01';
    element('filter-exclude-ip').value = '203.0.113.10';
    element('filters').listeners.submit({ preventDefault() {} });
    await flush();
    element(kind === 'website' ? 'next' : 'signup-next').listeners.click();
    await flush();
    const before = calls.length;
    total = 102;
    element('refresh').listeners.click();
    await flush();
    const refreshed = calls.slice(before);
    assert.equal(refreshed.length, kind === 'website' ? 1 : 2);
    assert.ok(refreshed.every(row => row.date === '2026-12-01' && row.filters.excludeIp === '203.0.113.10'));
    assert.equal(refreshed.find(row => kind === 'website' || row.type === 'signup').page, 1);
    if (kind === 'app') assert.equal(refreshed.find(row => row.type === 'login').page, 0);
    assert.match(element(kind === 'website' ? 'summary' : 'signup-count').textContent, /102/);

    fail = true;
    element('refresh').listeners.click();
    await flush();
    assert.equal(element('status').textContent, 'Refresh failed');
  });
}
