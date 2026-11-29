const { WebSocketServer } = require('ws');
const { PORT } = require('./src/config');
const clientManager = require('./src/client_manager');
const { handleSocketMessage } = require('./src/socket_handler');
const { setupHeartbeat } = require('./src/heartbeat');

const wss = new WebSocketServer({ port: PORT, maxPayload: 16 * 1024 });

wss.on('connection', (ws) => {
  const context = { userId: null };

  ws.isAlive = true;
  ws.on('pong', () => { ws.isAlive = true; });

  ws.on('message', (msg) => handleSocketMessage(ws, msg, context));

  ws.on('close', () => {
    if (context.userId) clientManager.remove(context.userId, ws);
  });

  ws.on('error', (err) => {
    console.error(`[!] Socket error (${context.userId}):`, err.message);
  });
});

setupHeartbeat(wss);

console.log(`>>> Jiro Map WebSocket Server running at port ${PORT}`);
