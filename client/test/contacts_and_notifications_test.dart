import 'package:flutter_test/flutter_test.dart';
import 'package:client/models/app_notification_item.dart';
import 'package:client/services/contacts_service.dart';
import 'package:client/services/friend_invite_service.dart';
import 'package:client/services/local_notification_service.dart';

void main() {
  test('extracts normalized invite code from URL, deep link, and plain text', () {
    expect(FriendInviteService.extractCode('https://jiromap.coongviec.workers.dev/add/JM-9X4K2A'), 'JM-9X4K2A');
    expect(FriendInviteService.extractCode('jiromap://add/jm-ab12cd'), 'JM-AB12CD');
    expect(FriendInviteService.extractCode('9x4k2a'), 'JM-9X4K2A');
    expect(FriendInviteService.extractCode('not a valid code!!'), isNull);
  });

  test('normalizes Vietnamese phone numbers consistently and hashes SHA-256', () {
    final p1 = ContactsDiscoveryService.normalizePhone('0901 234 567');
    final p2 = ContactsDiscoveryService.normalizePhone('+84 90-123-4567');
    final p3 = ContactsDiscoveryService.normalizePhone('84901234567');

    expect(p1, '+84901234567');
    expect(p2, '+84901234567');
    expect(p3, '+84901234567');

    final h1 = ContactsDiscoveryService.hashPhone(p1);
    final h2 = ContactsDiscoveryService.hashPhone(p2);
    expect(h1, h2);
    expect(h1.length, 64);
  });

  test('tracks notification history and unread count accurately', () async {
    final service = LocalNotificationService.instance;
    service.clearHistory();
    expect(service.unreadCount, 0);

    await service.pushEvent(
      type: AppNotificationType.chat,
      title: 'Tin nhắn mới',
      body: 'Đang tới nơi',
      senderId: 'friend_1',
      showSystemBanner: false,
    );
    await service.pushEvent(
      type: AppNotificationType.proximity,
      title: 'Bạn bè gần bạn',
      body: 'Cách 120m',
      senderId: 'friend_1',
      showSystemBanner: false,
    );

    expect(service.history.value.length, 2);
    expect(service.unreadCount, 2);

    service.markAllRead();
    expect(service.unreadCount, 0);

    service.clearHistory();
    expect(service.history.value, isEmpty);
  });
}
