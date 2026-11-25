// Cloudflare Edge WebSocket Handler cho JiroMap
const clients = new Map();

export default {
  async fetch(request, env, ctx) {
    const upgradeHeader = request.headers.get('Upgrade');

    // Nếu không phải WebSocket: Trả về trang kiểm tra trạng thái HTTP
    if (!upgradeHeader || upgradeHeader.toLowerCase() !== 'websocket') {
      return new Response(JSON.stringify({
        status: 'online',
        service: 'JiroMap WebSocket Server',
        provider: 'Cloudflare Edge',
        timestamp: Date.now(),
        active_connections: clients.size,
      }), {
        headers: { 'Content-Type': 'application/json' },
      });
    }

    // Khởi tạo cặp WebSocket trên Edge
    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);

    server.accept();
    let currentUserId = null;

    server.addEventListener('message', (event) => {
      try {
        const data = JSON.parse(event.data);

        // 1. Đăng ký danh tính
        if (data.type === 'register' && data.userId) {
          currentUserId = data.userId;
          clients.set(currentUserId, server);
          server.send(JSON.stringify({ type: 'registered', userId: currentUserId }));
          return;
        }

        // 2. Chuyển tiếp tọa độ và tốc độ xe chạy
        if (data.type === 'location') {
          const payload = JSON.stringify({
            type: 'friend_update',
            userId: currentUserId || data.userId,
            lat: data.lat,
            lng: data.lng,
            speed: data.speed || 0.0,
            heading: data.heading || 0.0,
            battery: data.battery || 100,
            timestamp: Date.now(),
          });

          // Gửi trực tiếp cho bạn bè nếu có chỉ định targetId
          if (data.targetId && clients.has(data.targetId)) {
            const target = clients.get(data.targetId);
            target.send(payload);
          } else {
            // Mặc định phát sóng cho tất cả kết nối khác
            clients.forEach((ws, uid) => {
              if (uid !== currentUserId) {
                try { ws.send(payload); } catch (_) {}
              }
            });
          }
        }
      } catch (err) {
        console.error('Lỗi packet:', err.message);
      }
    });

    server.addEventListener('close', () => {
      if (currentUserId) clients.delete(currentUserId);
    });

    server.addEventListener('error', () => {
      if (currentUserId) clients.delete(currentUserId);
    });

    return new Response(null, {
      status: 101,
      webSocket: client,
    });
  },
};
