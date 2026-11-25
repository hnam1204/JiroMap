const clientManager = require('./client_manager');

function handleSocketMessage(ws, message, currentContext) {
  try {
    const data = JSON.parse(message);

    // 1. Đăng ký danh tính
    if (data.type === 'register' && data.userId) {
      currentContext.userId = data.userId;
      clientManager.register(data.userId, ws);
      ws.send(JSON.stringify({ type: 'registered', userId: data.userId }));
      return;
    }

    // 2. Chuyển tiếp tọa độ và tốc độ xe chạy
    if (data.type === 'location') {
      const payload = {
        type: 'friend_update',
        userId: currentContext.userId || data.userId,
        lat: data.lat,
        lng: data.lng,
        speed: data.speed || 0.0,
        heading: data.heading || 0.0,
        battery: data.battery || 100,
        timestamp: Date.now(),
        clientSendTime: data.clientSendTime || null,
      };

      if (data.targetId) {
        // Gửi đích danh 1-1
        clientManager.sendTo(data.targetId, payload);
      } else {
        // Broadcast cho tất cả bạn bè
        clientManager.broadcast(currentContext.userId, payload);
      }
    }
  } catch (err) {
    console.error('[-] Lỗi xử lý message:', err.message);
  }
}

module.exports = { handleSocketMessage };
