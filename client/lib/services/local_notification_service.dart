import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import '../models/app_notification_item.dart';

class LocalNotificationService {
  LocalNotificationService._();
  static final LocalNotificationService instance = LocalNotificationService._();

  static const _channelId = 'jiromap_alerts';
  static const _channelName = 'Cảnh báo & Tin nhắn Jiro Map';
  static const _channelDesc =
      'Thông báo tin nhắn nhanh, lời mời bạn bè và cảnh báo khoảng cách gần.';
  static const double proximityThresholdMeters = 200.0;
  static const Duration _proximityCooldown = Duration(minutes: 3);

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final ValueNotifier<List<AppNotificationItem>> history =
      ValueNotifier<List<AppNotificationItem>>([]);
  final Map<String, DateTime> _lastProximityAlertAt = {};

  bool _initialized = false;
  int _nextNotificationId = 100;

  int get unreadCount =>
      history.value.where((item) => !item.isRead).length;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    try {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } catch (e) {
      debugPrint('LocalNotificationService init skipped: $e');
    }
  }

  Future<void> pushEvent({
    required AppNotificationType type,
    required String title,
    required String body,
    String? senderId,
    required bool showSystemBanner,
  }) async {
    final item = AppNotificationItem(
      id: '${DateTime.now().microsecondsSinceEpoch}_$_nextNotificationId',
      type: type,
      title: title,
      body: body,
      senderId: senderId,
      timestamp: DateTime.now(),
      isRead: false,
    );
    history.value = [item, ...history.value.take(49)];

    if (showSystemBanner) {
      await _showOsNotification(title: title, body: body, payload: senderId);
    }
  }

  Future<void> showUpdateReadyNotification({String? targetVersion}) async {
    final title = targetVersion != null && targetVersion.isNotEmpty
        ? 'Jiro Map v$targetVersion đã sẵn sàng'
        : 'Jiro Map đã sẵn sàng bản cập nhật mới';
    await pushEvent(
      type: AppNotificationType.system,
      title: title,
      body: 'Chạm để mở lại app và áp dụng ngay (dữ liệu vẫn giữ nguyên).',
      showSystemBanner: true,
    );
  }

  Future<void> maybeNotifyProximity({
    required String friendId,
    required double myLat,
    required double myLng,
    required double friendLat,
    required double friendLng,
    required bool isInBackground,
  }) async {
    final distanceMeters = Geolocator.distanceBetween(
      myLat,
      myLng,
      friendLat,
      friendLng,
    );
    if (distanceMeters >= proximityThresholdMeters) return;

    final now = DateTime.now();
    final lastSent = _lastProximityAlertAt[friendId];
    if (lastSent != null && now.difference(lastSent) < _proximityCooldown) {
      return;
    }
    _lastProximityAlertAt[friendId] = now;

    final rounded = distanceMeters.round();
    await pushEvent(
      type: AppNotificationType.proximity,
      title: '$friendId đang ở rất gần bạn',
      body: 'Cách bạn khoảng ${rounded}m trên bản đồ.',
      senderId: friendId,
      showSystemBanner: isInBackground,
    );
  }

  Future<void> _showOsNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    if (kIsWeb) return;
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return;

    try {
      const androidDetails = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );
      await _plugin.show(
        id: _nextNotificationId++,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (e) {
      debugPrint('LocalNotificationService show failed: $e');
    }
  }

  void markAllRead() {
    history.value =
        history.value.map((item) => item.copyWith(isRead: true)).toList();
  }

  void clearHistory() {
    history.value = [];
  }
}
