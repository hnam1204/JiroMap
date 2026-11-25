class AppConstants {
  // Tile server miễn phí vĩnh viễn (OpenFreeMap Positron - Style Bump)
  static const String mapStylePositron = 'https://tiles.openfreemap.org/styles/positron';

  // Tọa độ mặc định (Đức Hòa - khu vực thực tế của bạn) & Zoom chi tiết 16.8x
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
