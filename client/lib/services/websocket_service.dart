import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/telemetry_data.dart';
import 'hangout_checkin_service.dart';

class IncomingChatMessage {
  final String fromUserId;
  final String fromName;
  final String text;
  final bool isQuickAction;
  final DateTime timestamp;

  const IncomingChatMessage({
    required this.fromUserId,
    required this.fromName,
    required this.text,
    required this.isQuickAction,
    required this.timestamp,
  });
}

class IncomingFriendEvent {
  final String fromUserId;
  final String displayName;
  final bool accepted;
  final DateTime timestamp;

  const IncomingFriendEvent({
    required this.fromUserId,
    required this.displayName,
    required this.accepted,
    required this.timestamp,
  });
}

class IncomingNudgeEvent {
  final String fromUserId;
  final String displayName;
  final DateTime timestamp;

  const IncomingNudgeEvent({
    required this.fromUserId,
    required this.displayName,
    required this.timestamp,
  });
}

class IncomingProfileUpdate {
  final String userId;
  final String? nickname;
  final int avatarColor;
  final String? avatarPhoto;
  final String? statusText;
  final bool hasPhotoField;

  const IncomingProfileUpdate({
    required this.userId,
    this.nickname,
    this.avatarColor = 0,
    this.avatarPhoto,
    this.statusText,
    this.hasPhotoField = false,
  });
}

class IncomingSharedCheckin {
  final String fromUserId;
  final SavedPlaceCheckin checkin;

  const IncomingSharedCheckin({
    required this.fromUserId,
    required this.checkin,
  });
}

class WebSocketService {
  WebSocketChannel? _channel;
  bool _isConnected = false;
  bool _manualDisconnect = false;
  Timer? _reconnectTimer;
  int _connectionGeneration = 0;

  bool get isConnected => _isConnected;

  void connect({
    required String serverUrl,
    required String myId,
    required String sessionToken,
    required Function(bool connected) onConnectionChanged,
    required Function(TelemetryData data) onFriendUpdate,
    Function(IncomingChatMessage msg)? onChatMessage,
    Function(IncomingFriendEvent event)? onFriendEvent,
    Function(IncomingNudgeEvent event)? onNudge,
    Function(IncomingProfileUpdate profile)? onFriendProfile,
    Function(IncomingSharedCheckin shared)? onSharedCheckin,
  }) {
    disconnect();
    final generation = ++_connectionGeneration;
    _manualDisconnect = false;

    try {
      final channel = WebSocketChannel.connect(Uri.parse(serverUrl));
      _channel = channel;

      // Chỉ gửi auth sau khi WebSocket handshake sẵn sàng
      unawaited(
        channel.ready.then(
          (_) {
            if (generation == _connectionGeneration &&
                identical(_channel, channel)) {
              channel.sink
                  .add(jsonEncode({'type': 'auth', 'token': sessionToken}));
            }
          },
          onError: (_) {},
        ),
      );

      channel.stream.listen(
        (message) {
          if (generation != _connectionGeneration ||
              !identical(_channel, channel)) {
            return;
          }
          try {
            final data = jsonDecode(message);
            if (data['type'] == 'authenticated') {
              channel.sink
                  .add(jsonEncode({'type': 'register', 'userId': myId}));
            } else if (data['type'] == 'registered') {
              _isConnected = true;
              onConnectionChanged(true);
            } else if (data['type'] == 'friend_update') {
              onFriendUpdate(TelemetryData.fromJson(data));
            } else if (data['type'] == 'chat_message' &&
                onChatMessage != null) {
              final fromId = data['fromUserId']?.toString() ?? 'Bạn bè';
              onChatMessage(IncomingChatMessage(
                fromUserId: fromId,
                fromName: data['fromName']?.toString() ?? fromId,
                text: data['text']?.toString() ?? '',
                isQuickAction: data['isQuickAction'] == true,
                timestamp: DateTime.fromMillisecondsSinceEpoch(
                  (data['timestamp'] as num?)?.toInt() ??
                      DateTime.now().millisecondsSinceEpoch,
                ),
              ));
            } else if ((data['type'] == 'friend_request' ||
                    data['type'] == 'friend_accepted') &&
                onFriendEvent != null) {
              onFriendEvent(IncomingFriendEvent(
                fromUserId: data['fromUserId']?.toString() ?? '',
                displayName: data['displayName']?.toString() ??
                    data['fromUserId']?.toString() ??
                    '',
                accepted: data['type'] == 'friend_accepted',
                timestamp: DateTime.fromMillisecondsSinceEpoch(
                  (data['timestamp'] as num?)?.toInt() ??
                      DateTime.now().millisecondsSinceEpoch,
                ),
              ));
            } else if (data['type'] == 'nudge' && onNudge != null) {
              onNudge(IncomingNudgeEvent(
                fromUserId: data['fromUserId']?.toString() ?? '',
                displayName: data['displayName']?.toString() ??
                    data['fromUserId']?.toString() ??
                    'Bạn bè',
                timestamp: DateTime.fromMillisecondsSinceEpoch(
                  (data['timestamp'] as num?)?.toInt() ??
                      DateTime.now().millisecondsSinceEpoch,
                ),
              ));
            } else if (data['type'] == 'friend_profile' &&
                onFriendProfile != null) {
              final rawName = data['nickname']?.toString().trim();
              final hasPhotoField = data is Map && data.containsKey('avatarPhoto');
              final rawPhoto = data['avatarPhoto']?.toString().trim();
              final rawStatus = data['statusText']?.toString().trim();
              onFriendProfile(IncomingProfileUpdate(
                userId: data['userId']?.toString() ?? '',
                nickname:
                    (rawName != null && rawName.isNotEmpty) ? rawName : null,
                avatarColor: (data['avatarColor'] as num?)?.toInt() ?? 0,
                avatarPhoto:
                    (rawPhoto != null && rawPhoto.isNotEmpty) ? rawPhoto : null,
                statusText: (rawStatus != null && rawStatus.isNotEmpty)
                    ? rawStatus
                    : null,
                hasPhotoField: hasPhotoField,
              ));
            } else if (data['type'] == 'shared_checkin' &&
                onSharedCheckin != null &&
                data['checkin'] is Map<String, dynamic>) {
              onSharedCheckin(IncomingSharedCheckin(
                fromUserId: data['fromUserId']?.toString() ?? '',
                checkin: SavedPlaceCheckin.fromJson(
                    data['checkin'] as Map<String, dynamic>),
              ));
            }
          } catch (_) {}
        },
        onError: (_) => _handleDisconnect(
          generation,
          serverUrl,
          myId,
          sessionToken,
          onConnectionChanged,
          onFriendUpdate,
          onChatMessage,
          onFriendEvent,
          onNudge,
          onFriendProfile,
          onSharedCheckin,
        ),
        onDone: () => _handleDisconnect(
          generation,
          serverUrl,
          myId,
          sessionToken,
          onConnectionChanged,
          onFriendUpdate,
          onChatMessage,
          onFriendEvent,
          onNudge,
          onFriendProfile,
          onSharedCheckin,
        ),
      );
    } catch (_) {
      _handleDisconnect(
        generation,
        serverUrl,
        myId,
        sessionToken,
        onConnectionChanged,
        onFriendUpdate,
        onChatMessage,
        onFriendEvent,
        onNudge,
        onFriendProfile,
        onSharedCheckin,
      );
    }
  }

