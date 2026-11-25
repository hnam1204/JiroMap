class AppConstants {
  // 1. Google Maps Đường phố Chính hãng (Chi tiết 100% từng ngõ hẻm, số nhà, tiếng Việt, 0đ vĩnh viễn)
  static const String mapStyleGoogleRoadmap = '''{
  "version": 8,
  "sources": {
    "google-tiles": {
      "type": "raster",
      "tiles": [
        "https://mt0.google.com/vt/lyrs=m&hl=vi&x={x}&y={y}&z={z}",
        "https://mt1.google.com/vt/lyrs=m&hl=vi&x={x}&y={y}&z={z}",
        "https://mt2.google.com/vt/lyrs=m&hl=vi&x={x}&y={y}&z={z}",
        "https://mt3.google.com/vt/lyrs=m&hl=vi&x={x}&y={y}&z={z}"
      ],
      "tileSize": 256
    }
  },
  "layers": [
    {
      "id": "google-tiles-layer",
      "type": "raster",
      "source": "google-tiles",
      "minzoom": 0,
      "maxzoom": 22
    }
  ]
}''';

  // 2. Google Maps Vệ tinh Hybrid (Ảnh chụp vệ tinh độ phân giải cao + Tên đường tiếng Việt)
  static const String mapStyleGoogleHybrid = '''{
  "version": 8,
  "sources": {
    "google-hybrid-tiles": {
      "type": "raster",
      "tiles": [
        "https://mt0.google.com/vt/lyrs=y&hl=vi&x={x}&y={y}&z={z}",
        "https://mt1.google.com/vt/lyrs=y&hl=vi&x={x}&y={y}&z={z}",
        "https://mt2.google.com/vt/lyrs=y&hl=vi&x={x}&y={y}&z={z}",
        "https://mt3.google.com/vt/lyrs=y&hl=vi&x={x}&y={y}&z={z}"
      ],
      "tileSize": 256
    }
  },
  "layers": [
    {
      "id": "google-hybrid-layer",
      "type": "raster",
      "source": "google-hybrid-tiles",
      "minzoom": 0,
      "maxzoom": 22
    }
  ]
}''';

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
