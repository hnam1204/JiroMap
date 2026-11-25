const { WebSocketServer } = require('ws');

const PORT = process.env.PORT || 8080;
const wss = new WebSocketServer({ port: PORT });

// Lưu map client: userId -> socket instance
const clients = new Map();

wss.on('connection', (ws) => {
  let registeredUserId = null;

  // Giữ kết nối (Heartbeat)
  ws.isAlive = true;
  ws.on('pong', () => { ws.isAlive = true; });

  ws.on('message', (message) => {
    try {
      const data = JSON.parse(message);

      // 1. Đăng ký nhận diện người dùng: { type: 'register', userId: 'user1' }
      if (data.type === 'register' && data.userId) {
        registeredUserId = data.userId;
        clients.set(registeredUserId, ws);
        console.log(`[+] User online: ${registeredUserId} | Tổng online: ${clients.size}`);
        
        // Báo cho client đăng ký thành công
        ws.send(JSON.stringify({ type: 'registered', userId: registeredUserId }));
        return;
      }

      // 2. Cập nhật tọa độ + vận tốc: 
      // Payload: { type: 'location', lat: 10.77, lng: 106.70, speed: 45.2, heading: 180, targetId: 'user2' }
      if (data.type === 'location') {
        const payload = JSON.stringify({
          type: 'friend_update',
          userId: registeredUserId || data.userId,
          lat: data.lat,
          lng: data.lng,
          speed: data.speed || 0.0,
          heading: data.heading || 0.0,
          battery: data.battery || 100,
          timestamp: Date.now()
        });

        // Nếu có chỉ định targetId (1-1)
        if (data.targetId && clients.has(data.targetId)) {
          const target = clients.get(data.targetId);
          if (target.readyState === 1) target.send(payload);
        } else {
          // Mặc định broadcast cho toàn bộ bạn bè khác đang kết nối
          clients.forEach((clientWs, uid) => {
            if (uid !== registeredUserId && clientWs.readyState === 1) {
              clientWs.send(payload);
            }
          });
        }
      }
    } catch (err) {
      console.error('[-] Lỗi xử lý frame:', err.message);
    }
  });

  ws.on('close', () => {
    if (registeredUserId) {
      clients.delete(registeredUserId);
      console.log(`[-] User offline: ${registeredUserId} | Còn lại: ${clients.size}`);
    }
  });

  ws.on('error', (err) => {
    console.error(`[!] Socket error (${registeredUserId}):`, err.message);
  });
});

// Định kỳ dọn các socket đứt kết nối ngầm (30s)
const interval = setInterval(() => {
  wss.clients.forEach((ws) => {
    if (ws.isAlive === false) return ws.terminate();
    ws.isAlive = false;
    ws.ping();
  });
}, 30000);

wss.on('close', () => clearInterval(interval));

console.log(`>>> Tracker WebSocket Server is listening on port ${PORT}`);
