import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/telemetry_data.dart';

class WebSocketService {
  WebSocketChannel? _channel;
  bool _isConnected = false;
  Timer? _reconnectTimer;

  bool get isConnected => _isConnected;

  void connect({
    required String serverUrl,
    required String myId,
    required Function(bool connected) onConnectionChanged,
    required Function(TelemetryData data) onFriendUpdate,
  }) {
    disconnect();

    try {
      _channel = WebSocketChannel.connect(Uri.parse(serverUrl));

      // Đăng ký ID
      _channel!.sink.add(jsonEncode({
        'type': 'register',
        'userId': myId,
      }));

      _isConnected = true;
      onConnectionChanged(true);

      _channel!.stream.listen(
        (message) {
          try {
            final data = jsonDecode(message);
            if (data['type'] == 'friend_update') {
              onFriendUpdate(TelemetryData.fromJson(data));
            }
          } catch (_) {}
        },
        onError: (_) => _handleDisconnect(serverUrl, myId, onConnectionChanged, onFriendUpdate),
        onDone: () => _handleDisconnect(serverUrl, myId, onConnectionChanged, onFriendUpdate),
      );
    } catch (_) {
      _handleDisconnect(serverUrl, myId, onConnectionChanged, onFriendUpdate);
    }
  }

  void sendLocation(TelemetryData data, {String? targetId}) {
    if (_isConnected && _channel != null) {
      _channel!.sink.add(jsonEncode(data.toJson(targetId: targetId)));
    }
  }

  void _handleDisconnect(
    String serverUrl,
    String myId,
    Function(bool) onConnectionChanged,
    Function(TelemetryData) onFriendUpdate,
  ) {
    _isConnected = false;
    onConnectionChanged(false);

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), () {
      connect(
        serverUrl: serverUrl,
        myId: myId,
        onConnectionChanged: onConnectionChanged,
        onFriendUpdate: onFriendUpdate,
      );
    });
  }

  void disconnect() {
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
    _isConnected = false;
  }
}
