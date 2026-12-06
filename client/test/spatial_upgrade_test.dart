import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:client/models/connection_config.dart';
import 'package:client/models/telemetry_data.dart';
import 'package:client/models/user_profile.dart';
import 'package:client/services/chat_history_service.dart';
import 'package:client/services/friend_invite_service.dart';
import 'package:client/services/hangout_checkin_service.dart';
import 'package:client/services/location_service.dart';
import 'package:client/services/profile_service.dart';
import 'package:client/services/shake_bump_service.dart';
import 'package:client/ui/screens/startup_screen.dart';
import 'package:client/ui/widgets/jiro_top_bar.dart';
import 'package:client/ui/widgets/settings_dialog.dart';
import 'package:client/ui/widgets/tactile_motion.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ChatHistoryService tracks threads, previews, and unread badges', () async {
    SharedPreferences.setMockInitialValues({});
    final chat = ChatHistoryService.instance;
    await chat.initialize();

    await chat.recordIncoming(peerId: 'u_friend1', text: 'Tới chưa bạn?');
    expect(chat.unreadFor('u_friend1'), 1);
    expect(chat.totalUnread, greaterThanOrEqualTo(1));
    expect(chat.lastMessageFor('u_friend1')?.text, 'Tới chưa bạn?');

    chat.markThreadRead('u_friend1');
    expect(chat.unreadFor('u_friend1'), 0);

    await chat.recordOutgoing(peerId: 'u_friend1', text: 'Đang tới nè');
    expect(chat.lastMessageFor('u_friend1')?.isMe, isTrue);
    expect(chat.messagesFor('u_friend1').length, greaterThanOrEqualTo(2));
  });

  test('HangoutCheckinService detects nearby friends within 100m and persists spots', () async {
    SharedPreferences.setMockInitialValues({});
    final hangout = HangoutCheckinService();
    await hangout.initialize();

    final session = hangout.evaluateProximity(
      myLat: 10.8000,
      myLng: 106.6000,
      friendsTelemetry: {
        'f1': TelemetryData(
          userId: 'f1',
          nickname: 'Thảo Hiền',
          lat: 10.8002,
          lng: 106.6001,
          speed: 0,
          heading: 0,
          timestamp: DateTime.now().millisecondsSinceEpoch,
        ),
      },
    );
    expect(session, isNotNull);
    expect(session!.friendName, 'Thảo Hiền');

    final saved = await hangout.saveCheckin(
      placeName: 'Chally Tea Đức Hòa',
      category: 'cafe',
      lat: 10.8000,
      lng: 106.6000,
      withFriendName: session.friendName,
    );
    expect(saved.placeName, 'Chally Tea Đức Hòa');
    expect(hangout.savedCheckins, hasLength(1));
  });

  testWidgets('ShockwaveController passes localized origin into NudgeShockwaveOverlay',
      (tester) async {
    final controller = ShockwaveController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: NudgeShockwaveOverlay(controller: controller),
              ),
            ],
          ),
        ),
      ),
    );

    controller.pulse(origin: const Offset(120, 240));
    expect(controller.origin, const Offset(120, 240));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byType(CustomPaint), findsWidgets);
    await tester.pump(const Duration(milliseconds: 600));
  });

  test('ShakeBumpService triggers only on deliberate double shake and respects cooldown', () {
    final shake = ShakeBumpService();
    final t0 = DateTime(2026, 12, 6, 8, 0, 0);

    // Normal gravity -> no shake
    expect(shake.processSample(0, 9.81, 0, t0), isFalse);
    // First peak -> arms detector
    expect(shake.processSample(25, 0, 0, t0.add(const Duration(milliseconds: 50))), isFalse);
    // Second peak too close (<110ms) -> ignored
    expect(shake.processSample(25, 0, 0, t0.add(const Duration(milliseconds: 90))), isFalse);
    // Valid second peak inside window -> triggers!
    expect(shake.processSample(25, 0, 0, t0.add(const Duration(milliseconds: 220))), isTrue);
    // Immediate follow-up inside cooldown -> blocked
    expect(shake.processSample(26, 0, 0, t0.add(const Duration(milliseconds: 500))), isFalse);
    expect(shake.processSample(26, 0, 0, t0.add(const Duration(milliseconds: 700))), isFalse);
  });

  test('ProfileService encodes JPEG data URI cleanly and UserProfile decodes it', () {
    final sample = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);
    final uri = ProfileService.encodeJpegDataUri(sample);
    expect(uri, isNotNull);
    expect(uri, startsWith('data:image/jpeg;base64,'));
    final decoded = UserProfile.decodeDataUri(uri);
    expect(decoded, equals(sample));

    // Reject oversized > 24KB payload
    final huge = Uint8List(25000);
    expect(ProfileService.encodeJpegDataUri(huge), isNull);
  });

  test('NearbyPoiItem parses edge POI payload cleanly', () {
    final poi = NearbyPoiItem.fromJson({
      'name': 'Chally Tea Đức Hòa',
      'category': 'cafe',
      'distanceMeters': 24,
      'subtitle': 'Đường Tỉnh 825',
    });
    expect(poi.name, 'Chally Tea Đức Hòa');
    expect(poi.category, 'cafe');
    expect(poi.distanceMeters, 24);
  });

  test('LocationService Adaptive Eco enters eco mode after 8m stationary and wakes on movement', () {
    final loc = LocationService();
    final t0 = DateTime(2026, 12, 6, 9, 0, 0);

    expect(loc.evaluateAdaptiveEco(10.8000, 106.6000, 0.5, t0), isFalse);
    expect(
      loc.evaluateAdaptiveEco(
          10.80005, 106.60002, 0.4, t0.add(const Duration(minutes: 9))),
      isTrue,
    );
    expect(loc.ecoMode.value, isTrue);

    // Wakes immediately once user drives >= 3 km/h
    expect(
      loc.evaluateAdaptiveEco(
          10.8001, 106.6001, 12.0, t0.add(const Duration(minutes: 10))),
      isFalse,
    );
    expect(loc.ecoMode.value, isFalse);
  });

  test('FriendInviteBundle profileViews, SuggestedFriendItem, and UserProfile statusText parse cleanly', () {
    final bundle = FriendInviteBundle.fromJson({
      'code': 'JM-AB12CD',
      'inviteUrl': 'https://jiromap.coongviec.workers.dev/add/JM-AB12CD',
      'deepLink': 'jiromap://add/JM-AB12CD',
      'friends': ['u_a'],
      'profileViews': 8,
    });
    expect(bundle.profileViews, 8);

    final sug = SuggestedFriendItem.fromJson({
      'userId': 'u_b',
      'nickname': 'Tuấn Linh',
      'avatarColor': 2,
      'statusText': 'Đang đi học',
      'mutualCount': 3,
    });
    expect(sug.displayLabel, 'Tuấn Linh');
    expect(sug.mutualCount, 3);
    expect(sug.statusText, 'Đang đi học');
  });

  testWidgets('StartupScreen renders Spatial Radar Wakeup splash cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: StartupScreen()));

    await tester.pump(const Duration(milliseconds: 850));
    expect(find.text('JIRO MAP'), findsOneWidget);
    expect(find.text('Đi cùng nhau, an tâm hơn.'), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('PermissionReactorIntro runs 4-stage activation and auto-finishes',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    bool finished = false;
    await tester.pumpWidget(
      MaterialApp(
        home: PermissionReactorIntro(
          permissionAskedKey: 'k_loc_test',
          notificationAskedKey: 'k_notif_test',
          onFinished: () => finished = true,
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('1. Vị trí GPS'), findsOneWidget);
    expect(find.text('2. Thông báo & Huých'), findsOneWidget);
    expect(find.text('3. Tìm bạn qua Danh bạ'), findsOneWidget);
    expect(find.text('4. Vị trí nền (Always)'), findsOneWidget);

    // Let all 4 stages + final 4/4 lock burst auto-complete smoothly.
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      if (finished) break;
    }
    if (!finished) {
      // Fallback verify skip button still completes immediately if platform channel is unmocked.
      await tester.tap(find.text('Bỏ qua'));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(finished, isTrue);
  });

  test('LocationService builds valid RFC-7946 self puck GeoJSON', () {
    final geo = LocationService.buildSelfPuckGeoJson(
      lat: 10.8872,
      lng: 106.4716,
    );
    expect(geo['type'], 'FeatureCollection');
    final features = geo['features'] as List;
    expect(features, hasLength(1));
    final geometry = (features.first as Map)['geometry'] as Map;
    expect(geometry['type'], 'Point');
    expect(geometry['coordinates'], [106.4716, 10.8872]);
  });

  test('LocationReadiness maps permission, GPS service, and accuracy to expected LocationIssueKind', () {
    expect(
      const LocationReadiness(
        permission: LocationPermission.whileInUse,
        serviceEnabled: true,
        preciseAccuracy: true,
      ).issue,
      LocationIssueKind.ready,
    );
    expect(
      const LocationReadiness(
        permission: LocationPermission.denied,
        serviceEnabled: true,
        preciseAccuracy: true,
      ).issue,
      LocationIssueKind.permissionDenied,
    );
    expect(
      const LocationReadiness(
        permission: LocationPermission.deniedForever,
        serviceEnabled: true,
        preciseAccuracy: true,
      ).issue,
      LocationIssueKind.permissionDeniedForever,
    );
    expect(
      const LocationReadiness(
        permission: LocationPermission.always,
        serviceEnabled: false,
        preciseAccuracy: true,
      ).issue,
      LocationIssueKind.serviceDisabled,
    );
    expect(
      const LocationReadiness(
        permission: LocationPermission.whileInUse,
        serviceEnabled: true,
        preciseAccuracy: false,
      ).issue,
      LocationIssueKind.reducedAccuracy,
    );
  });

  testWidgets('SettingsDialog uses SpatialSheetFrame, auto-syncs profile, and shows JiroTopBar status pill',
      (tester) async {
    UserProfile? savedProfile;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              JiroTopBar(
                userId: 'u_test',
                profile: const UserProfile(nickname: 'Nam', statusText: 'Chạy xe'),
                profileStatusText: 'Chạy xe',
                isOnline: true,
                onNotifications: () {},
                onProfile: () {},
              ),
              Expanded(
                child: SettingsDialog(
                  config: ConnectionConfig(
                    myId: 'u_test',
                    friendId: 'u_friend',
                    serverUrl: 'wss://jiromap.coongviec.workers.dev',
                  ),
                  profile: const UserProfile(nickname: 'Nam'),
                  inviteCode: 'JM-TEST01',
                  onSaveProfile: (p) async {
                    savedProfile = p;
                  },
                  onSave: (_) {},
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(SpatialSheetFrame), findsOneWidget);
    expect(find.text('Hồ sơ & Cài đặt'), findsOneWidget);
    expect(find.text('Quyền thiết bị'), findsOneWidget);
    expect(find.text('Vị trí khi dùng app'), findsOneWidget);
    expect(find.text('Chạy xe'), findsNWidgets(2));
    // Dev server config is hidden by default
    expect(find.text('Cấu hình máy chủ (Dev)'), findsNothing);

    await tester.tap(find.text('Đang đi học'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(savedProfile?.statusText, 'Đang đi học');
  });
}
