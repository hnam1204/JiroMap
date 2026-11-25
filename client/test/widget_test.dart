import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:client/ui/widgets/speedometer_hud.dart';
import 'package:client/ui/widgets/connection_badge.dart';
import 'package:client/ui/widgets/friend_status_card.dart';
import 'package:client/models/telemetry_data.dart';

void main() {
  group('Kiểm thử Giao diện Widget Độc lập', () {
    testWidgets('SpeedometerHud hiển thị ĐỨNG YÊN khi tốc độ < 15 km/h', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: SpeedometerHud(speedKmh: 5.0)),
        ),
      );

      expect(find.text('ĐỨNG YÊN'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('km/h'), findsOneWidget);
    });

    testWidgets('SpeedometerHud hiển thị ĐANG LÁI XE khi tốc độ >= 15 km/h', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: SpeedometerHud(speedKmh: 42.0)),
        ),
      );

      expect(find.text('ĐANG LÁI XE'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      expect(find.text('km/h'), findsOneWidget);
    });

    testWidgets('ConnectionBadge hiển thị đúng trạng thái kết nối', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: ConnectionBadge(isConnected: true, userId: 'nam')),
        ),
      );
      expect(find.text('Online (nam)'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: ConnectionBadge(isConnected: false, userId: 'nam')),
        ),
      );
      expect(find.text('Mất kết nối'), findsOneWidget);
    });

    testWidgets('FriendStatusCard hiển thị đúng thông tin bạn bè và vận tốc', (WidgetTester tester) async {
      final friendData = TelemetryData(
        userId: 'huy_hoang',
        lat: 10.77,
        lng: 106.70,
        speed: 38.0,
        heading: 180.0,
        timestamp: 12345,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FriendStatusCard(data: friendData, onTap: () {}),
          ),
        ),
      );

      expect(find.text('huy_hoang'), findsOneWidget);
      expect(find.text('⚡ 38 km/h'), findsOneWidget);
    });
  });
}
