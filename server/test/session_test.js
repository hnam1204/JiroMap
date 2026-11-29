const assert = require('node:assert/strict');
const crypto = require('node:crypto');

process.env.JIROMAP_SESSION_SECRET = crypto.randomBytes(32).toString('hex');
const { createSession, verifySession } = require('../src/session');

const credential = createSession();
assert.equal(credential.userId.startsWith('u_'), true);
assert.equal(verifySession(credential.token).userId, credential.userId);

const [body, signature] = credential.token.split('.');
assert.equal(verifySession(`${body}.${signature.slice(0, -1)}x`), null);
assert.equal(verifySession(`${body}.invalid`), null);
assert.equal(verifySession(`${body}.${signature}.extra`), null);
assert.equal(verifySession('not-a-session'), null);

const payload = JSON.parse(Buffer.from(body, 'base64url').toString('utf8'));
payload.exp = Date.now() - 1;
const expiredBody = Buffer.from(JSON.stringify(payload)).toString('base64url');
const expiredSignature = crypto
  .createHmac('sha256', process.env.JIROMAP_SESSION_SECRET)
  .update(expiredBody)
  .digest('base64url');
assert.equal(verifySession(`${expiredBody}.${expiredSignature}`), null);

console.log('Session tests: PASS');
