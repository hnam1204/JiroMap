import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:client/models/telemetry_data.dart';
import 'package:client/models/user_profile.dart';
import 'package:client/ui/widgets/connection_badge.dart';
import 'package:client/ui/widgets/friend_status_card.dart';
import 'package:client/ui/widgets/jiro_bottom_actions.dart';
import 'package:client/ui/widgets/jiro_floating_actions.dart';
import 'package:client/ui/widgets/jiro_icons.dart';
import 'package:client/ui/widgets/jiro_top_bar.dart';
import 'package:client/ui/widgets/tactile_motion.dart';

void main() {
  group('Kiểm thử Giao diện Widget Độc lập', () {
    testWidgets('ConnectionBadge hiển thị đúng trạng thái kết nối',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home:
              Scaffold(body: ConnectionBadge(isConnected: true, userId: 'nam')),
        ),
      );
      expect(find.text('Online (nam)'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
              body: ConnectionBadge(isConnected: false, userId: 'nam')),
        ),
      );
      expect(find.text('Mất kết nối'), findsOneWidget);
    });

    testWidgets('FriendStatusCard hiển thị vận tốc và nút Huých',
        (WidgetTester tester) async {
      final friendData = TelemetryData(
        userId: 'huy_hoang',
        lat: 10.77,
        lng: 106.70,
        speed: 38.0,
        heading: 180.0,
        timestamp: 12345,
      );
      var nudged = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FriendStatusCard(
              data: friendData,
              onTap: () {},
              onNudge: () => nudged = true,
            ),
          ),
        ),
      );

      expect(find.text('huy_hoang'), findsOneWidget);
      expect(find.text('38 km/h'), findsOneWidget);
      expect(find.text('Huých'), findsOneWidget);

      await tester.tap(find.text('Huých'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(nudged, isTrue);
    });

    testWidgets('JiroTopBar hiển thị gọn không cần login hay role',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: JiroTopBar(
              userId: 'u_abc123',
              isOnline: true,
              onNotifications: () {},
              onProfile: () {},
            ),
          ),
        ),
      );
      expect(find.text('JIRO MAP'), findsOneWidget);
      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
      expect(find.byIcon(Icons.school_outlined), findsNothing);
      expect(find.byIcon(Icons.school_rounded), findsNothing);
      expect(find.text('KHÁCH'), findsNothing);
      expect(find.text('U_'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: JiroTopBar(
              userId: 'u_abc123',
              profile: const UserProfile(nickname: 'Hải Nam', avatarColor: 2),
              isOnline: true,
              onNotifications: () {},
              onProfile: () {},
            ),
          ),
        ),
      );
      expect(find.text('HN'), findsOneWidget);
    });

    testWidgets('JiroBottomActions và Tool Rail + La bàn hoạt động đúng',
        (WidgetTester tester) async {
      var resetCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                JiroFloatingActions(
                  onSearch: () {},
                  onRecenter: () {},
                  cameraBearingDeg: 45,
                  onResetNorth: () => resetCalled = true,
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: JiroBottomActions(
                    onPlaces: () {},
                    onChat: () {},
                    onFriends: () {},
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Khám phá'), findsOneWidget);
      expect(find.text('Trò chuyện'), findsOneWidget);
      expect(find.text('Bạn bè'), findsOneWidget);
      expect(find.byType(JiroMapFoldIcon), findsOneWidget);
      expect(find.byType(JiroChatDuoIcon), findsOneWidget);
      expect(find.byType(JiroBeaconGroupIcon), findsOneWidget);
      expect(find.byType(JiroLocateRadarIcon), findsOneWidget);
      expect(find.byType(JiroCompassNeedleIcon), findsOneWidget);

      await tester.tap(find.byType(JiroCompassNeedleIcon));
      await tester.pump(const Duration(milliseconds: 120));
      expect(resetCalled, isTrue);
    });

    testWidgets('ShakeContainer và NudgeShockwaveOverlay chạy sạch',
        (WidgetTester tester) async {
      final shakeCtrl = ShakeController();
      final shockCtrl = ShockwaveController();
      addTearDown(() {
        shakeCtrl.dispose();
        shockCtrl.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                ShakeContainer(
                  controller: shakeCtrl,
                  child: const Text('Card'),
                ),
                Positioned.fill(
                  child: NudgeShockwaveOverlay(controller: shockCtrl),
                ),
              ],
            ),
          ),
        ),
      );

      shakeCtrl.shake();
      shockCtrl.pulse();
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('Card'), findsOneWidget);
      await tester.pumpAndSettle();
    });
  });
}
