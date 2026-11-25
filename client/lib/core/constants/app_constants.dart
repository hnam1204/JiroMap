class AppConstants {
  // Tile server miễn phí vĩnh viễn (OpenFreeMap Positron - Style Bump)
  static const String mapStylePositron = 'https://tiles.openfreemap.org/styles/positron';

  // Tọa độ mặc định (TP. Hồ Chí Minh)
  static const double defaultLat = 10.776889;
  static const double defaultLng = 106.700806;
  static const double defaultZoom = 14.0;

  // Cấu hình GPS
  static const int gpsDistanceFilterMeters = 2; // Cập nhật khi di chuyển 2m

  // Cấu hình mạng mặc định
  static const String defaultServerUrl = 'ws://10.0.2.2:8080';
  static const String defaultMyId = 'nam';
  static const String defaultFriendId = 'friend';
}
