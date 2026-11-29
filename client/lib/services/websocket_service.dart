import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/telemetry_data.dart';
import '../core/constants/app_constants.dart';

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
    required Function(bool connected) onConnectionChanged,
    required Function(TelemetryData data) onFriendUpdate,
  }) {
    disconnect();
    final generation = ++_connectionGeneration;
    _manualDisconnect = false;

    try {
      final channel = WebSocketChannel.connect(Uri.parse(serverUrl));
      _channel = channel;

      // Đăng ký ID
      channel.sink
          .add(jsonEncode({'type': 'auth', 'token': AppConstants.accessToken}));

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
            }
            if (data['type'] == 'registered') {
              _isConnected = true;
              onConnectionChanged(true);
            }
            if (data['type'] == 'friend_update') {
              onFriendUpdate(TelemetryData.fromJson(data));
            }
          } catch (_) {}
        },
        onError: (_) => _handleDisconnect(
            generation, serverUrl, myId, onConnectionChanged, onFriendUpdate),
        onDone: () => _handleDisconnect(
            generation, serverUrl, myId, onConnectionChanged, onFriendUpdate),
      );
    } catch (_) {
      _handleDisconnect(
          generation, serverUrl, myId, onConnectionChanged, onFriendUpdate);
    }
  }

  void sendLocation(TelemetryData data, {String? targetId}) {
    if (_isConnected && _channel != null) {
      _channel!.sink.add(jsonEncode(data.toJson(targetId: targetId)));
    }
  }

  void _handleDisconnect(
    int generation,
    String serverUrl,
    String myId,
    Function(bool) onConnectionChanged,
    Function(TelemetryData) onFriendUpdate,
  ) {
    if (_manualDisconnect || generation != _connectionGeneration) return;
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
    _connectionGeneration++;
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
    _isConnected = false;
  }
}
