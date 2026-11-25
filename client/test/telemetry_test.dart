import 'package:flutter_test/flutter_test.dart';
import 'package:client/core/utils/formatters.dart';
import 'package:client/models/telemetry_data.dart';
import 'package:client/models/connection_config.dart';

void main() {
  group('1. Kiểm thử Core Formatters & Động học', () {
    test('Quy đổi m/s sang km/h chuẩn xác', () {
      expect(Formatters.toKmh(0.0), 0.0);
      expect(Formatters.toKmh(-1.5), 0.0); // GPS lỗi âm phải về 0
      expect(Formatters.toKmh(10.0), 36.0); // 10 m/s = 36 km/h
      expect(Formatters.toKmh(27.777778).round(), 100); // 100 km/h
    });

    test('Định dạng chuỗi text hiển thị km/h', () {
      expect(Formatters.formatSpeed(45.8), '45 km/h');
      expect(Formatters.formatSpeed(0.0), '0 km/h');
      expect(Formatters.formatSpeed(120.4), '120 km/h');
    });
  });

  group('2. Kiểm thử Mô hình Dữ liệu (Telemetry Model)', () {
    test('Parse JSON đầy đủ trường hợp lệ', () {
      final json = {
        'userId': 'tuan',
        'lat': 10.8231,
        'lng': 106.6297,
        'speed': 52.3,
        'heading': 90.0,
        'battery': 85,
        'timestamp': 1732516000000,
      };

      final data = TelemetryData.fromJson(json);
      expect(data.userId, 'tuan');
      expect(data.lat, 10.8231);
      expect(data.lng, 106.6297);
      expect(data.speed, 52.3);
      expect(data.heading, 90.0);
      expect(data.battery, 85);
    });

    test('Khả năng kháng lỗi khi JSON thiếu trường (Resilience)', () {
      final badJson = <String, dynamic>{
        'userId': null,
        'lat': null,
      };

      final data = TelemetryData.fromJson(badJson);
      expect(data.userId, '');
      expect(data.lat, 0.0);
      expect(data.lng, 0.0);
      expect(data.speed, 0.0);
      expect(data.battery, 100);
    });

    test('Tuần tự hóa toJson có và không có targetId', () {
      final data = TelemetryData(
        userId: 'nam',
        lat: 10.77,
        lng: 106.70,
        speed: 30.0,
        heading: 0.0,
        timestamp: 123456,
      );

      final jsonBroadCast = data.toJson();
      expect(jsonBroadCast.containsKey('targetId'), isFalse);

      final jsonDirect = data.toJson(targetId: 'friend_1');
      expect(jsonDirect['targetId'], 'friend_1');
    });
  });

  group('3. Kiểm thử Cấu hình Kết nối', () {
    test('Khởi tạo và cập nhật cấu hình', () {
      final config = ConnectionConfig(
        myId: 'userA',
        friendId: 'userB',
        serverUrl: 'wss://jiromap.pages.dev',
      );

      expect(config.myId, 'userA');
      expect(config.friendId, 'userB');
      expect(config.serverUrl, 'wss://jiromap.pages.dev');
    });
  });
}
