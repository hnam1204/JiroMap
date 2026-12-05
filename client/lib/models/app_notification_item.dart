enum AppNotificationType {
  chat,
  friendRequest,
  proximity,
  nudge,
  system,
}

class AppNotificationItem {
  final String id;
  final AppNotificationType type;
  final String title;
  final String body;
  final String? senderId;
  final DateTime timestamp;
  final bool isRead;

  const AppNotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.senderId,
    required this.timestamp,
    this.isRead = false,
  });

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      type: type,
      title: title,
      body: body,
      senderId: senderId,
      timestamp: timestamp,
      isRead: isRead ?? this.isRead,
    );
  }
}
