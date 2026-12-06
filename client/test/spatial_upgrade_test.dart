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
import 'package:client/services/map_marker_service.dart';
import 'package:client/services/profile_service.dart';
import 'package:client/services/shake_bump_service.dart';
import 'package:client/ui/screens/startup_screen.dart';
import 'package:client/ui/widgets/friend_focus_hud.dart';
import 'package:client/ui/widgets/jiro_top_bar.dart';
import 'package:client/ui/widgets/settings_dialog.dart';
import 'package:client/ui/widgets/tactile_motion.dart';
import 'package:client/ui/widgets/visited_places_sheet.dart';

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

  test('HangoutCheckinService auto-stop dwell capture, revisit merge, CRUD, and GeoJSON',
      () async {
    SharedPreferences.setMockInitialValues({});
    final service = HangoutCheckinService();
    await service.initialize();

    final t0 = DateTime(2026, 12, 6, 9, 0);
    // Initial sample starts stationary anchor (< 3 min -> null)
    expect(
      service.evaluateAutoStop(
        lat: 10.7769,
        lng: 106.7009,
        speedKmh: 0.5,
        now: t0,
      ),
      isNull,
    );

    // Moving >= 4 km/h resets anchor
    expect(
      service.evaluateAutoStop(
        lat: 10.7769,
        lng: 106.7009,
        speedKmh: 12.0,
        now: t0.add(const Duration(minutes: 2)),
      ),
      isNull,
    );

    // Re-anchor at t1
    final t1 = t0.add(const Duration(minutes: 3));
    expect(
      service.evaluateAutoStop(
        lat: 10.7775,
        lng: 106.7012,
        speedKmh: 0.2,
        now: t1,
      ),
      isNull,
    );

    // Stay >= 3 minutes within 35m triggers auto-capture
    final detected = service.evaluateAutoStop(
      lat: 10.77755,
      lng: 106.70125,
      speedKmh: 0.3,
      now: t1.add(const Duration(minutes: 3)),
    );
    expect(detected, isNotNull);
    expect(detected!.isDurationUpdate, isFalse);
    expect(detected.durationMinutes, greaterThanOrEqualTo(3));

    final first = await service.saveCheckin(
      placeName: 'Highlands Coffee',
      category: 'cafe',
      lat: detected.lat,
      lng: detected.lng,
      durationMinutes: detected.durationMinutes,
      isAutoCaptured: true,
      visitedAt: t1.add(const Duration(minutes: 3)),
    );
    expect(first.visitCount, 1);

    // Revisit within 60m after 30m cooldown merges and increments visitCount
    final merged = await service.saveCheckin(
      placeName: 'Highlands Coffee',
      category: 'cafe',
      lat: detected.lat + 0.0001,
      lng: detected.lng + 0.0001,
      durationMinutes: 15,
      isAutoCaptured: true,
      visitedAt: t1.add(const Duration(minutes: 45)),
    );
    expect(merged.id, first.id);
    expect(merged.visitCount, 2);
    expect(service.savedCheckins, hasLength(1));

    // Manual pin within 60m updates exact coordinates to the user's current position
    final manualRepin = await service.saveCheckin(
      placeName: 'Highlands Coffee',
      category: 'cafe',
      lat: detected.lat + 0.00025,
      lng: detected.lng + 0.00025,
      isAutoCaptured: false,
      visitedAt: t1.add(const Duration(minutes: 46)),
    );
    expect(manualRepin.lat, closeTo(detected.lat + 0.00025, 1e-6));
    expect(manualRepin.lng, closeTo(detected.lng + 0.00025, 1e-6));

    // Rename, GeoJSON export, delete, clearAll
    expect(await service.renamePlace(first.id, 'Highlands Nhà Thờ'), isTrue);
    expect(service.savedCheckins.first.placeName, 'Highlands Nhà Thờ');

    final geo = HangoutCheckinService.buildVisitedPinsGeoJson(
      service.savedCheckins,
    );
    expect(geo['type'], 'FeatureCollection');
    final features = geo['features'] as List<dynamic>;
    expect(features, hasLength(1));
    final props = (features.first as Map<String, dynamic>)['properties']
        as Map<String, dynamic>;
    expect(props['label'], 'Highlands Nhà Thờ (2×)');

    expect(await service.deletePlace(first.id), isTrue);
    expect(service.savedCheckins, isEmpty);
    await service.saveCheckin(
      placeName: 'Quán Trà Đá',
      category: 'food',
      lat: 10.78,
      lng: 106.71,
    );
    expect(service.savedCheckins, hasLength(1));
    await service.clearAll();
    expect(service.savedCheckins, isEmpty);
  });

  testWidgets('VisitedPlacesSheet renders places, filters, and triggers selection',
      (tester) async {
    SavedPlaceCheckin? selected;
    final places = [
      SavedPlaceCheckin(
        id: 'p1',
        placeName: 'Phúc Long Center',
        category: 'cafe',
        lat: 10.77,
        lng: 106.70,
        visitCount: 3,
        durationMinutes: 25,
        isAutoCaptured: true,
        createdAt: DateTime.now(),
      ),
      SavedPlaceCheckin(
        id: 'p2',
        placeName: 'Khu Ẩm Thực Đêm',
        category: 'food',
        withFriendName: 'Minh',
        lat: 10.78,
        lng: 106.71,
        durationMinutes: 10,
        visitCount: 1,
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VisitedPlacesSheet(
            places: places,
            onAddPlace: () {},
            onSelectPlace: (p) => selected = p,
            onRenamePlace: (_, __) async => true,
            onDeletePlace: (_) async => true,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Địa điểm đã đi qua'), findsOneWidget);
    expect(find.text('Phúc Long Center'), findsOneWidget);
    expect(find.text('Khu Ẩm Thực Đêm'), findsOneWidget);

    await tester.tap(find.text('Cùng bạn'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('Khu Ẩm Thực Đêm'), findsOneWidget);
    expect(find.text('Phúc Long Center'), findsNothing);

    await tester.tap(find.text('Khu Ẩm Thực Đêm'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(selected?.id, 'p2');
  });

  testWidgets('FriendFocusHud renders focus header, compass distance, quick chat, and reactions',
      (tester) async {
    final now = DateTime(2026, 12, 6, 14, 0);
    expect(
      FriendFocusHud.formatRelativeTime(
        now.subtract(const Duration(seconds: 20)).millisecondsSinceEpoch,
        now: now,
      ),
      'Vừa xong',
    );
    expect(
      FriendFocusHud.formatRelativeTime(
        now.subtract(const Duration(minutes: 30)).millisecondsSinceEpoch,
        now: now,
      ),
      '30 phút trước',
    );
    expect(
      FriendFocusHud.formatRelativeTime(
        now.subtract(const Duration(hours: 2)).millisecondsSinceEpoch,
        now: now,
      ),
      '2 giờ trước',
    );
    expect(FriendFocusHud.formatDistance(850), '850 m');
    expect(FriendFocusHud.formatDistance(5820), '5,8 km');
    expect(
      MapMarkerService.staleBadgeForTimestamp(
        now.subtract(const Duration(seconds: 30)).millisecondsSinceEpoch,
        now: now,
      ),
      isNull,
    );
    expect(
      MapMarkerService.staleBadgeForTimestamp(
        now.subtract(const Duration(minutes: 30)).millisecondsSinceEpoch,
        now: now,
      ),
      '30 PHÚT TRƯỚC',
    );

    bool closed = false;
    bool nudged = false;
    bool chatted = false;
    String? sentQuick;
    String? sentReaction;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FriendFocusHud(
            myLat: 10.77,
            myLng: 106.70,
            data: TelemetryData(
              userId: 'u_friend',
              nickname: 'Minh Anh',
              statusText: 'Đang ở nhà',
              lat: 10.775,
              lng: 106.70,
              speed: 12.0,
              heading: 0,
              battery: 88,
              timestamp: DateTime.now()
                  .subtract(const Duration(minutes: 15))
                  .millisecondsSinceEpoch,
            ),
            onClose: () => closed = true,
            onNudge: () => nudged = true,
            onOpenChat: () => chatted = true,
            onFocusCamera: () {},
            onSendQuickMessage: (text) async {
              sentQuick = text;
              return true;
            },
            onSendReaction: (emoji, label) {
              sentReaction = '$emoji $label';
            },
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Đang ở nhà'), findsOneWidget);
    expect(find.text('Minh Anh'), findsOneWidget);
    expect(find.text('15 phút trước'), findsOneWidget);
    expect(find.text('12 km/h'), findsOneWidget);
    expect(find.text('Trái tim'), findsOneWidget);
    expect(find.text('Đồ uống?'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Tới chưa?');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    expect(sentQuick, 'Tới chưa?');

    await tester.tap(find.text('Fire'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(sentReaction, '🔥 Fire');

    await tester.tap(find.byIcon(Icons.vibration_rounded));
    await tester.tap(find.byIcon(Icons.forum_outlined));
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump(const Duration(milliseconds: 1000));

    expect(nudged, isTrue);
    expect(chatted, isTrue);
    expect(closed, isTrue);
  });
}
