const http = require('http');
const { WebSocketServer } = require('ws');
const { PORT } = require('./src/config');
const { createSession } = require('./src/session');
const clientManager = require('./src/client_manager');
const { handleSocketMessage } = require('./src/socket_handler');
const { setupHeartbeat } = require('./src/heartbeat');

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
};

const httpServer = http.createServer((req, res) => {
  if (req.method === 'OPTIONS') {
    res.writeHead(204, corsHeaders);
    return res.end();
  }
  if (req.method === 'POST' && req.url === '/api/session') {
    try {
      const session = createSession();
      res.writeHead(200, { ...corsHeaders, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
      return res.end(JSON.stringify(session));
    } catch (_) {
      res.writeHead(503, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
      return res.end(JSON.stringify({ error: 'Session service unavailable' }));
    }
  }
  res.writeHead(404);
  res.end();
});

const wss = new WebSocketServer({ server: httpServer, maxPayload: 16 * 1024 });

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

httpServer.listen(PORT);

console.log(`>>> Jiro Map WebSocket Server running at port ${PORT}`);
