const clientManager = require('./client_manager');
const { ACCESS_TOKEN, ALLOW_INSECURE_LOCAL } = require('./config');
const { isValidUserId, normalizeTelemetry, parseMessage } = require('./protocol');

function handleSocketMessage(ws, message, currentContext) {
  const now = Date.now();
  if (!currentContext.windowStartedAt || now - currentContext.windowStartedAt >= 10000) {
    currentContext.windowStartedAt = now;
    currentContext.messageCount = 0;
  }
  if (++currentContext.messageCount > 120) {
    ws.close(1008, 'Rate limit exceeded');
    return;
  }
  const data = parseMessage(message);
  if (!data) return;

  if (data.type === 'auth') {
    if ((ACCESS_TOKEN && data.token === ACCESS_TOKEN) || (!ACCESS_TOKEN && ALLOW_INSECURE_LOCAL)) {
      currentContext.authenticated = true;
      ws.send(JSON.stringify({ type: 'authenticated' }));
    } else {
      ws.close(1008, 'Authentication required');
    }
    return;
  }

  if (!currentContext.authenticated || !isValidUserId(data.userId)) return;

  if (data.type === 'register') {
    currentContext.userId = data.userId;
    clientManager.register(data.userId, ws);
    ws.send(JSON.stringify({ type: 'registered', userId: data.userId }));
    return;
  }

  if (data.type === 'location' && currentContext.userId === data.userId) {
    const payload = normalizeTelemetry(data, currentContext.userId);
    if (!payload) return;

    if (data.targetId !== undefined && data.targetId !== null) {
      if (!isValidUserId(data.targetId)) return;
      clientManager.sendTo(data.targetId, payload);
    } else {
      clientManager.broadcast(currentContext.userId, payload);
    }
  }
}

module.exports = { handleSocketMessage };
