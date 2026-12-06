// Jiro Map Cloudflare Edge: Web Admin Dashboard + WebSocket Server + REST API
const clients = new Map();
const telemetryStore = new Map(); // Lưu telemetry mới nhất của các user
const phoneHashIndex = new Map(); // Lưu SHA-256 hash SĐT -> userId (không lưu SĐT thô)
const inviteMemStore = new Map();
const userInviteMemStore = new Map();
const friendsMemStore = new Map();
const profileMemStore = new Map();
const INVITE_ALPHABET = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
const MAX_MESSAGE_BYTES = 16 * 1024;
const USER_ID_PATTERN = /^[A-Za-z0-9_-]{1,64}$/;
const INVITE_CODE_PATTERN = /^(?:JM-)?([A-Z0-9]{6,10})$/;
const SHA256_HEX_PATTERN = /^[a-f0-9]{64}$/;
const isUserId = (value) => typeof value === 'string' && USER_ID_PATTERN.test(value);

function normalizeInviteCode(raw) {
  if (typeof raw !== 'string') return null;
  let cleaned = raw.trim().toUpperCase();
  const pathMatch = cleaned.match(/\/ADD\/([A-Z0-9-]+)/);
  if (pathMatch && pathMatch[1]) cleaned = pathMatch[1];
  const m = cleaned.match(INVITE_CODE_PATTERN);
  if (!m) return null;
  return `JM-${m[1]}`;
}

function generateInviteCode() {
  const bytes = new Uint8Array(6);
  crypto.getRandomValues(bytes);
  let suffix = '';
  for (let i = 0; i < 6; i++) suffix += INVITE_ALPHABET[bytes[i] % INVITE_ALPHABET.length];
  return `JM-${suffix}`;
}

async function kvGetJson(env, key) {
  if (env.JIROMAP_KV) {
    try {
      return await env.JIROMAP_KV.get(key, { type: 'json' });
    } catch (_) {}
  }
  return null;
}

async function kvPutJson(env, key, value, ttlSeconds) {
  if (env.JIROMAP_KV) {
    try {
      const opts = ttlSeconds ? { expirationTtl: ttlSeconds } : undefined;
      await env.JIROMAP_KV.put(key, JSON.stringify(value), opts);
    } catch (_) {}
  }
}

async function readFriends(env, userId) {
  const cached = friendsMemStore.get(userId);
  if (Array.isArray(cached)) return cached;
  const stored = await kvGetJson(env, `friends:${userId}`);
  const list = Array.isArray(stored) ? stored.filter(isUserId) : [];
  friendsMemStore.set(userId, list);
  return list;
}

async function saveFriends(env, userId, list) {
  const unique = Array.from(new Set(list.filter((id) => isUserId(id) && id !== userId))).slice(0, 50);
  friendsMemStore.set(userId, unique);
  await kvPutJson(env, `friends:${userId}`, unique);
  return unique;
}

async function linkMutualFriends(env, userA, userB) {
  const [listA, listB] = await Promise.all([readFriends(env, userA), readFriends(env, userB)]);
  const [nextA, nextB] = await Promise.all([
    saveFriends(env, userA, [userB, ...listA]),
    saveFriends(env, userB, [userA, ...listB]),
  ]);
  return { friendsA: nextA, friendsB: nextB };
}

async function getOrCreateInvite(env, userId, forceRegenerate = false) {
  if (!forceRegenerate) {
    let existingCode = userInviteMemStore.get(userId);
    if (!existingCode) {
      const fromKv = await kvGetJson(env, `user_invite:${userId}`);
      if (fromKv && typeof fromKv.code === 'string') existingCode = fromKv.code;
    }
    if (existingCode) {
      const meta = inviteMemStore.get(existingCode) || await kvGetJson(env, `invite:${existingCode}`);
      if (meta && meta.userId === userId) {
        userInviteMemStore.set(userId, existingCode);
        inviteMemStore.set(existingCode, meta);
        return existingCode;
      }
    }
  }
  const code = generateInviteCode();
  const record = { userId, createdAt: Date.now() };
  userInviteMemStore.set(userId, code);
  inviteMemStore.set(code, record);
  await Promise.all([
    kvPutJson(env, `user_invite:${userId}`, { code }),
    kvPutJson(env, `invite:${code}`, record),
  ]);
  return code;
}

async function lookupInviteOwner(env, code) {
  const mem = inviteMemStore.get(code);
  if (mem && isUserId(mem.userId)) return mem.userId;
  const kv = await kvGetJson(env, `invite:${code}`);
  if (kv && isUserId(kv.userId)) {
    inviteMemStore.set(code, kv);
    return kv.userId;
  }
  return null;
}

function sanitizeNickname(raw) {
  if (typeof raw !== 'string') return null;
  const cleaned = raw.trim().replace(/\s+/g, ' ').slice(0, 24);
  return cleaned.length > 0 ? cleaned : null;
}

function sanitizeAvatarColor(raw) {
  const n = Number(raw);
  return Number.isInteger(n) && n >= 0 && n <= 4 ? n : 0;
}

const AVATAR_DATA_URL_RE = /^data:image\/(jpeg|jpg|png|webp);base64,[A-Za-z0-9+/=]{16,32768}$/;

function sanitizeAvatarPhoto(raw) {
  if (raw === null || raw === '') return null;
  if (typeof raw !== 'string') return undefined;
  const trimmed = raw.trim();
  if (!AVATAR_DATA_URL_RE.test(trimmed)) return undefined;
  return trimmed;
}

function haversineMeters(lat1, lng1, lat2, lng2) {
  const R = 6371000;
  const toRad = (d) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a = Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) ** 2;
  return Math.round(2 * R * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a)));
}

function classifyOsmTag(tags = {}) {
  const amenity = (tags.amenity || tags.shop || tags.leisure || '').toLowerCase();
  if (['cafe', 'coffee_shop', 'tea', 'bubble_tea'].includes(amenity)) return 'cafe';
  if (['restaurant', 'fast_food', 'food_court', 'street_vendor', 'bakery'].includes(amenity)) return 'food';
  if (['school', 'university', 'college', 'library'].includes(amenity)) return 'campus';
  if (['park', 'cinema', 'mall', 'playground', 'karaoke'].includes(amenity)) return 'hangout';
  return 'spot';
}

