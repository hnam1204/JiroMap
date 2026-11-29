const clientManager = require('./client_manager');
const { ALLOW_INSECURE_LOCAL } = require('./config');
const { isValidUserId, normalizeTelemetry, parseMessage } = require('./protocol');
const { verifySession } = require('./session');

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
    if (currentContext.authenticated) return;
    const localAuth = ALLOW_INSECURE_LOCAL && data.token === 'test-token';
    const session = localAuth ? null : verifySession(data.token);
    if (session || localAuth) {
      currentContext.authenticated = true;
      currentContext.sessionUserId = session?.userId ?? null;
      ws.send(JSON.stringify({ type: 'authenticated' }));
    } else {
      ws.close(1008, 'Authentication required');
    }
    return;
  }

  if (!currentContext.authenticated || !isValidUserId(data.userId)) return;

  if (data.type === 'register') {
    if (currentContext.userId) return;
    if (currentContext.sessionUserId && data.userId !== currentContext.sessionUserId) return;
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
