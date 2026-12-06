class AppConstants {
  // 1. Google Maps Đường phố (Roadmap)
  static const String mapStyleGoogleRoadmap =
      'assets/styles/google_roadmap.json';

  // 2. Google Maps Vệ tinh Hybrid
  static const String mapStyleGoogleHybrid = 'assets/styles/google_hybrid.json';

  // Mặc định: Google Maps Đường phố chính hãng (100% tiếng Việt, ngõ ngách, số nhà)
  static const String defaultMapStyle = mapStyleGoogleRoadmap;

  // Tọa độ mặc định (Đức Hòa) & Zoom chi tiết 16.8x
  static const double defaultLat = 10.8872;
  static const double defaultLng = 106.4716;
  static const double defaultZoom = 16.8;

  // Cấu hình GPS
  static const int gpsDistanceFilterMeters = 5;

  // Cấu hình mạng Cloudflare Edge Server chính thức
  static const String defaultServerUrl = 'wss://jiromap.coongviec.workers.dev';
  static const String defaultMyId = 'nam';
  static const String defaultFriendId = 'friend';
  static Uri get sessionEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/session');
  }

  static Uri get locationPingEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/location/ping');
  }

  static Uri get friendsRegisterPhoneEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/friends/register-phone');
  }

  static Uri get friendsMatchEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/friends/match');
  }

  static Uri get friendsInviteEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/friends/invite');
  }

  static Uri get friendsAcceptInviteEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/friends/accept-invite');
  }

  static Uri get friendsListEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/friends/list');
  }

  static Uri get friendsRemoveEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/friends/remove');
  }

  static Uri get profileUpdateEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/profile/update');
  }

  static Uri get poiNearbyEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/poi/nearby');
  }

  static Uri get syncPushEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/sync/push');
  }

  static Uri get syncPullEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/sync/pull');
  }

  static Uri get profileViewEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/profile/view');
  }

  static Uri get friendsSuggestionsEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/friends/suggestions');
  }

  static Uri get friendsConnectSuggestionEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/friends/connect-suggestion');
  }

  static Uri get checkinsShareEndpoint {
    final uri = Uri.parse(defaultServerUrl);
    final scheme = uri.scheme == 'wss' ? 'https' : 'http';
    return uri.replace(scheme: scheme, path: '/api/checkins/share');
  }
}
