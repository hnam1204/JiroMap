const MAX_MESSAGE_BYTES = 16 * 1024;
const USER_ID_PATTERN = /^[A-Za-z0-9_-]{1,64}$/;

function parseMessage(message) {
  const raw = Buffer.isBuffer(message) ? message : Buffer.from(String(message));
  if (raw.byteLength > MAX_MESSAGE_BYTES) return null;

  try {
    const data = JSON.parse(raw.toString('utf8'));
    return data && typeof data === 'object' && !Array.isArray(data) ? data : null;
  } catch (_) {
    return null;
  }
}

function isValidUserId(value) {
  return typeof value === 'string' && USER_ID_PATTERN.test(value);
}

function normalizeTelemetry(data, userId) {
  const lat = Number(data.lat);
  const lng = Number(data.lng);
  const speed = Number(data.speed ?? 0);
  const heading = Number(data.heading ?? 0);
  const battery = Number(data.battery ?? 100);

  if (!Number.isFinite(lat) || lat < -90 || lat > 90) return null;
  if (!Number.isFinite(lng) || lng < -180 || lng > 180) return null;
  if (!Number.isFinite(speed) || speed < 0 || speed > 500) return null;
  if (!Number.isFinite(heading) || heading < 0 || heading > 360) return null;
  if (!Number.isInteger(battery) || battery < 0 || battery > 100) return null;

  return {
    type: 'friend_update',
    userId,
    lat,
    lng,
    speed,
    heading,
    battery,
    timestamp: Date.now(),
    clientSendTime: Number.isFinite(Number(data.clientSendTime))
      ? Number(data.clientSendTime)
      : null,
  };
}

module.exports = {
  MAX_MESSAGE_BYTES,
  isValidUserId,
  normalizeTelemetry,
  parseMessage,
};
