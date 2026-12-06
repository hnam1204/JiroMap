import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../models/telemetry_data.dart';

class NearbyPoiItem {
  final String name;
  final String category;
  final int distanceMeters;
  final String subtitle;

  const NearbyPoiItem({
    required this.name,
    required this.category,
    required this.distanceMeters,
    required this.subtitle,
  });

  factory NearbyPoiItem.fromJson(Map<String, dynamic> json) {
    return NearbyPoiItem(
      name: json['name']?.toString() ?? '',
      category: json['category']?.toString() ?? 'spot',
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      subtitle: json['subtitle']?.toString() ?? 'Gần bạn',
    );
  }
}

class HangoutSession {
  final String friendId;
  final String friendName;
  final int avatarColor;
  final DateTime startedAt;
  final double lat;
  final double lng;
  final double distanceMeters;

  const HangoutSession({
    required this.friendId,
    required this.friendName,
    required this.avatarColor,
    required this.startedAt,
    required this.lat,
    required this.lng,
    required this.distanceMeters,
  });

  Duration get duration => DateTime.now().difference(startedAt);
}

class SavedPlaceCheckin {
  final String id;
  final String placeName;
  final String category;
  final String? withFriendName;
  final double lat;
  final double lng;
  final int durationMinutes;
  final DateTime createdAt;

  const SavedPlaceCheckin({
    required this.id,
    required this.placeName,
    required this.category,
    this.withFriendName,
    required this.lat,
    required this.lng,
    required this.durationMinutes,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'placeName': placeName,
        'category': category,
        'withFriendName': withFriendName,
        'lat': lat,
        'lng': lng,
        'durationMinutes': durationMinutes,
        'createdAt': createdAt.millisecondsSinceEpoch,
      };

  factory SavedPlaceCheckin.fromJson(Map<String, dynamic> json) {
    return SavedPlaceCheckin(
      id: json['id']?.toString() ?? '',
      placeName: json['placeName']?.toString() ?? 'Địa điểm đã ghim',
      category: json['category']?.toString() ?? 'spot',
      withFriendName: json['withFriendName']?.toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (json['createdAt'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}

class HangoutCheckinService {
  static const _prefsKey = 'jiromap.place_checkins.v1';
  static const double enterRadiusMeters = 100.0;
  static const double exitRadiusMeters = 160.0;

  final Map<String, DateTime> _firstCloseAt = {};
  final List<SavedPlaceCheckin> _savedCheckins = [];
  HangoutSession? _activeHangout;
  bool _loaded = false;

  HangoutSession? get activeHangout => _activeHangout;
  List<SavedPlaceCheckin> get savedCheckins =>
      List<SavedPlaceCheckin>.unmodifiable(_savedCheckins);

  Future<void> initialize() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw);
        if (list is List) {
          for (final item in list) {
            if (item is Map<String, dynamic>) {
              _savedCheckins.add(SavedPlaceCheckin.fromJson(item));
            }
          }
        }
      }
    } catch (_) {}
    _loaded = true;
  }

  HangoutSession? evaluateProximity({
    required double myLat,
    required double myLng,
    required Map<String, TelemetryData> friendsTelemetry,
  }) {
    HangoutSession? closest;

    for (final friend in friendsTelemetry.values) {
      final dist = Geolocator.distanceBetween(
        myLat,
        myLng,
        friend.lat,
        friend.lng,
      );
      final wasClose = _firstCloseAt.containsKey(friend.userId);
      final threshold = wasClose ? exitRadiusMeters : enterRadiusMeters;

      if (dist <= threshold) {
        final started = _firstCloseAt.putIfAbsent(
          friend.userId,
          () => DateTime.now(),
        );
        final candidate = HangoutSession(
          friendId: friend.userId,
          friendName: friend.displayLabel,
          avatarColor: friend.avatarColor,
          startedAt: started,
          lat: myLat,
          lng: myLng,
          distanceMeters: dist,
        );
        if (closest == null || dist < closest.distanceMeters) {
          closest = candidate;
        }
      } else {
        _firstCloseAt.remove(friend.userId);
      }
    }

    // Prune friends who are no longer active in telemetry.
    _firstCloseAt.removeWhere((id, _) => !friendsTelemetry.containsKey(id));
    _activeHangout = closest;
    return closest;
  }

  Future<SavedPlaceCheckin> saveCheckin({
    required String placeName,
    required String category,
    required double lat,
    required double lng,
    String? withFriendName,
    int durationMinutes = 0,
  }) async {
    final cleanName =
        placeName.trim().isNotEmpty ? placeName.trim() : 'Địa điểm đã ghim';
    final entry = SavedPlaceCheckin(
      id: 'chk_${DateTime.now().millisecondsSinceEpoch}',
      placeName: cleanName,
      category: category,
      withFriendName: withFriendName,
      lat: lat,
      lng: lng,
      durationMinutes: durationMinutes,
      createdAt: DateTime.now(),
    );
    _savedCheckins.insert(0, entry);
    if (_savedCheckins.length > 60) {
      _savedCheckins.removeRange(60, _savedCheckins.length);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode(_savedCheckins.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
    return entry;
  }

  Future<bool> shareCheckinWithFriend({
    required String token,
    required String withFriendId,
    required SavedPlaceCheckin checkin,
  }) async {
    try {
      final res = await http
          .post(
            AppConstants.checkinsShareEndpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'token': token,
              'withFriendId': withFriendId,
              'checkin': checkin.toJson(),
            }),
          )
          .timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<List<NearbyPoiItem>> fetchNearbyPois({
    required String token,
    required double lat,
    required double lng,
  }) async {
    try {
      final res = await http
          .post(
            AppConstants.poiNearbyEndpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'token': token, 'lat': lat, 'lng': lng}),
          )
          .timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return const [];
      final decoded =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      return (decoded['pois'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(NearbyPoiItem.fromJson)
          .where((p) => p.name.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> mergeRemoteCheckins(List<dynamic> rawList) async {
    final existingIds = _savedCheckins.map((e) => e.id).toSet();
    var changed = false;
    for (final raw in rawList) {
      if (raw is Map<String, dynamic>) {
        final item = SavedPlaceCheckin.fromJson(raw);
        if (item.id.isNotEmpty && existingIds.add(item.id)) {
          _savedCheckins.add(item);
          changed = true;
        }
      }
    }
    if (changed) {
      _savedCheckins.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (_savedCheckins.length > 60) {
        _savedCheckins.removeRange(60, _savedCheckins.length);
      }
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _prefsKey,
          jsonEncode(_savedCheckins.map((e) => e.toJson()).toList()),
        );
      } catch (_) {}
    }
  }

  Future<bool> pushCloudSync({
    required String token,
    required List<String> scratchCells,
  }) async {
    try {
      final res = await http
          .post(
            AppConstants.syncPushEndpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'token': token,
              'scratchCells': scratchCells,
              'checkins': _savedCheckins.map((e) => e.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<({List<String> scratchCells, List<dynamic> checkins})?>
      pullCloudSync({required String token}) async {
    try {
      final res = await http
          .post(
            AppConstants.syncPullEndpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'token': token}),
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final data =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final cells = (data['scratchCells'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList();
      final checkins = data['checkins'] as List<dynamic>? ?? const [];
      return (scratchCells: cells, checkins: checkins);
    } catch (_) {
      return null;
    }
  }
}