async function fetchNearbyPois(lat, lng, fallbackCity) {
  const results = [];
  const seen = new Set();
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 3200);
  try {
    const query = `[out:json][timeout:3];(node["name"](around:350,${lat},${lng});way["name"]["amenity"](around:350,${lat},${lng}););out center 12;`;
    const [overpassRes, nomRes] = await Promise.allSettled([
      fetch('https://overpass-api.de/api/interpreter', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'User-Agent': 'JiroMap/1.0 (contact@jiromap.app)',
        },
        body: `data=${encodeURIComponent(query)}`,
        signal: ctrl.signal,
      }),
      fetch(`https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${lat}&lon=${lng}&accept-language=vi`, {
        headers: { 'User-Agent': 'JiroMap/1.0 (contact@jiromap.app)' },
        signal: ctrl.signal,
      }),
    ]);

    if (overpassRes.status === 'fulfilled' && overpassRes.value.ok) {
      const data = await overpassRes.value.json();
      for (const el of (data.elements || [])) {
        const name = (el.tags?.name || '').trim();
        const eLat = el.lat ?? el.center?.lat;
        const eLng = el.lon ?? el.center?.lon;
        if (!name || !Number.isFinite(eLat) || !Number.isFinite(eLng)) continue;
        const key = name.toLowerCase();
        if (seen.has(key)) continue;
        seen.add(key);
        results.push({
          name,
          category: classifyOsmTag(el.tags),
          distanceMeters: haversineMeters(lat, lng, eLat, eLng),
          lat: eLat,
          lng: eLng,
          subtitle: el.tags?.['addr:street'] || el.tags?.amenity || fallbackCity || 'Gần bạn',
        });
      }
    }

    if (nomRes.status === 'fulfilled' && nomRes.value.ok) {
      const nom = await nomRes.value.json();
      const area = (nom.name || nom.address?.road || nom.address?.suburb || '').trim();
      if (area && !seen.has(area.toLowerCase())) {
        results.push({
          name: area,
          category: 'spot',
          distanceMeters: 0,
          lat,
          lng,
          subtitle: nom.address?.city_district || nom.address?.county || fallbackCity || 'Vị trí hiện tại',
        });
      }
    }
  } catch (_) {
  } finally {
    clearTimeout(timer);
  }

  results.sort((a, b) => a.distanceMeters - b.distanceMeters);
  if (results.length === 0 && fallbackCity) {
    results.push({
      name: `Khu vực ${fallbackCity}`,
      category: 'spot',
      distanceMeters: 0,
      lat,
      lng,
      subtitle: 'Vị trí hiện tại',
    });
  }
  return results.slice(0, 8);
}

function sanitizeStatusText(raw) {
  if (typeof raw !== 'string') return null;
  const cleaned = raw.trim().replace(/\s+/g, ' ').slice(0, 24);
  return cleaned.length > 0 ? cleaned : null;
}

async function readProfileViews(env, userId) {
  const stored = await kvGetJson(env, `views:${userId}`);
  return Number(stored?.count) || 0;
}

async function recordProfileView(env, viewerId, targetId) {
  if (!isUserId(viewerId) || !isUserId(targetId) || viewerId === targetId) return null;
  const stored = (await kvGetJson(env, `views:${targetId}`)) || { count: 0, viewers: {} };
  const viewers = typeof stored.viewers === 'object' && stored.viewers ? stored.viewers : {};
  const lastView = Number(viewers[viewerId]) || 0;
  const now = Date.now();
  // Count at most once per 12h per viewer so opening the card repeatedly doesn't inflate views.
  if (now - lastView < 12 * 60 * 60 * 1000) {
    return Number(stored.count) || 0;
  }
  const nextCount = (Number(stored.count) || 0) + 1;
  viewers[viewerId] = now;
  const trimmedViewers = Object.fromEntries(Object.entries(viewers).slice(-100));
  await kvPutJson(env, `views:${targetId}`, { count: nextCount, viewers: trimmedViewers });
  return nextCount;
}

async function readProfile(env, userId) {
  const cached = profileMemStore.get(userId);
  if (cached) return cached;
  const stored = await kvGetJson(env, `profile:${userId}`);
  const normalized = {
    nickname: sanitizeNickname(stored?.nickname),
    avatarColor: sanitizeAvatarColor(stored?.avatarColor),
    avatarPhoto: sanitizeAvatarPhoto(stored?.avatarPhoto) ?? null,
    statusText: sanitizeStatusText(stored?.statusText),
    updatedAt: Number(stored?.updatedAt) || 0,
  };
  profileMemStore.set(userId, normalized);
  return normalized;
}

async function saveProfile(env, userId, { nickname, avatarColor, avatarPhoto, statusText }) {
  const existing = await readProfile(env, userId);
  const sanitizedPhoto = sanitizeAvatarPhoto(avatarPhoto);
  const next = {
    nickname: nickname !== undefined ? sanitizeNickname(nickname) : existing.nickname,
    avatarColor: avatarColor !== undefined ? sanitizeAvatarColor(avatarColor) : existing.avatarColor,
    avatarPhoto: sanitizedPhoto === undefined ? existing.avatarPhoto : sanitizedPhoto,
    statusText: statusText !== undefined ? sanitizeStatusText(statusText) : existing.statusText,
    updatedAt: Date.now(),
  };
  profileMemStore.set(userId, next);
  await kvPutJson(env, `profile:${userId}`, next);
  const existingTelemetry = telemetryStore.get(userId);
  if (existingTelemetry) {
    telemetryStore.set(userId, {
      ...existingTelemetry,
      nickname: next.nickname,
      avatarColor: next.avatarColor,
      statusText: next.statusText,
      avatarVersion: next.updatedAt,
    });
  }
  return next;
}

