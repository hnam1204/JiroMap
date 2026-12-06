import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChatMessageEntry {
  final String peerId;
  final bool isMe;
  final String text;
  final bool isQuickAction;
  final DateTime timestamp;

  const ChatMessageEntry({
    required this.peerId,
    required this.isMe,
    required this.text,
    this.isQuickAction = false,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'peerId': peerId,
        'isMe': isMe,
        'text': text,
        'isQuickAction': isQuickAction,
        'timestamp': timestamp.millisecondsSinceEpoch,
      };

  factory ChatMessageEntry.fromJson(Map<String, dynamic> json) {
    return ChatMessageEntry(
      peerId: json['peerId']?.toString() ?? '',
      isMe: json['isMe'] == true,
      text: json['text']?.toString() ?? '',
      isQuickAction: json['isQuickAction'] == true,
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (json['timestamp'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}

class ChatHistoryService {
  ChatHistoryService._();
  static final ChatHistoryService instance = ChatHistoryService._();

  static const _prefsKey = 'jiromap.chat_history.v1';
  static const int _maxPerPeer = 40;

  final ValueNotifier<int> version = ValueNotifier<int>(0);
  final Map<String, List<ChatMessageEntry>> _threads = {};
  final Map<String, int> _unreadByPeer = {};
  bool _initialized = false;

  int get totalUnread =>
      _unreadByPeer.values.fold<int>(0, (sum, count) => sum + count);

  int unreadFor(String peerId) => _unreadByPeer[peerId] ?? 0;

  List<ChatMessageEntry> messagesFor(String peerId) =>
      List<ChatMessageEntry>.unmodifiable(_threads[peerId] ?? const []);

  ChatMessageEntry? lastMessageFor(String peerId) {
    final list = _threads[peerId];
    if (list == null || list.isEmpty) return null;
    return list.last;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            final items = entry.value;
            if (items is List) {
              _threads[entry.key] = items
                  .whereType<Map<String, dynamic>>()
                  .map(ChatMessageEntry.fromJson)
                  .toList();
            }
          }
          version.value++;
        }
      }
    } catch (_) {}
  }

  Future<void> recordOutgoing({
    required String peerId,
    required String text,
    bool isQuickAction = false,
  }) async {
    if (peerId.isEmpty || text.trim().isEmpty) return;
    _append(
      peerId: peerId,
      entry: ChatMessageEntry(
        peerId: peerId,
        isMe: true,
        text: text.trim(),
        isQuickAction: isQuickAction,
        timestamp: DateTime.now(),
      ),
    );
    await _persist();
  }

  Future<void> recordIncoming({
    required String peerId,
    required String text,
    bool isQuickAction = false,
    DateTime? timestamp,
    bool markUnread = true,
  }) async {
    if (peerId.isEmpty || text.trim().isEmpty) return;
    _append(
      peerId: peerId,
      entry: ChatMessageEntry(
        peerId: peerId,
        isMe: false,
        text: text.trim(),
        isQuickAction: isQuickAction,
        timestamp: timestamp ?? DateTime.now(),
      ),
    );
    if (markUnread) {
      _unreadByPeer[peerId] = (_unreadByPeer[peerId] ?? 0) + 1;
      version.value++;
    }
    await _persist();
  }

  void markThreadRead(String peerId) {
    if ((_unreadByPeer[peerId] ?? 0) > 0) {
      _unreadByPeer.remove(peerId);
      version.value++;
    }
  }

  void _append({required String peerId, required ChatMessageEntry entry}) {
    final list = _threads.putIfAbsent(peerId, () => <ChatMessageEntry>[]);
    list.add(entry);
    if (list.length > _maxPerPeer) {
      list.removeRange(0, list.length - _maxPerPeer);
    }
    version.value++;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = _threads.map(
        (key, list) => MapEntry(key, list.map((m) => m.toJson()).toList()),
      );
      await prefs.setString(_prefsKey, jsonEncode(payload));
    } catch (_) {}
  }
}
