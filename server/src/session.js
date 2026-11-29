const crypto = require('crypto');

const SESSION_TTL_MS = 30 * 24 * 60 * 60 * 1000;

function getSecret() {
  return process.env.JIROMAP_SESSION_SECRET || '';
}

function encode(value) {
  return Buffer.from(JSON.stringify(value)).toString('base64url');
}

function sign(value) {
  return crypto.createHmac('sha256', getSecret()).update(value).digest('base64url');
}

function createSession() {
  if (!getSecret()) throw new Error('JIROMAP_SESSION_SECRET is required');
  const payload = {
    sub: `u_${crypto.randomUUID().replaceAll('-', '')}`,
    exp: Date.now() + SESSION_TTL_MS,
  };
  const body = encode(payload);
  return { token: `${body}.${sign(body)}`, userId: payload.sub, expiresAt: new Date(payload.exp).toISOString() };
}

function verifySession(token) {
  if (!getSecret() || typeof token !== 'string') return null;
  const parts = token.split('.');
  if (parts.length !== 2) return null;
  const [body, signature] = parts;
  if (!body || !signature) return null;
  const expected = sign(body);
  const left = Buffer.from(signature);
  const right = Buffer.from(expected);
  if (left.length !== right.length || !crypto.timingSafeEqual(left, right)) return null;
  try {
    const payload = JSON.parse(Buffer.from(body, 'base64url').toString('utf8'));
    if (!payload.sub || !Number.isFinite(payload.exp) || payload.exp <= Date.now()) return null;
    return { userId: payload.sub };
  } catch (_) {
    return null;
  }
}

module.exports = { createSession, verifySession };
