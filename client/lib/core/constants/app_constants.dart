class AppConstants {
  // 1. Google Maps Đường phố Chính hãng (Asset path tương thích 100% iOS & Android)
  static const String mapStyleGoogleRoadmap = 'assets/styles/google_roadmap.json';

  // 2. Google Maps Vệ tinh Hybrid
  static const String mapStyleGoogleHybrid = 'assets/styles/google_hybrid.json';

  // 3. OpenFreeMap Positron (Tối giản phẳng phong cách Bump/Zenly)
  static const String mapStylePositron = 'https://tiles.openfreemap.org/styles/positron';

  // Mặc định: Google Maps Đường phố chính hãng (Chi tiết nhất Việt Nam)
  static const String defaultMapStyle = mapStyleGoogleRoadmap;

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
