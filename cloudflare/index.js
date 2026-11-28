// JiroMap Cloudflare Edge: Web Admin Dashboard + WebSocket Server + REST API
const clients = new Map();
const telemetryStore = new Map(); // Lưu telemetry mới nhất của các user

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    const upgradeHeader = request.headers.get('Upgrade');

    // ========================================================
    // 1. WEBSOCKET ROUTE: Dành cho Mobile App
    // ========================================================
    if (upgradeHeader && upgradeHeader.toLowerCase() === 'websocket') {
      const pair = new WebSocketPair();
      const [client, server] = Object.values(pair);

      server.accept();
      let currentUserId = null;

      server.addEventListener('message', (event) => {
        try {
          const data = JSON.parse(event.data);

          if (data.type === 'register' && data.userId) {
            currentUserId = data.userId;
            clients.set(currentUserId, server);
            server.send(JSON.stringify({ type: 'registered', userId: currentUserId }));
            return;
          }

          if (data.type === 'location') {
            const telemetry = {
              userId: currentUserId || data.userId,
              lat: data.lat,
              lng: data.lng,
              speed: data.speed || 0.0,
              heading: data.heading || 0.0,
              battery: data.battery || 100,
              timestamp: Date.now(),
            };

            // Lưu vào store để Web Admin xem
            if (telemetry.userId) {
              telemetryStore.set(telemetry.userId, telemetry);
            }

            const payload = JSON.stringify({ type: 'friend_update', ...telemetry });

            // Định tuyến 1-1 hoặc Broadcast
            if (data.targetId && clients.has(data.targetId)) {
              clients.get(data.targetId).send(payload);
            } else {
              clients.forEach((ws, uid) => {
                if (uid !== currentUserId) {
                  try { ws.send(payload); } catch (_) {}
                }
              });
            }
          }
        } catch (_) {}
      });

      server.addEventListener('close', () => {
        if (currentUserId) clients.delete(currentUserId);
      });

      return new Response(null, { status: 101, webSocket: client });
    }

    // ========================================================
    // 2. REST API ROUTE: Trả dữ liệu JSON cho Admin / App
    // ========================================================
    if (url.pathname === '/api/geo' || url.pathname === '/api/ip-geo') {
      const clientIp = request.headers.get('cf-connecting-ip') || '127.0.0.1';
      const lat = parseFloat(request.cf?.latitude) || 10.823;
      const lng = parseFloat(request.cf?.longitude) || 106.63;
      return new Response(JSON.stringify({
        status: 'success',
        ip: clientIp,
        latitude: lat,
        longitude: lng,
        city: request.cf?.city || 'Hồ Chí Minh',
        region: request.cf?.region || 'SG',
        country: request.cf?.country || 'VN',
      }), {
        headers: { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' },
      });
    }

    if (url.pathname === '/api/status') {
      return new Response(JSON.stringify({
        status: 'online',
        service: 'JiroMap Edge Server',
        colo: request.cf?.colo || 'EDGE',
        country: request.cf?.country || 'VN',
        activeSockets: clients.size,
        trackedUsers: telemetryStore.size,
        uptime: '99.99%',
      }), {
        headers: { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' },
      });
    }

    if (url.pathname === '/api/telemetry') {
      const list = Array.from(telemetryStore.values());
      return new Response(JSON.stringify(list), {
        headers: { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' },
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
  <title>JiroMap - Cloudflare Edge Admin</title>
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
            JiroMap Edge Admin
            <span class="text-xs px-2 py-0.5 rounded-full bg-emerald-500/10 text-emerald-400 border border-emerald-500/20">LIVE</span>
          </h1>
          <p class="text-xs text-slate-400">Cloudflare Worker: jiromap.coongviec.workers.dev</p>
        </div>
      </div>
      <div class="flex items-center gap-4 text-xs">
        <span class="text-slate-400">Node: <strong class="text-slate-200">${cfLocation}</strong></span>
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
        const res = await fetch('/api/telemetry');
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
                    \${u.userId}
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
