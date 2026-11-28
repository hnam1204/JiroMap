class AppConstants {
  // 1. OpenFreeMap Liberty (Vector Map siêu nhanh, phong cách Zenly / Bump hiện đại)
  static const String mapStyleLiberty = 'https://tiles.openfreemap.org/styles/liberty';

  // 2. OpenFreeMap Positron (Tối giản phẳng)
  static const String mapStylePositron = 'https://tiles.openfreemap.org/styles/positron';

  // 3. Google Maps Đường phố
  static const String mapStyleGoogleRoadmap = 'assets/styles/google_roadmap.json';

  // 4. Google Maps Vệ tinh Hybrid
  static const String mapStyleGoogleHybrid = 'assets/styles/google_hybrid.json';

  // Mặc định: OpenFreeMap Positron (Tối giản phẳng phong cách Bump/Zenly, 100% không lỗi font)
  static const String defaultMapStyle = mapStylePositron;

  // Tọa độ mặc định (Đức Hòa) & Zoom chi tiết 16.8x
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
