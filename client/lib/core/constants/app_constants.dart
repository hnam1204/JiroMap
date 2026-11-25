class AppConstants {
  // Tile server miễn phí vĩnh viễn (OpenFreeMap 0đ không giới hạn lượt tải)
  static const String mapStyleLiberty = 'https://tiles.openfreemap.org/styles/liberty'; // Chi tiết đường phố, ngõ hẻm, khối nhà như Google Maps
  static const String mapStyleBright = 'https://tiles.openfreemap.org/styles/bright';   // Tương phản cao, tên đường rực rỡ
  static const String mapStylePositron = 'https://tiles.openfreemap.org/styles/positron'; // Tối giản phẳng

  // Mặc định: Liberty (Đầy đủ chi tiết đường phố hiện đại)
  static const String defaultMapStyle = mapStyleLiberty;

  // Tọa độ mặc định (Đức Hòa - khu vực thực tế) & Zoom chi tiết 16.8x
  static const double defaultLat = 10.8872;
  static const double defaultLng = 106.4716;
  static const double defaultZoom = 16.8;

  // Cấu hình GPS
  static const int gpsDistanceFilterMeters = 2;

  // Cấu hình mạng Cloudflare Edge Server chính thức
  static const String defaultServerUrl = 'wss://jiromap.coongviec.workers.dev';
  static const String defaultMyId = 'nam';
  static const String defaultFriendId = 'friend';
}
