import 'dart:convert';
import 'dart:math' as math;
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
  final int visitCount;
  final bool isAutoCaptured;
  final DateTime createdAt;
  final DateTime lastVisitedAt;

  const SavedPlaceCheckin({
    required this.id,
    required this.placeName,
    required this.category,
    this.withFriendName,
    required this.lat,
    required this.lng,
    required this.durationMinutes,
    this.visitCount = 1,
    this.isAutoCaptured = false,
    required this.createdAt,
    DateTime? lastVisitedAt,
  }) : lastVisitedAt = lastVisitedAt ?? createdAt;

  SavedPlaceCheckin copyWith({
    String? placeName,
    String? category,
    String? withFriendName,
    double? lat,
    double? lng,
    int? durationMinutes,
    int? visitCount,
    bool? isAutoCaptured,
    DateTime? lastVisitedAt,
  }) {
    return SavedPlaceCheckin(
      id: id,
      placeName: placeName ?? this.placeName,
      category: category ?? this.category,
      withFriendName: withFriendName ?? this.withFriendName,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      visitCount: visitCount ?? this.visitCount,
      isAutoCaptured: isAutoCaptured ?? this.isAutoCaptured,
      createdAt: createdAt,
      lastVisitedAt: lastVisitedAt ?? this.lastVisitedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'placeName': placeName,
        'category': category,
        'withFriendName': withFriendName,
        'lat': lat,
        'lng': lng,
        'durationMinutes': durationMinutes,
        'visitCount': visitCount,
        'isAutoCaptured': isAutoCaptured,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'lastVisitedAt': lastVisitedAt.millisecondsSinceEpoch,
      };

  factory SavedPlaceCheckin.fromJson(Map<String, dynamic> json) {
    final created = DateTime.fromMillisecondsSinceEpoch(
      (json['createdAt'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
    );
    final lastVisited = DateTime.fromMillisecondsSinceEpoch(
      (json['lastVisitedAt'] as num?)?.toInt() ??
          created.millisecondsSinceEpoch,
    );
    return SavedPlaceCheckin(
      id: json['id']?.toString() ?? '',
      placeName: json['placeName']?.toString() ?? 'Địa điểm đã ghim',
      category: json['category']?.toString() ?? 'spot',
      withFriendName: json['withFriendName']?.toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
      visitCount: math.max(1, (json['visitCount'] as num?)?.toInt() ?? 1),
      isAutoCaptured: json['isAutoCaptured'] == true,
      createdAt: created,
      lastVisitedAt: lastVisited,
    );
  }
}

class AutoStopDetection {
  final double lat;
  final double lng;
  final int durationMinutes;
  final bool isDurationUpdate;

  const AutoStopDetection({
    required this.lat,
    required this.lng,
    required this.durationMinutes,
    required this.isDurationUpdate,
  });
}

class HangoutCheckinService {
  static const _prefsKey = 'jiromap.place_checkins.v1';
  static const double enterRadiusMeters = 100.0;
  static const double exitRadiusMeters = 160.0;
  static const double stopRadiusMeters = 35.0;
  static const Duration stopCaptureThreshold = Duration(minutes: 3);
  static const double mergePlaceRadiusMeters = 60.0;
  static const Duration mergeVisitCooldown = Duration(minutes: 30);
  static const int maxPersistedPlaces = 120;

  final Map<String, DateTime> _firstCloseAt = {};
  final List<SavedPlaceCheckin> _savedCheckins = [];
  HangoutSession? _activeHangout;
  bool _loaded = false;

  double? _stopAnchorLat;
  double? _stopAnchorLng;
  DateTime? _stopAnchorAt;
  DateTime? _lastCapturedAt;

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

  AutoStopDetection? evaluateAutoStop({
    required double lat,
    required double lng,
    required double speedKmh,
    DateTime? now,
  }) {
    if (!lat.isFinite || !lng.isFinite) return null;
    final ts = now ?? DateTime.now();
    if (speedKmh >= 4.0) {
      _stopAnchorLat = null;
      _stopAnchorLng = null;
      _stopAnchorAt = null;
      _lastCapturedAt = null;
      return null;
    }

    final anchorLat = _stopAnchorLat;
    final anchorLng = _stopAnchorLng;
    if (anchorLat == null || anchorLng == null || _stopAnchorAt == null) {
      _stopAnchorLat = lat;
      _stopAnchorLng = lng;
      _stopAnchorAt = ts;
      _lastCapturedAt = null;
      return null;
    }

    final moved = Geolocator.distanceBetween(anchorLat, anchorLng, lat, lng);
    if (moved >= stopRadiusMeters) {
      _stopAnchorLat = lat;
      _stopAnchorLng = lng;
      _stopAnchorAt = ts;
      _lastCapturedAt = null;
      return null;
    }

    final dwell = ts.difference(_stopAnchorAt!);
    if (dwell < stopCaptureThreshold) return null;

    if (_lastCapturedAt == null) {
      _lastCapturedAt = ts;
      return AutoStopDetection(
        lat: anchorLat,
        lng: anchorLng,
        durationMinutes: math.max(3, dwell.inMinutes),
        isDurationUpdate: false,
      );
    }

    if (ts.difference(_lastCapturedAt!) >= const Duration(minutes: 5)) {
      _lastCapturedAt = ts;
      return AutoStopDetection(
        lat: anchorLat,
        lng: anchorLng,
        durationMinutes: dwell.inMinutes,
        isDurationUpdate: true,
      );
    }
    return null;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode(_savedCheckins.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<SavedPlaceCheckin> saveCheckin({
    required String placeName,
    required String category,
    required double lat,
    required double lng,
    String? withFriendName,
    int durationMinutes = 0,
    bool isAutoCaptured = false,
    DateTime? visitedAt,
  }) async {
    final ts = visitedAt ?? DateTime.now();
    final cleanName =
        placeName.trim().isNotEmpty ? placeName.trim() : 'Địa điểm đã ghim';

    final nearbyIdx = _savedCheckins.indexWhere((item) =>
        Geolocator.distanceBetween(item.lat, item.lng, lat, lng) <=
        mergePlaceRadiusMeters);

    SavedPlaceCheckin entry;
    if (nearbyIdx >= 0) {
      final prev = _savedCheckins[nearbyIdx];
      final sameSession =
          ts.difference(prev.lastVisitedAt).abs() <= mergeVisitCooldown;
      final shouldReplaceName = !isAutoCaptured ||
          prev.placeName.startsWith('Điểm dừng');
      entry = prev.copyWith(
        placeName: shouldReplaceName ? cleanName : prev.placeName,
        category: shouldReplaceName && category != 'spot'
            ? category
            : prev.category,
        withFriendName: withFriendName ?? prev.withFriendName,
        lat: !isAutoCaptured ? lat : prev.lat,
        lng: !isAutoCaptured ? lng : prev.lng,
        durationMinutes: sameSession
            ? math.max(prev.durationMinutes, durationMinutes)
            : prev.durationMinutes + durationMinutes,
        visitCount: sameSession ? prev.visitCount : prev.visitCount + 1,
        isAutoCaptured: prev.isAutoCaptured && isAutoCaptured,
        lastVisitedAt: ts,
      );
      _savedCheckins.removeAt(nearbyIdx);
      _savedCheckins.insert(0, entry);
    } else {
      entry = SavedPlaceCheckin(
        id: 'chk_${ts.millisecondsSinceEpoch}',
        placeName: cleanName,
        category: category,
        withFriendName: withFriendName,
        lat: lat,
        lng: lng,
        durationMinutes: durationMinutes,
        visitCount: 1,
        isAutoCaptured: isAutoCaptured,
        createdAt: ts,
        lastVisitedAt: ts,
      );
      _savedCheckins.insert(0, entry);
      if (_savedCheckins.length > maxPersistedPlaces) {
        _savedCheckins.removeRange(maxPersistedPlaces, _savedCheckins.length);
      }
    }

    await _persist();
    return entry;
  }

  Future<bool> renamePlace(String id, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return false;
    final idx = _savedCheckins.indexWhere((e) => e.id == id);
    if (idx < 0) return false;
    _savedCheckins[idx] = _savedCheckins[idx].copyWith(placeName: trimmed);
    await _persist();
    return true;
  }

  Future<bool> deletePlace(String id) async {
    final idx = _savedCheckins.indexWhere((e) => e.id == id);
    if (idx < 0) return false;
    _savedCheckins.removeAt(idx);
    await _persist();
    return true;
  }

  Future<void> clearAll() async {
    _savedCheckins.clear();
    await _persist();
  }

  static Map<String, dynamic> buildVisitedPinsGeoJson(
      List<SavedPlaceCheckin> places) {
    final features = places.map((p) {
      final colorHex = switch (p.category) {
        'cafe' => '#F59E0B',
        'food' => '#F43F5E',
        'campus' => '#0284C7',
        'hangout' => '#8B5CF6',
        _ => '#10B981',
      };
      final label = p.visitCount > 1
          ? '${p.placeName} (${p.visitCount}×)'
          : p.placeName;
      return {
        'type': 'Feature',
        'geometry': {
          'type': 'Point',
          'coordinates': [p.lng, p.lat],
        },
        'properties': {
          'id': p.id,
          'label': label,
          'color': colorHex,
          'category': p.category,
        },
      };
    }).toList(growable: false);

    return {
      'type': 'FeatureCollection',
      'features': features,
    };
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
      _savedCheckins.sort((a, b) => b.lastVisitedAt.compareTo(a.lastVisitedAt));
      if (_savedCheckins.length > maxPersistedPlaces) {
        _savedCheckins.removeRange(maxPersistedPlaces, _savedCheckins.length);
      }
      await _persist();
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
