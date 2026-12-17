const test = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');

test('Account isolation, reminders and cleanup', { skip: !process.env.TEST_DATABASE_URL }, async t => {
  Object.assign(process.env, { DATABASE_URL: process.env.TEST_DATABASE_URL,
    JWT_SECRET: randomUUID(), GROQ_API_KEY: '', EXTERNAL_LOOKUPS: 'false', SMTP_HOST: '' });
  const server = require('../src/index').listen(0, '127.0.0.1');
  await require('node:events').once(server, 'listening');
  const tokens = [];
  async function call(path, token, body, method = body ? 'POST' : 'GET', expected = 200) {
    const response = await fetch('http://127.0.0.1:' + server.address().port + '/api/v1/' + path, {
      method, headers: { 'Content-Type': 'application/json', 'user-id': '1',
        ...(token ? { Authorization: 'Bearer ' + token } : {}) },
      body: JSON.stringify(body)
    });
    assert.equal(response.status, expected, method + ' ' + path + ' returned ' + response.status);
    return response.headers.get('content-type')?.includes('json') ? response.json() : null;
  }
  t.after(async () => {
    try { for (const token of tokens) await call('auth/delete-account', token, undefined, 'DELETE'); }
    finally { server.close(); }
  });
  await call('medications', null, undefined, 'GET', 401);
  for (let i = 0; i < 2; i++) {
    const body = { name: 'Demo', email: randomUUID() + '@example.invalid', password: randomUUID() };
    tokens.push((await call('auth/register', null, body, 'POST', 201)).token);
    assert.ok((await call('auth/login', null, body)).token);
  }
  const [a,b] = tokens;
  const familyMemberId = (await call('family', a, { name: 'Test', relation: 'Demo' })).data.id;
  const med = { name: 'Demo', stockCount: 8, familyMemberId };
  await call('medications', b, med, 'POST', 404);
  const medicationId = (await call('medications', a, med)).data.id;
  assert.equal((await call('medications', b)).data.length, 0);
  await call('medications/' + medicationId, b, undefined, 'DELETE', 404);
  const reminder = { medicationId, familyMemberId, time: '08:00', daysOfWeek: [1, 3] };
  await call('reminders', b, reminder, 'POST', 404);
  const id = (await call('reminders', a, reminder)).data.id;
  await call('reminders/' + id, b, undefined, 'DELETE', 404);
  assert.equal((await call('reminders', a)).data.length, 1);
  await call('medications/ai-info', a, { name: 'Test' }, 'POST', 503);
  await call('medications/' + medicationId, a, undefined, 'DELETE');
  assert.equal((await call('reminders', a)).data.length, 0);
});
