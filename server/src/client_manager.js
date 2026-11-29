// Quản lý danh sách kết nối client trong RAM
class ClientManager {
  constructor() {
    this.clients = new Map(); // userId -> ws instance
  }

  register(userId, ws) {
    this.clients.set(userId, ws);
    console.log(`[+] User online: ${userId} | Tổng: ${this.clients.size}`);
  }

  remove(userId, ws) {
    if (userId && this.clients.get(userId) === ws) {
      this.clients.delete(userId);
      console.log(`[-] User offline: ${userId} | Còn lại: ${this.clients.size}`);
    }
  }

  get(userId) {
    return this.clients.get(userId);
  }

  broadcast(senderId, payload) {
    const raw = typeof payload === 'string' ? payload : JSON.stringify(payload);
    this.clients.forEach((ws, uid) => {
      if (uid !== senderId && ws.readyState === 1) {
        ws.send(raw);
      }
    });
  }

  sendTo(targetId, payload) {
    const ws = this.get(targetId);
    if (ws && ws.readyState === 1) {
      const raw = typeof payload === 'string' ? payload : JSON.stringify(payload);
      ws.send(raw);
      return true;
    }
    return false;
  }
}

module.exports = new ClientManager();
