class TelemetryData {
  final String userId;
  final String? nickname;
  final int avatarColor;
  final String? statusText;
  final double lat;
  final double lng;
  final double speed;
  final double heading;
  final int battery;
  final int timestamp;

  TelemetryData({
    required this.userId,
    this.nickname,
    this.avatarColor = 0,
    this.statusText,
    required this.lat,
    required this.lng,
    required this.speed,
    required this.heading,
    this.battery = 100,
    required this.timestamp,
  });

  String get displayLabel {
    final clean = nickname?.trim() ?? '';
    return clean.isNotEmpty ? clean : userId;
  }

  TelemetryData copyWithProfile({
    String? nickname,
    int? avatarColor,
    String? statusText,
  }) {
    return TelemetryData(
      userId: userId,
      nickname: nickname,
      avatarColor: avatarColor ?? this.avatarColor,
      statusText: statusText,
      lat: lat,
      lng: lng,
      speed: speed,
      heading: heading,
      battery: battery,
      timestamp: timestamp,
    );
  }

  factory TelemetryData.fromJson(Map<String, dynamic> json) {
    final rawName = json['nickname']?.toString().trim();
    final rawStatus = json['statusText']?.toString().trim();
    return TelemetryData(
      userId: json['userId']?.toString() ?? '',
      nickname: (rawName != null && rawName.isNotEmpty) ? rawName : null,
      avatarColor: (json['avatarColor'] as num?)?.toInt() ?? 0,
      statusText:
          (rawStatus != null && rawStatus.isNotEmpty) ? rawStatus : null,
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      speed: (json['speed'] as num?)?.toDouble() ?? 0.0,
      heading: (json['heading'] as num?)?.toDouble() ?? 0.0,
      battery: (json['battery'] as num?)?.toInt() ?? 100,
      timestamp: (json['timestamp'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
    );
  }

  Map<String, dynamic> toJson({String? targetId}) {
    final map = <String, dynamic>{
      'type': 'location',
      'userId': userId,
      'lat': lat,
      'lng': lng,
      'speed': speed,
      'heading': heading,
      'battery': battery,
      'timestamp': timestamp,
    };
    if (targetId != null) {
      map['targetId'] = targetId;
    }
    return map;
  }
}
