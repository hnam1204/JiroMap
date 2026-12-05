// Jiro Map Cloudflare Edge: Web Admin Dashboard + WebSocket Server + REST API
const clients = new Map();
const telemetryStore = new Map(); // Lưu telemetry mới nhất của các user
const phoneHashIndex = new Map(); // Lưu SHA-256 hash SĐT -> thông tin định danh (không lưu SĐT thô)
const huflitDirectoryStore = new Map(); // Danh bạ sinh viên HUFLIT đang hoạt động (chỉ role huflit truy cập)
const HUFLIT_CAMPUSES = [
  { id: 'svh', name: 'HUFLIT Cơ sở Sư Vạn Hạnh', shortName: 'Sư Vạn Hạnh', lat: 10.776019, lng: 106.667397 },
  { id: 'hm', name: 'HUFLIT Cơ sở Hóc Môn', shortName: 'Hóc Môn', lat: 10.865528, lng: 106.600442 },
];
const MAX_MESSAGE_BYTES = 16 * 1024;
const USER_ID_PATTERN = /^[A-Za-z0-9_-]{1,64}$/;
const SHA256_HEX_PATTERN = /^[a-f0-9]{64}$/;
const isUserId = (value) => typeof value === 'string' && USER_ID_PATTERN.test(value);
const resolveSessionRole = (session) => (
  session && (session.role === 'huflit' || session.isHuflit === true) ? 'huflit' : 'guest'
);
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
  const isHuflit = Boolean(extra.isHuflit || extra.role === 'huflit');
  const role = isHuflit ? 'huflit' : 'guest';
  const payload = {
    sub: extra.userId || `guest_${crypto.randomUUID().replaceAll('-', '').slice(0, 20)}`,
    studentId: extra.studentId || null,
    fullName: extra.fullName || null,
    isHuflit,
    role,
    exp: Date.now() + SESSION_TTL_MS,
  };
  const body = base64UrlEncode(JSON.stringify(payload));
  return {
    token: `${body}.${await signSession(body, secret)}`,
    userId: payload.sub,
    studentId: payload.studentId,
    fullName: payload.fullName,
    isHuflit: payload.isHuflit,
    role: payload.role,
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

function parsePortalLoginResponse({ status, location, text, fallbackUsername }) {
  const hasLoginForm = text.includes('txtTaiKhoan') || text.includes('txtMatKhau');

  if (text.includes('kh&#244;ng ch&#237;nh x&#225;c') || text.includes('không chính xác')) {
    return { success: false, error: 'Tên đăng nhập hoặc mật khẩu không chính xác' };
  }

  const redirectedAway =
    status === 302 && !location.toLowerCase().includes('/login');
  const loggedInBody =
    status === 200 &&
    !hasLoginForm &&
    (text.includes('lblHoTen') ||
      text.includes('class="username"') ||
      text.includes("class='username'") ||
      text.includes('Đăng xuất') ||
      text.includes('Logout'));

  if (redirectedAway || loggedInBody) {
    let fullName = null;
    const nameMatch = text.match(/<span[^>]*id=["']lblHoTen["'][^>]*>(.*?)<\/span>/i) ||
                      text.match(/class=["']username["'][^>]*>(.*?)<\/span>/i) ||
                      text.match(/welcome[^>]*>(.*?)<\//i);
    if (nameMatch && nameMatch[1]) {
      fullName = nameMatch[1].replace(/<[^>]+>/g, '').trim();
    }

    const idMatch = text.match(/\b(\d{2}[A-Z]{2}\d{4,6})\b/i);
    const resolvedStudentId = (fallbackUsername && fallbackUsername.trim()) || (idMatch ? idMatch[1].toUpperCase() : null);
    if (!resolvedStudentId) {
      return { success: false, error: 'Không đọc được MSSV từ phiên Portal HUFLIT' };
    }

    return {
      success: true,
      studentId: resolvedStudentId,
      fullName: fullName || resolvedStudentId,
    };
  }

  if (hasLoginForm) {
    return { success: false, error: 'Đăng nhập portal không thành công, vui lòng kiểm tra lại thông tin' };
  }

  return { success: false, error: 'Không thể xác thực với cổng Portal HUFLIT' };
}

async function verifyHuflitPortal(username, password) {
  const loginUrl = 'https://portal.huflit.edu.vn/Login';
  const postBody = new URLSearchParams({
    txtTaiKhoan: username,
    txtMatKhau: password,
  }).toString();

  const response = await fetch(loginUrl, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/x-www-form-urlencoded',
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    },
    body: postBody,
    redirect: 'manual',
  });

  return parsePortalLoginResponse({
    status: response.status,
    location: response.headers.get('location') || '',
    text: await response.text(),
    fallbackUsername: username,
  });
}

async function issueHuflitSession(env, verifyResult) {
  const safeStudentId = verifyResult.studentId
    .replace(/[^A-Za-z0-9_-]/g, '_')
    .slice(0, 56);
  const session = await createSession(env.JIROMAP_SESSION_SECRET, {
    userId: `sv_${safeStudentId}`,
    studentId: verifyResult.studentId,
    fullName: verifyResult.fullName,
    isHuflit: true,
    role: 'huflit',
  });
  if (!session) return null;
  huflitDirectoryStore.set(session.userId, {
    userId: session.userId,
    studentId: verifyResult.studentId,
    fullName: verifyResult.fullName,
    updatedAt: Date.now(),
  });
  return session;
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

    if (request.method === 'POST' && url.pathname === '/api/huflit/verify') {
      try {
        const body = await request.json();
        const { username, password } = body;
        if (!username || !password) {
          return new Response(JSON.stringify({ error: 'Vui lòng cung cấp đầy đủ tên đăng nhập và mật khẩu' }), {
            status: 400,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }

        const verifyResult = await verifyHuflitPortal(username, password);
        if (!verifyResult.success) {
          return new Response(JSON.stringify({ error: verifyResult.error }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }

        const session = await issueHuflitSession(env, verifyResult);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Session service unavailable' }), {
            status: 503,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }

        return new Response(JSON.stringify({
          success: true,
          session,
          student: {
            studentId: verifyResult.studentId,
            fullName: verifyResult.fullName,
            isHuflit: true,
            role: 'huflit',
          },
        }), {
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      } catch (err) {
        return new Response(JSON.stringify({ error: 'Lỗi xử lý xác thực: ' + err.message }), {
          status: 500,
          headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
        });
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/huflit/directory') {
      try {
        const body = await request.json();
        const session = await verifySession(body.token, env.JIROMAP_SESSION_SECRET);
        if (!session) {
          return new Response(JSON.stringify({ error: 'Unauthorized' }), {
            status: 401,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }
        if (resolveSessionRole(session) !== 'huflit') {
          return new Response(JSON.stringify({
            error: 'Danh bạ sinh viên HUFLIT chỉ mở khóa cho tài khoản HUFLIT đã xác thực.',
            requiredRole: 'huflit',
          }), {
            status: 403,
            headers: { ...jsonHeaders, 'Access-Control-Allow-Origin': '*' },
          });
        }

        const peers = [];
        for (const [uid, entry] of huflitDirectoryStore) {
          if (uid === session.sub) continue;
          peers.push({
            userId: entry.userId,
            studentId: entry.studentId,
            fullName: entry.fullName,
            online: clients.has(uid),
            updatedAt: entry.updatedAt,
          });
        }
        peers.sort((a, b) => Number(b.online) - Number(a.online) || b.updatedAt - a.updatedAt);

        return new Response(JSON.stringify({
          role: 'huflit',
          campuses: HUFLIT_CAMPUSES,
          students: peers.slice(0, 50),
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
        const telemetry = {
          userId: session.sub,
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
          studentId: session.studentId || null,
          fullName: session.fullName || null,
          isHuflit: Boolean(session.isHuflit),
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
      let currentRole = 'guest';
      let currentFullName = null;
      let currentStudentId = null;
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
              currentRole = resolveSessionRole(session);
              currentFullName = session.fullName || null;
              currentStudentId = session.studentId || null;
            }
            if (authenticated) {
              server.send(JSON.stringify({
                type: 'authenticated',
                userId: currentUserId,
                role: currentRole,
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
            if (currentRole === 'huflit') {
              huflitDirectoryStore.set(currentUserId, {
                userId: currentUserId,
                studentId: currentStudentId || currentUserId.replace(/^sv_/, ''),
                fullName: currentFullName || currentUserId,
                updatedAt: Date.now(),
              });
            }
            server.send(JSON.stringify({
              type: 'registered',
              userId: currentUserId,
              role: currentRole,
            }));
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
            const telemetry = {
              userId: currentUserId,
              lat, lng, speed, heading, battery,
              timestamp: Date.now(),
            };

            // Lưu vào store để Web Admin xem
            if (telemetry.userId) {
              telemetryStore.set(telemetry.userId, telemetry);
            }

            const payload = JSON.stringify({ type: 'friend_update', ...telemetry });

            // Định tuyến 1-1 hoặc Broadcast
            if (data.targetId !== undefined && data.targetId !== null) {
              if (!isUserId(data.targetId) || !clients.has(data.targetId)) return;
              clients.get(data.targetId).send(payload);
            } else {
              clients.forEach((ws, uid) => {
                if (uid !== currentUserId) {
                  try { ws.send(payload); } catch (_) {}
                }
              });
            }
          }

          if (data.type === 'chat' && currentUserId === data.userId) {
            const text = typeof data.text === 'string' ? data.text.trim().slice(0, 500) : '';
            if (!text) return;
            const payload = JSON.stringify({
              type: 'chat_message',
              fromUserId: currentUserId,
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
              try {
                targetWs.send(JSON.stringify({
                  type: 'nudge',
                  fromUserId: currentUserId,
                  displayName: currentFullName || (typeof data.displayName === 'string' ? data.displayName.slice(0, 80) : currentUserId),
                  role: currentRole,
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
