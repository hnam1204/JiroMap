module.exports = {
  PORT: process.env.PORT || 8080,
  HEARTBEAT_INTERVAL_MS: 30000, // 30s kiểm tra kết nối 1 lần
  SESSION_SECRET: process.env.JIROMAP_SESSION_SECRET || '',
  ALLOW_INSECURE_LOCAL: process.env.JIROMAP_ALLOW_INSECURE_LOCAL === 'true',
};
