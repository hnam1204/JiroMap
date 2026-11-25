class AppConstants {
  // Tile server miễn phí vĩnh viễn (OpenFreeMap Positron - Style Bump)
  static const String mapStylePositron = 'https://tiles.openfreemap.org/styles/positron';

  // Tọa độ mặc định và Zoom chi tiết cao (Zoom 16.8x thấy rõ từng hẻm/khúc cua)
  static const double defaultLat = 10.776889;
  static const double defaultLng = 106.700806;
  static const double defaultZoom = 16.8; // Zoom sâu mức độ đường phố chi tiết

  // Cấu hình GPS
  static const int gpsDistanceFilterMeters = 2; // Cập nhật khi di chuyển 2m

  // Cấu hình mạng Cloudflare Edge Server chính thức
  static const String defaultServerUrl = 'wss://jiromap.coongviec.workers.dev';
  static const String defaultMyId = 'nam';
  static const String defaultFriendId = 'friend';
}