function renderInviteLandingHtml(code, valid) {
  const safeCode = (code || '').replace(/[^A-Z0-9-]/g, '');
  const deepLink = `jiromap://add/${safeCode}`;
  return `<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Kết bạn trên Jiro Map</title>
  <style>
    body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;background:linear-gradient(135deg,#07152e,#0f2d57);font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',sans-serif;color:#fff;padding:20px;box-sizing:border-box}
    .card{max-width:400px;width:100%;background:rgba(255,255,255,.1);backdrop-filter:blur(16px);border:1px solid rgba(255,255,255,.22);border-radius:28px;padding:28px 22px;text-align:center}
    .badge{display:inline-block;padding:6px 12px;border-radius:999px;background:rgba(56,189,248,.18);color:#38bdf8;font-weight:800;font-size:12px;letter-spacing:.8px}
    h1{font-size:22px;margin:14px 0 8px}
    p{color:rgba(255,255,255,.8);font-size:14px;line-height:1.45;margin:0 0 18px}
    .code{font-size:24px;font-weight:900;letter-spacing:2px;background:rgba(15,23,42,.55);padding:12px 16px;border-radius:16px;margin-bottom:20px;border:1px solid rgba(255,255,255,.15)}
    .btn{display:block;width:100%;padding:14px;border-radius:16px;background:linear-gradient(135deg,#38bdf8,#2563eb);color:#fff;font-weight:800;font-size:15px;text-decoration:none;border:none;cursor:pointer;box-sizing:border-box}
    .sub{display:inline-block;margin-top:14px;color:#cbd5e1;font-size:13px;text-decoration:underline}
  </style>
</head>
<body>
  <div class="card">
    <span class="badge">JIRO MAP INVITE</span>
    <h1>${valid ? 'Lời mời kết bạn trực tiếp' : 'Mã mời không hợp lệ'}</h1>
    <p>${valid ? 'Nhấn nút bên dưới để mở ứng dụng Jiro Map và chia sẻ vị trí với bạn bè.' : 'Liên kết này không còn hiệu lực hoặc bị sai mã.'}</p>
    ${valid ? `<div class="code">${safeCode}</div>
    <a class="btn" href="${deepLink}">Mở Jiro Map &amp; Kết bạn ngay</a>` : ''}
    <a class="sub" href="https://github.com/hnam1204/JiroMap/releases/latest">Chưa có app? Tải Jiro Map tại đây</a>
  </div>
  ${valid ? `<script>setTimeout(function(){window.location.href="${deepLink}";},250);</script>` : ''}
</body>
</html>`;
}
const authorized = (request, env) => {
  const token = env.JIROMAP_ACCESS_TOKEN;
  return Boolean(token && request.headers.get('Authorization') === `Bearer ${token}`);
};
const jsonHeaders = { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' };
const TELEMETRY_TTL_MS = 2 * 60 * 1000;
const SESSION_TTL_MS = 30 * 24 * 60 * 60 * 1000;

const base64UrlEncode = (value) => btoa(value)
  .replace(/\+/g, '-')
  .replace(/\//g, '_')
  .replace(/=+$/, '');

const base64UrlDecode = (value) => {
  const standard = value.replace(/-/g, '+').replace(/_/g, '/');
  return atob(standard + '='.repeat((4 - (standard.length % 4)) % 4));
};

async function signSession(body, secret) {
  const key = await crypto.subtle.importKey(
    'raw', new TextEncoder().encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign'],
  );
  const signature = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(body));
  return base64UrlEncode(String.fromCharCode(...new Uint8Array(signature)));
}

async function createSession(secret, extra = {}) {
  if (!secret) return null;
  const payload = {
    sub: extra.userId || `u_${crypto.randomUUID().replaceAll('-', '').slice(0, 20)}`,
    exp: Date.now() + SESSION_TTL_MS,
  };
  const body = base64UrlEncode(JSON.stringify(payload));
  return {
    token: `${body}.${await signSession(body, secret)}`,
    userId: payload.sub,
    expiresAt: new Date(payload.exp).toISOString(),
  };
}

async function verifySession(token, secret) {
  if (!secret || typeof token !== 'string') return null;
  const parts = token.split('.');
  if (parts.length !== 2) return null;
  const [body, signature] = parts;
  if (!body || !signature) return null;
  const expected = await signSession(body, secret);
  if (signature.length !== expected.length) return null;
  let different = 0;
  for (let i = 0; i < signature.length; i++) different |= signature.charCodeAt(i) ^ expected.charCodeAt(i);
  if (different !== 0) return null;
  try {
    const payload = JSON.parse(base64UrlDecode(body));
    return payload.sub && payload.exp > Date.now() ? payload : null;
  } catch (_) { return null; }
}

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    const upgradeHeader = request.headers.get('Upgrade');

    if (request.method === 'OPTIONS') {
      return new Response(null, {
        status: 204,
        headers: {
          ...jsonHeaders,
          'Access-Control-Allow-Origin': '*',
          'Access-Control-Allow-Methods': 'POST, OPTIONS',
          'Access-Control-Allow-Headers': 'Content-Type',
        },
      });
    }

    if (request.method === 'POST' && url.pathname === '/api/session') {
      const session = await createSession(env.JIROMAP_SESSION_SECRET);
      if (!session) return new Response(JSON.stringify({ error: 'Session service unavailable' }), { status: 503, headers: jsonHeaders });
      return new Response(JSON.stringify(session), { headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' } });
    }

    if (request.method === 'POST' && url.pathname === '/api/profile/update') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const profile = await saveProfile(env, session.sub, {
          nickname: body.nickname,
          avatarColor: body.avatarColor,
          avatarPhoto: body.avatarPhoto,
          statusText: body.statusText,
        });
        const friendIds = await readFriends(env, session.sub);
        const frame = JSON.stringify({
          type: 'friend_profile',
          userId: session.sub,
          nickname: profile.nickname,
          avatarColor: profile.avatarColor,
          avatarPhoto: profile.avatarPhoto,
          statusText: profile.statusText,
          avatarVersion: profile.updatedAt,
        });
        for (const fid of friendIds) {
          const peerWs = clients.get(fid);
          if (peerWs) {
            try { peerWs.send(frame); } catch (_) {}
          }
        }
        return new Response(JSON.stringify({
          ok: true,
          userId: session.sub,
          nickname: profile.nickname,
          avatarColor: profile.avatarColor,
          avatarPhoto: profile.avatarPhoto,
          statusText: profile.statusText,
          avatarVersion: profile.updatedAt,
        }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/location/ping') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const lat = Number(body.lat);
        const lng = Number(body.lng);
        const speed = Number(body.speed ?? 0);
        const heading = Number(body.heading ?? 0);
        const battery = Number(body.battery ?? 100);
        if (!Number.isFinite(lat) || lat < -90 || lat > 90 ||
            !Number.isFinite(lng) || lng < -180 || lng > 180 ||
            !Number.isFinite(speed) || speed < 0 || speed > 500 ||
            !Number.isFinite(heading) || heading < 0 || heading > 360 ||
            !Number.isInteger(battery) || battery < 0 || battery > 100) {
          return new Response(JSON.stringify({ error: 'Invalid telemetry payload' }), {
            status: 400,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const profile = await readProfile(env, session.sub);
        const telemetry = {
          userId: session.sub,
          nickname: profile.nickname,
          avatarColor: profile.avatarColor,
          statusText: profile.statusText,
          lat,
          lng,
          speed,
          heading,
          battery,
          timestamp: Date.now(),
        };
        telemetryStore.set(telemetry.userId, telemetry);
        const payload = JSON.stringify({ type: 'friend_update', ...telemetry });
        if (body.targetId && isUserId(body.targetId) && clients.has(body.targetId)) {
          try { clients.get(body.targetId).send(payload); } catch (_) {}
        }
        return new Response(JSON.stringify({ ok: true }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'GET' && url.pathname.startsWith('/add/')) {
      const code = normalizeInviteCode(url.pathname.slice(5));
      const owner = code ? await lookupInviteOwner(env, code) : null;
      return new Response(renderInviteLandingHtml(code || '', Boolean(owner)), {
        status: owner ? 200 : 404,
        headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' },
      });
    }

    if (request.method === 'POST' && url.pathname === '/api/friends/invite') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const code = await getOrCreateInvite(env, session.sub, Boolean(body.regenerate));
        const [friends, profileViews] = await Promise.all([
          readFriends(env, session.sub),
          readProfileViews(env, session.sub),
        ]);
        const origin = url.origin;
        return new Response(JSON.stringify({
          code,
          inviteUrl: `${origin}/add/${code}`,
          deepLink: `jiromap://add/${code}`,
          friends,
          profileViews,
        }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/friends/accept-invite') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const code = normalizeInviteCode(body.code || '');
        if (!code) {
          return new Response(JSON.stringify({ error: 'Mã mời hoặc liên kết không đúng định dạng' }), {
            status: 400,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const ownerUserId = await lookupInviteOwner(env, code);
        if (!ownerUserId) {
          return new Response(JSON.stringify({ error: 'Không tìm thấy mã mời này' }), {
            status: 404,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        if (ownerUserId === session.sub) {
          return new Response(JSON.stringify({ error: 'Đây là mã kết bạn của chính bạn' }), {
            status: 400,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }

        const { friendsA } = await linkMutualFriends(env, session.sub, ownerUserId);
        const [callerProfile, ownerProfile] = await Promise.all([
          readProfile(env, session.sub),
          readProfile(env, ownerUserId),
        ]);

        const ownerWs = clients.get(ownerUserId);
        if (ownerWs) {
          try {
            ownerWs.send(JSON.stringify({
              type: 'friend_accepted',
              fromUserId: session.sub,
              displayName: callerProfile.nickname || session.sub,
              timestamp: Date.now(),
            }));
            const callerTelemetry = telemetryStore.get(session.sub);
            if (callerTelemetry) {
              ownerWs.send(JSON.stringify({ type: 'friend_update', ...callerTelemetry }));
            }
          } catch (_) {}
        }

        const callerWs = clients.get(session.sub);
        const ownerTelemetry = telemetryStore.get(ownerUserId);
        if (callerWs && ownerTelemetry) {
          try {
            callerWs.send(JSON.stringify({ type: 'friend_update', ...ownerTelemetry }));
          } catch (_) {}
        }

        return new Response(JSON.stringify({
          ok: true,
          friendId: ownerUserId,
          friendNickname: ownerProfile.nickname,
          friendAvatarColor: ownerProfile.avatarColor,
          friendAvatarPhoto: ownerProfile.avatarPhoto,
          friendStatusText: ownerProfile.statusText,
          friends: friendsA,
          friendTelemetry: ownerTelemetry || null,
        }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/friends/list') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const friendIds = await readFriends(env, session.sub);
        const items = await Promise.all(friendIds.map(async (id) => {
          const p = await readProfile(env, id);
          return {
            userId: id,
            nickname: p.nickname,
            avatarColor: p.avatarColor,
            avatarPhoto: p.avatarPhoto,
            statusText: p.statusText,
            avatarVersion: p.updatedAt,
            online: clients.has(id),
            telemetry: telemetryStore.get(id) || null,
          };
        }));
        return new Response(JSON.stringify({ friends: items }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/friends/remove') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const targetId = body.friendId;
        if (!isUserId(targetId)) {
          return new Response(JSON.stringify({ error: 'Invalid friendId' }), {
            status: 400,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const [listA, listB] = await Promise.all([readFriends(env, session.sub), readFriends(env, targetId)]);
        const nextA = await saveFriends(env, session.sub, listA.filter((id) => id !== targetId));
        await saveFriends(env, targetId, listB.filter((id) => id !== session.sub));
        return new Response(JSON.stringify({ ok: true, friends: nextA }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/friends/register-phone') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        const phoneHash = typeof body.phoneHash === 'string' ? body.phoneHash.toLowerCase() : '';
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        if (!SHA256_HEX_PATTERN.test(phoneHash)) {
          return new Response(JSON.stringify({ error: 'Invalid phone hash' }), {
            status: 400,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        phoneHashIndex.set(phoneHash, {
          userId: session.sub,
          updatedAt: Date.now(),
        });
        return new Response(JSON.stringify({ ok: true }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/friends/match') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const hashes = Array.isArray(body.hashes) ? body.hashes.slice(0, 500) : [];
        const matches = [];
        for (const raw of hashes) {
          const h = typeof raw === 'string' ? raw.toLowerCase() : '';
          if (!SHA256_HEX_PATTERN.test(h)) continue;
          const profile = phoneHashIndex.get(h);
          if (profile && profile.userId !== session.sub) {
            matches.push({ ...profile, phoneHash: h });
          }
        }
        return new Response(JSON.stringify({ matches }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    // ========================================================
    // 1. WEBSOCKET ROUTE: Dành cho Mobile App
    // ========================================================
    if (upgradeHeader && upgradeHeader.toLowerCase() === 'websocket') {
      const pair = new WebSocketPair();
      const [client, server] = Object.values(pair);

      server.accept();
      let currentUserId = null;
      let authenticated = false;
      let windowStartedAt = Date.now();
      let messageCount = 0;

      server.addEventListener('message', async (event) => {
        try {
          if (new TextEncoder().encode(event.data).byteLength > MAX_MESSAGE_BYTES) {
            server.close(1009, 'Message too large');
            return;
          }
          const data = JSON.parse(event.data);
          const now = Date.now();
          if (now - windowStartedAt >= 10000) {
            windowStartedAt = now;
            messageCount = 0;
          }
          if (++messageCount > 120) {
            server.close(1008, 'Rate limit exceeded');
            return;
          }

          if (data.type === 'auth') {
            if (authenticated) return;
            const session = await verifySession(data.token, env.JIROMAP_SESSION_SECRET);
            authenticated = Boolean(session);
            if (session) {
              currentUserId = session.sub;
            }
            if (authenticated) {
              server.send(JSON.stringify({
                type: 'authenticated',
                userId: currentUserId,
              }));
            } else {
              server.close(1008, 'Authentication required');
            }
            return;
          }

          if (!authenticated || !isUserId(data.userId)) return;

          if (data.type === 'register') {
            if (!currentUserId || data.userId !== currentUserId) return;
            if (clients.get(currentUserId) === server) return;
            clients.set(currentUserId, server);
            server.send(JSON.stringify({
              type: 'registered',
              userId: currentUserId,
            }));
            const friendIds = await readFriends(env, currentUserId);
            for (const fid of friendIds) {
              const latest = telemetryStore.get(fid);
              if (latest) {
                try { server.send(JSON.stringify({ type: 'friend_update', ...latest })); } catch (_) {}
              }
            }
            return;
          }

          if (data.type === 'location' && currentUserId === data.userId) {
            const lat = Number(data.lat);
            const lng = Number(data.lng);
            const speed = Number(data.speed ?? 0);
            const heading = Number(data.heading ?? 0);
            const battery = Number(data.battery ?? 100);
            if (!Number.isFinite(lat) || lat < -90 || lat > 90 ||
                !Number.isFinite(lng) || lng < -180 || lng > 180 ||
                !Number.isFinite(speed) || speed < 0 || speed > 500 ||
                !Number.isFinite(heading) || heading < 0 || heading > 360 ||
                !Number.isInteger(battery) || battery < 0 || battery > 100) return;
            const senderProfile = await readProfile(env, currentUserId);
            const telemetry = {
              userId: currentUserId,
              nickname: senderProfile.nickname,
              avatarColor: senderProfile.avatarColor,
              statusText: senderProfile.statusText,
              lat, lng, speed, heading, battery,
              timestamp: Date.now(),
            };

            // Lưu vào store để Web Admin xem
            if (telemetry.userId) {
              telemetryStore.set(telemetry.userId, telemetry);
            }

            const payload = JSON.stringify({ type: 'friend_update', ...telemetry });

            const recipients = new Set();
            if (isUserId(data.targetId)) recipients.add(data.targetId);
            const mutual = await readFriends(env, currentUserId);
            for (const fid of mutual) recipients.add(fid);
            for (const uid of recipients) {
              if (uid === currentUserId) continue;
              const peerWs = clients.get(uid);
              if (peerWs) {
                try { peerWs.send(payload); } catch (_) {}
              }
            }
          }

          if (data.type === 'chat' && currentUserId === data.userId) {
            const text = typeof data.text === 'string' ? data.text.trim().slice(0, 500) : '';
            if (!text) return;
            const senderProfile = await readProfile(env, currentUserId);
            const payload = JSON.stringify({
              type: 'chat_message',
              fromUserId: currentUserId,
              fromName: senderProfile.nickname || currentUserId,
              text,
              isQuickAction: Boolean(data.isQuickAction),
              timestamp: Date.now(),
            });
            if (data.targetId && isUserId(data.targetId) && clients.has(data.targetId)) {
              try { clients.get(data.targetId).send(payload); } catch (_) {}
            } else {
              clients.forEach((ws, uid) => {
                if (uid !== currentUserId) {
                  try { ws.send(payload); } catch (_) {}
                }
              });
            }
          }

          if ((data.type === 'friend_request' || data.type === 'friend_accept') &&
              currentUserId === data.userId &&
              isUserId(data.targetId)) {
            const targetWs = clients.get(data.targetId);
            if (targetWs) {
              try {
                targetWs.send(JSON.stringify({
                  type: data.type === 'friend_request' ? 'friend_request' : 'friend_accepted',
                  fromUserId: currentUserId,
                  displayName: typeof data.displayName === 'string' ? data.displayName.slice(0, 80) : currentUserId,
                  timestamp: Date.now(),
                }));
              } catch (_) {}
            }
          }

          if (data.type === 'nudge' &&
              currentUserId === data.userId &&
              isUserId(data.targetId)) {
            const targetWs = clients.get(data.targetId);
            if (targetWs) {
              const senderProfile = await readProfile(env, currentUserId);
              try {
                targetWs.send(JSON.stringify({
                  type: 'nudge',
                  fromUserId: currentUserId,
                  displayName: senderProfile.nickname || (typeof data.displayName === 'string' ? data.displayName.slice(0, 80) : currentUserId),
                  intensity: 'heavy',
                  timestamp: Date.now(),
                }));
              } catch (_) {}
            }
          }
        } catch (_) {}
      });

      server.addEventListener('close', () => {
        if (currentUserId && clients.get(currentUserId) === server) clients.delete(currentUserId);
      });

      return new Response(null, { status: 101, webSocket: client });
    }

    if (request.method === 'GET' && url.pathname.startsWith('/api/avatar/')) {
      const targetId = url.pathname.slice('/api/avatar/'.length);
      if (!isUserId(targetId)) return new Response('Bad id', { status: 400 });
      const prof = await readProfile(env, targetId);
      if (!prof.avatarPhoto) return new Response('Not found', { status: 404 });
      const m = prof.avatarPhoto.match(/^data:(image\/[a-z]+);base64,(.+)$/);
      if (!m) return new Response('Invalid image', { status: 500 });
      const binStr = atob(m[2]);
      const bytes = new Uint8Array(binStr.length);
      for (let i = 0; i < binStr.length; i++) bytes[i] = binStr.charCodeAt(i);
      return new Response(bytes, {
        headers: {
          'Content-Type': m[1],
          'Cache-Control': 'public, max-age=300',
          'Access-Control-Allow-Origin': '*',
        },
      });
    }

    if (request.method === 'POST' && url.pathname === '/api/poi/nearby') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const lat = Number(body.lat);
        const lng = Number(body.lng);
        if (!Number.isFinite(lat) || lat < -90 || lat > 90 || !Number.isFinite(lng) || lng < -180 || lng > 180) {
          return new Response(JSON.stringify({ error: 'Invalid coordinates' }), {
            status: 400,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const pois = await fetchNearbyPois(lat, lng, request.cf?.city || '');
        return new Response(JSON.stringify({ pois }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/profile/view') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const count = await recordProfileView(env, session.sub, body.targetId);
        return new Response(JSON.stringify({ ok: count !== null, count: count ?? 0 }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/friends/suggestions') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const myFriends = await readFriends(env, session.sub);
        const myFriendSet = new Set([session.sub, ...myFriends]);
        const mutualCounts = new Map();
        await Promise.all(myFriends.slice(0, 20).map(async (fid) => {
          const secondDegree = await readFriends(env, fid);
          for (const candidateId of secondDegree) {
            if (!myFriendSet.has(candidateId)) {
              mutualCounts.set(candidateId, (mutualCounts.get(candidateId) || 0) + 1);
            }
          }
        }));
        const ranked = Array.from(mutualCounts.entries())
          .sort((a, b) => b[1] - a[1])
          .slice(0, 8);
        const suggestions = await Promise.all(ranked.map(async ([uid, mutualCount]) => {
          const p = await readProfile(env, uid);
          return {
            userId: uid,
            nickname: p.nickname,
            avatarColor: p.avatarColor,
            avatarPhoto: p.avatarPhoto,
            statusText: p.statusText,
            mutualCount,
          };
        }));
        return new Response(JSON.stringify({ suggestions }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/friends/connect-suggestion') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const targetId = body.targetId;
        if (!isUserId(targetId) || targetId === session.sub) {
          return new Response(JSON.stringify({ error: 'Invalid targetId' }), {
            status: 400,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const [myFriends, targetFriends] = await Promise.all([
          readFriends(env, session.sub),
          readFriends(env, targetId),
        ]);
        const targetSet = new Set(targetFriends);
        const hasMutual = myFriends.some((fid) => targetSet.has(fid));
        if (!hasMutual) {
          return new Response(JSON.stringify({ error: 'Cần có ít nhất 1 bạn chung hoặc dùng mã QR/link mời' }), {
            status: 403,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const { friendsA } = await linkMutualFriends(env, session.sub, targetId);
        const [callerProfile, targetProfile] = await Promise.all([
          readProfile(env, session.sub),
          readProfile(env, targetId),
        ]);
        const targetWs = clients.get(targetId);
        if (targetWs) {
          try {
            targetWs.send(JSON.stringify({
              type: 'friend_accepted',
              fromUserId: session.sub,
              displayName: callerProfile.nickname || session.sub,
              timestamp: Date.now(),
            }));
          } catch (_) {}
        }
        return new Response(JSON.stringify({
          ok: true,
          friendId: targetId,
          friendNickname: targetProfile.nickname,
          friendAvatarColor: targetProfile.avatarColor,
          friendAvatarPhoto: targetProfile.avatarPhoto,
          friendStatusText: targetProfile.statusText,
          friends: friendsA,
          friendTelemetry: telemetryStore.get(targetId) || null,
        }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/checkins/share') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const targetId = body.withFriendId;
        const checkin = body.checkin;
        if (!isUserId(targetId) || !checkin || typeof checkin !== 'object') {
          return new Response(JSON.stringify({ error: 'Invalid payload' }), {
            status: 400,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const friends = await readFriends(env, session.sub);
        if (!friends.includes(targetId)) {
          return new Response(JSON.stringify({ error: 'Not mutual friends' }), {
            status: 403,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const senderProfile = await readProfile(env, session.sub);
        const sharedEntry = {
          id: String(checkin.id || `shr_${Date.now()}`).slice(0, 64),
          placeName: String(checkin.placeName || 'Địa điểm chung').slice(0, 80),
          category: String(checkin.category || 'spot').slice(0, 24),
          withFriendName: senderProfile.nickname || session.sub,
          lat: Number(checkin.lat) || 0,
          lng: Number(checkin.lng) || 0,
          durationMinutes: Number(checkin.durationMinutes) || 0,
          createdAt: Number(checkin.createdAt) || Date.now(),
        };
        const existingSync = (await kvGetJson(env, `sync:${targetId}`)) || { scratchCells: [], checkins: [], updatedAt: 0 };
        const prevCheckins = Array.isArray(existingSync.checkins) ? existingSync.checkins : [];
        const deduped = [sharedEntry, ...prevCheckins.filter((c) => c.id !== sharedEntry.id)].slice(0, 80);
        await kvPutJson(env, `sync:${targetId}`, {
          scratchCells: Array.isArray(existingSync.scratchCells) ? existingSync.scratchCells : [],
          checkins: deduped,
          updatedAt: Date.now(),
        });
        const targetWs = clients.get(targetId);
        if (targetWs) {
          try {
            targetWs.send(JSON.stringify({
              type: 'shared_checkin',
              fromUserId: session.sub,
              checkin: sharedEntry,
            }));
          } catch (_) {}
        }
        return new Response(JSON.stringify({ ok: true }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/sync/push') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const scratchCells = Array.isArray(body.scratchCells)
          ? body.scratchCells.map(String).filter((s) => /^-?\d+:-?\d+$/.test(s)).slice(0, 12000)
          : [];
        const checkins = Array.isArray(body.checkins) ? body.checkins.slice(0, 80) : [];
        const snapshot = {
          scratchCells,
          checkins,
          updatedAt: Date.now(),
        };
        await kvPutJson(env, `sync:${session.sub}`, snapshot);
        return new Response(JSON.stringify({ ok: true, updatedAt: snapshot.updatedAt }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/sync/pull') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        const stored = await kvGetJson(env, `sync:${session.sub}`);
        return new Response(JSON.stringify(stored || { scratchCells: [], checkins: [], updatedAt: 0 }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: err.message }), {
          status: 400,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    // ========================================================
    // 2. REST API ROUTE: Trả dữ liệu JSON cho Admin / App
    // ========================================================
    if (url.pathname === '/api/geo' || url.pathname === '/api/ip-geo') {
      const lat = parseFloat(request.cf?.latitude) || 10.823;
      const lng = parseFloat(request.cf?.longitude) || 106.63;
      return new Response(JSON.stringify({
        status: 'success',
        latitude: lat,
        longitude: lng,
        city: request.cf?.city || 'Hồ Chí Minh',
        region: request.cf?.region || 'SG',
        country: request.cf?.country || 'VN',
      }), {
          headers: jsonHeaders,
      });
    }

    if (url.pathname === '/api/status') {
      return new Response(JSON.stringify({
        status: 'online',
        service: 'Jiro Map Edge Server',
        colo: request.cf?.colo || 'EDGE',
        country: request.cf?.country || 'VN',
        activeSockets: clients.size,
        trackedUsers: telemetryStore.size,
        uptime: '99.99%',
      }), {
          headers: jsonHeaders,
      });
    }

    if (url.pathname === '/api/telemetry') {
      if (!authorized(request, env)) return new Response(JSON.stringify({ error: 'Unauthorized' }), { status: 401, headers: jsonHeaders });
      const cutoff = Date.now() - TELEMETRY_TTL_MS;
      for (const [userId, telemetry] of telemetryStore) {
        if (telemetry.timestamp < cutoff) telemetryStore.delete(userId);
      }
      const list = Array.from(telemetryStore.values());
      return new Response(JSON.stringify(list), {
        headers: jsonHeaders,
      });
    }

    // ========================================================
    // 3. WEB ADMIN DASHBOARD: Giao diện quản trị hiện đại
    // ========================================================
    const cfLocation = `${request.cf?.city || 'TP. Hồ Chí Minh'} (${request.cf?.colo || 'SGN'})`;
    const adminHtml = `<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Jiro Map - Cloudflare Edge Admin</title>
  <script src="https://cdn.tailwindcss.com"></script>
  <script src="https://unpkg.com/maplibre-gl@latest/dist/maplibre-gl.js"></script>
  <link href="https://unpkg.com/maplibre-gl@latest/dist/maplibre-gl.css" rel="stylesheet" />
</head>
<body class="bg-slate-950 text-slate-100 font-sans min-h-screen">
  <!-- Header -->
  <header class="border-b border-slate-800 bg-slate-900/80 backdrop-blur sticky top-0 z-50">
    <div class="max-w-7xl mx-auto px-4 py-3 flex justify-between items-center">
      <div class="flex items-center gap-3">
        <div class="w-8 h-8 rounded-lg bg-blue-600 flex items-center justify-center font-bold text-white shadow-lg shadow-blue-500/30">J</div>
        <div>
          <h1 class="font-bold text-base tracking-wide flex items-center gap-2">
            Jiro Map Edge Admin
            <span class="text-xs px-2 py-0.5 rounded-full bg-emerald-500/10 text-emerald-400 border border-emerald-500/20">LIVE</span>
          </h1>
          <p class="text-xs text-slate-400">Cloudflare Worker: jiromap.coongviec.workers.dev</p>
        </div>
      </div>
      <div class="flex items-center gap-4 text-xs">
        <span class="text-slate-400">Node: <strong class="text-slate-200">${cfLocation}</strong></span>
        <input id="admin-token" type="password" placeholder="Admin token" class="w-32 px-2 py-1 rounded bg-slate-800 border border-slate-700 text-slate-200" />
        <button onclick="fetchData()" class="px-3 py-1.5 rounded-lg bg-blue-600 hover:bg-blue-500 text-white font-semibold transition">Làm mới</button>
      </div>
    </div>
  </header>

  <!-- Metrics Grid -->
  <main class="max-w-7xl mx-auto px-4 py-6 space-y-6">
    <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
      <div class="p-4 rounded-xl bg-slate-900 border border-slate-800">
        <p class="text-xs text-slate-400 font-medium">KẾT NỐI SOCKET LIVE</p>
        <p id="stat-sockets" class="text-2xl font-black text-emerald-400 mt-1">${clients.size}</p>
      </div>
      <div class="p-4 rounded-xl bg-slate-900 border border-slate-800">
        <p class="text-xs text-slate-400 font-medium">THIẾT BỊ ĐÃ THEO DÕI</p>
        <p id="stat-tracked" class="text-2xl font-black text-blue-400 mt-1">${telemetryStore.size}</p>
      </div>
      <div class="p-4 rounded-xl bg-slate-900 border border-slate-800">
        <p class="text-xs text-slate-400 font-medium">ĐỘ TRỄ TRUNG BÌNH (EDGE)</p>
        <p class="text-2xl font-black text-amber-400 mt-1">< 20 ms</p>
      </div>
      <div class="p-4 rounded-xl bg-slate-900 border border-slate-800">
        <p class="text-xs text-slate-400 font-medium">TRẠNG THÁI HẠ TẦNG</p>
        <p class="text-2xl font-black text-purple-400 mt-1">100% Hoạt động</p>
      </div>
    </div>

    <!-- Map & Table Grid -->
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Mini Map -->
      <div class="lg:col-span-2 rounded-xl bg-slate-900 border border-slate-800 overflow-hidden flex flex-col h-[480px]">
        <div class="p-3 border-b border-slate-800 flex justify-between items-center bg-slate-900/50">
          <span class="text-xs font-bold text-slate-300">BẢN ĐỒ VỊ TRÍ BẠN BÈ THỜI GIAN THỰC</span>
          <span class="text-[11px] text-slate-500">Google Maps Roadmap (0đ)</span>
        </div>
        <div id="admin-map" class="flex-1 w-full"></div>
      </div>

      <!-- Telemetry List -->
      <div class="rounded-xl bg-slate-900 border border-slate-800 flex flex-col h-[480px]">
        <div class="p-3 border-b border-slate-800 flex justify-between items-center">
          <span class="text-xs font-bold text-slate-300">DANH SÁCH THIẾT BỊ</span>
          <span id="user-count" class="text-xs text-slate-400">0 online</span>
        </div>
        <div id="device-list" class="flex-1 overflow-y-auto p-3 space-y-2">
          <div class="text-center py-10 text-xs text-slate-500">Chưa có thiết bị nào truyền GPS. Hãy mở app trên điện thoại.</div>
        </div>
      </div>
    </div>
  </main>

  <script>
    let map = new maplibregl.Map({
      container: 'admin-map',
      style: {
        version: 8,
        sources: {
          'google-tiles': {
            type: 'raster',
            tiles: [
              'https://mt0.google.com/vt/lyrs=m&hl=vi&x={x}&y={y}&z={z}',
              'https://mt1.google.com/vt/lyrs=m&hl=vi&x={x}&y={y}&z={z}',
              'https://mt2.google.com/vt/lyrs=m&hl=vi&x={x}&y={y}&z={z}',
              'https://mt3.google.com/vt/lyrs=m&hl=vi&x={x}&y={y}&z={z}'
            ],
            tileSize: 256
          }
        },
        layers: [
          {
            id: 'google-tiles-layer',
            type: 'raster',
            source: 'google-tiles',
            minzoom: 0,
            maxzoom: 22
          }
        ]
      },
      center: [106.4716, 10.8872],
      zoom: 14
    });

    let markers = {};

    async function fetchData() {
      try {
        const token = document.getElementById('admin-token').value || '';
        const res = await fetch('/api/telemetry', { headers: { Authorization: 'Bearer ' + token } });
        if (res.status === 401) throw new Error('Admin token không hợp lệ');
        const list = await res.json();
        const listEl = document.getElementById('device-list');
        document.getElementById('user-count').innerText = list.length + ' online';

        if (list.length > 0) {
          listEl.innerHTML = '';
          list.forEach(u => {
            const isDriving = u.speed >= 15;
            listEl.innerHTML += \`
              <div class="p-3 rounded-lg bg-slate-800/60 border border-slate-700 flex justify-between items-center">
                <div>
                  <div class="font-bold text-sm text-white flex items-center gap-2">
                    \${String(u.userId).replace(/[&<>'"]/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;',"'":'&#39;','\"':'&quot;'}[c]))}
                    <span class="text-[10px] px-1.5 py-0.5 rounded \${isDriving ? 'bg-amber-500/20 text-amber-300' : 'bg-slate-700 text-slate-400'}">
                      \${isDriving ? 'LÁI XE' : 'ĐỨNG YÊN'}
                    </span>
                  </div>
                  <div class="text-xs text-slate-400 mt-1">Pin: \${u.battery}% • Hướng: \${u.heading}°</div>
                </div>
                <div class="text-right">
                  <div class="font-black text-lg \${isDriving ? 'text-amber-400' : 'text-slate-300'}">\${Math.round(u.speed)} km/h</div>
                  <div class="text-[10px] text-slate-500">\${new Date(u.timestamp).toLocaleTimeString()}</div>
                </div>
              </div>
            \`;

            // Vẽ / Cập nhật Marker trên bản đồ
            if (u.lng && u.lat) {
              if (!markers[u.userId]) {
                const el = document.createElement('div');
                el.className = 'w-6 h-6 rounded-full bg-red-500 border-2 border-white shadow-lg flex items-center justify-center text-[10px] font-bold text-white';
                el.innerText = u.userId.substring(0, 2).toUpperCase();
                markers[u.userId] = new maplibregl.Marker({ element: el })
                  .setLngLat([u.lng, u.lat])
                  .setPopup(new maplibregl.Popup().setText(\`\${u.userId}: \${Math.round(u.speed)} km/h\`))
                  .addTo(map);
              } else {
                markers[u.userId].setLngLat([u.lng, u.lat]);
              }
            }
          });
        }
      } catch (e) {
        console.error(e);
      }
    }

    // Tự động cập nhật mỗi 3 giây
    setInterval(fetchData, 3000);
    map.on('load', fetchData);
  </script>
</body>
</html>`;

    return new Response(adminHtml, {
      headers: { 'Content-Type': 'text/html; charset=utf-8' },
    });
  },
};