  void sendLocation(TelemetryData data, {String? targetId}) {
    if (_isConnected && _channel != null) {
      _channel!.sink.add(jsonEncode(data.toJson(targetId: targetId)));
    }
  }

  bool sendChat({
    required String myId,
    required String text,
    String? targetId,
    bool isQuickAction = false,
  }) {
    if (!_isConnected || _channel == null || text.trim().isEmpty) {
      return false;
    }
    _channel!.sink.add(jsonEncode({
      'type': 'chat',
      'userId': myId,
      'text': text.trim(),
      'isQuickAction': isQuickAction,
      if (targetId != null && targetId.isNotEmpty) 'targetId': targetId,
    }));
    return true;
  }

  bool sendFriendSignal({
    required String myId,
    required String targetId,
    required String displayName,
    bool accept = false,
  }) {
    if (!_isConnected || _channel == null || targetId.trim().isEmpty) {
      return false;
    }
    _channel!.sink.add(jsonEncode({
      'type': accept ? 'friend_accept' : 'friend_request',
      'userId': myId,
      'targetId': targetId.trim(),
      'displayName': displayName,
    }));
    return true;
  }

  bool sendNudge({
    required String myId,
    required String targetId,
    required String displayName,
  }) {
    if (!_isConnected || _channel == null || targetId.trim().isEmpty) {
      return false;
    }
    _channel!.sink.add(jsonEncode({
      'type': 'nudge',
      'userId': myId,
      'targetId': targetId.trim(),
      'displayName': displayName,
    }));
    return true;
  }

  void _handleDisconnect(
    int generation,
    String serverUrl,
    String myId,
    String sessionToken,
    Function(bool) onConnectionChanged,
    Function(TelemetryData) onFriendUpdate,
    Function(IncomingChatMessage)? onChatMessage,
    Function(IncomingFriendEvent)? onFriendEvent,
    Function(IncomingNudgeEvent)? onNudge,
    Function(IncomingProfileUpdate)? onFriendProfile,
    Function(IncomingSharedCheckin)? onSharedCheckin,
  ) {
    if (_manualDisconnect || generation != _connectionGeneration) return;
    _isConnected = false;
    onConnectionChanged(false);

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), () {
      connect(
        serverUrl: serverUrl,
        myId: myId,
        sessionToken: sessionToken,
        onConnectionChanged: onConnectionChanged,
        onFriendUpdate: onFriendUpdate,
        onChatMessage: onChatMessage,
        onFriendEvent: onFriendEvent,
        onNudge: onNudge,
        onFriendProfile: onFriendProfile,
        onSharedCheckin: onSharedCheckin,
      );
    });
  }

  void disconnect() {
    _connectionGeneration++;
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
    _isConnected = false;
  }
}
