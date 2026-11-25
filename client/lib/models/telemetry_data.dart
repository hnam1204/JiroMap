class TelemetryData {
  final String userId;
  final double lat;
  final double lng;
  final double speed;
  final double heading;
  final int battery;
  final int timestamp;

  TelemetryData({
    required this.userId,
    required this.lat,
    required this.lng,
    required this.speed,
    required this.heading,
    this.battery = 100,
    required this.timestamp,
  });

  factory TelemetryData.fromJson(Map<String, dynamic> json) {
    return TelemetryData(
      userId: json['userId']?.toString() ?? '',
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      speed: (json['speed'] as num?)?.toDouble() ?? 0.0,
      heading: (json['heading'] as num?)?.toDouble() ?? 0.0,
      battery: (json['battery'] as num?)?.toInt() ?? 100,
      timestamp: (json['timestamp'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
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
