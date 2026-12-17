const test = require('node:test');
const assert = require('node:assert/strict');
const { suggestForm } = require('../src/services/form');
const { randomUUID } = require('node:crypto');

test('No key means no outbound request', async () => {
  assert.equal(await suggestForm('Test', {}, () => assert.fail()), null);
});
test('Groq reads per-install credentials and rejects unexpected output', async () => {
  const key = randomUUID();
  const env = { GROQ_API_KEY: key, GROQ_MODEL: 'test' };
  for (const content of ['Tablet', 'unknown']) {
    const result = await suggestForm('Test Tablet', env, async (_, options) => {
      assert.equal(options.headers.Authorization, 'Bearer ' + key);
      assert.equal(JSON.parse(options.body).model, 'test');
      return Response.json({ choices: [{ message: { content } }] });
    });
    assert.equal(result, content === 'Tablet' ? content : null);
  }
});
test('Reset code goes only to mail and works once', async t => {
  let code, updates = 0;
  t.mock.method(require('nodemailer'), 'createTransport', () => ({
    sendMail: async mail => { code = mail.text.match(/PHMA-\d{6}/)[0]; }
  }));
  const handlers = {};
  require('../src/services/reset')({ post: (url, fn) => { handlers[url.split('/').pop()] = fn; } },
    { user: { findUnique: async () => ({}), update: async () => { updates++; } } },
    { SMTP_USER: 'demo', SMTP_PASS: randomUUID(), SMTP_HOST: 'example.invalid' });
  const res = { json: data => data, sendStatus: status => status };
  const body = { email: 'test@example.invalid', newPassword: randomUUID() };
  assert.deepEqual(await handlers['forgot-password']({ body }, res), { success: true });
  assert.ok(code);
  const reset = () => handlers['reset-password']({ body }, res);
  assert.equal(await reset(), 400);
  body.code = code;
  assert.deepEqual(await reset(), { success: true });
  assert.equal(await reset(), 400);
  assert.equal(updates, 1);
});
