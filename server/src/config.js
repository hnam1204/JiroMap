module.exports = {
  PORT: process.env.PORT || 8080,
  HEARTBEAT_INTERVAL_MS: 30000, // 30s kiểm tra kết nối 1 lần
  ACCESS_TOKEN: process.env.JIROMAP_ACCESS_TOKEN || '',
  ALLOW_INSECURE_LOCAL: process.env.JIROMAP_ALLOW_INSECURE_LOCAL === 'true',
};
