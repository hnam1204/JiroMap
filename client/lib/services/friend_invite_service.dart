import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/constants/app_constants.dart';
import '../models/telemetry_data.dart';

class FriendInviteBundle {
  final String code;
  final String inviteUrl;
  final String deepLink;
  final List<String> friendIds;
  final int profileViews;

  const FriendInviteBundle({
    required this.code,
    required this.inviteUrl,
    required this.deepLink,
    required this.friendIds,
    this.profileViews = 0,
  });

  factory FriendInviteBundle.fromJson(Map<String, dynamic> json) {
    return FriendInviteBundle(
      code: json['code']?.toString() ?? '',
      inviteUrl: json['inviteUrl']?.toString() ?? '',
      deepLink: json['deepLink']?.toString() ?? '',
      friendIds: (json['friends'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((id) => id.isNotEmpty)
          .toList(),
      profileViews: (json['profileViews'] as num?)?.toInt() ?? 0,
    );
  }
}

class SuggestedFriendItem {
  final String userId;
  final String? nickname;
  final int avatarColor;
  final String? avatarPhoto;
  final String? statusText;
  final int mutualCount;

  const SuggestedFriendItem({
    required this.userId,
    this.nickname,
    this.avatarColor = 0,
    this.avatarPhoto,
    this.statusText,
    required this.mutualCount,
  });

  String get displayLabel {
    final clean = nickname?.trim() ?? '';
    return clean.isNotEmpty ? clean : userId;
  }

  factory SuggestedFriendItem.fromJson(Map<String, dynamic> json) {
    final rawName = json['nickname']?.toString().trim();
    final rawPhoto = json['avatarPhoto']?.toString().trim();
    final rawStatus = json['statusText']?.toString().trim();
    return SuggestedFriendItem(
      userId: json['userId']?.toString() ?? '',
      nickname: (rawName != null && rawName.isNotEmpty) ? rawName : null,
      avatarColor: (json['avatarColor'] as num?)?.toInt() ?? 0,
      avatarPhoto:
          (rawPhoto != null && rawPhoto.isNotEmpty) ? rawPhoto : null,
      statusText:
          (rawStatus != null && rawStatus.isNotEmpty) ? rawStatus : null,
      mutualCount: (json['mutualCount'] as num?)?.toInt() ?? 1,
    );
  }
}

class FriendPeerSummary {
  final String userId;
  final String? nickname;
  final int avatarColor;
  final String? avatarPhoto;
  final String? statusText;
  final bool online;
  final TelemetryData? telemetry;

  const FriendPeerSummary({
    required this.userId,
    this.nickname,
    this.avatarColor = 0,
    this.avatarPhoto,
    this.statusText,
    required this.online,
    this.telemetry,
  });

  String get displayLabel {
    final clean = nickname?.trim() ?? '';
    return clean.isNotEmpty ? clean : userId;
  }

  factory FriendPeerSummary.fromJson(Map<String, dynamic> json) {
    final rawTelemetry = json['telemetry'];
    final rawName = json['nickname']?.toString().trim();
    final rawPhoto = json['avatarPhoto']?.toString().trim();
    final rawStatus = json['statusText']?.toString().trim();
    return FriendPeerSummary(
      userId: json['userId']?.toString() ?? '',
      nickname: (rawName != null && rawName.isNotEmpty) ? rawName : null,
      avatarColor: (json['avatarColor'] as num?)?.toInt() ?? 0,
      avatarPhoto:
          (rawPhoto != null && rawPhoto.isNotEmpty) ? rawPhoto : null,
      statusText:
          (rawStatus != null && rawStatus.isNotEmpty) ? rawStatus : null,
      online: json['online'] == true,
      telemetry: rawTelemetry is Map<String, dynamic>
          ? TelemetryData.fromJson(rawTelemetry)
          : null,
    );
  }
}

class AcceptInviteResult {
  final bool ok;
  final String? friendId;
  final String? friendNickname;
  final int friendAvatarColor;
  final String? friendAvatarPhoto;
  final String? friendStatusText;
  final List<String> friendIds;
  final TelemetryData? friendTelemetry;
  final String? error;

  const AcceptInviteResult({
    required this.ok,
    this.friendId,
    this.friendNickname,
    this.friendAvatarColor = 0,
    this.friendAvatarPhoto,
    this.friendStatusText,
    this.friendIds = const [],
    this.friendTelemetry,
    this.error,
  });
}

class FriendInviteService {
  static final RegExp _codeRegex = RegExp(r'^(?:JM-)?([A-Z0-9]{6,10})$');

  static String? extractCode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.pathSegments.isNotEmpty) {
      final candidate = uri.pathSegments.last.toUpperCase();
      final match = _codeRegex.firstMatch(candidate);
      if (match != null) return 'JM-${match.group(1)}';
    }
    final upper = trimmed.toUpperCase();
    final directMatch = _codeRegex.firstMatch(upper);
    if (directMatch != null) return 'JM-${directMatch.group(1)}';
    final embedded = RegExp(r'JM-[A-Z0-9]{6,10}').firstMatch(upper);
    return embedded?.group(0);
  }

  Future<FriendInviteBundle?> fetchMyInvite({
    required String token,
    bool regenerate = false,
  }) async {
    final response = await http
        .post(
          AppConstants.friendsInviteEndpoint,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'token': token, 'regenerate': regenerate}),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) return null;
    return FriendInviteBundle.fromJson(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<AcceptInviteResult> acceptInvite({
    required String token,
    required String rawCodeOrUrl,
  }) async {
    final code = extractCode(rawCodeOrUrl);
    if (code == null) {
      return const AcceptInviteResult(
        ok: false,
        error: 'Mã mời hoặc liên kết không hợp lệ.',
      );
    }

    try {
      final response = await http
          .post(
            AppConstants.friendsAcceptInviteEndpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'token': token, 'code': code}),
          )
          .timeout(const Duration(seconds: 8));
      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        return AcceptInviteResult(
          ok: false,
          error: data['error']?.toString() ?? 'Không thể kết bạn với mã này.',
        );
      }

      final rawTelemetry = data['friendTelemetry'];
      final rawName = data['friendNickname']?.toString().trim();
      final rawPhoto = data['friendAvatarPhoto']?.toString().trim();
      final rawStatus = data['friendStatusText']?.toString().trim();
      return AcceptInviteResult(
        ok: true,
        friendId: data['friendId']?.toString(),
        friendNickname:
            (rawName != null && rawName.isNotEmpty) ? rawName : null,
        friendAvatarColor: (data['friendAvatarColor'] as num?)?.toInt() ?? 0,
        friendAvatarPhoto:
            (rawPhoto != null && rawPhoto.isNotEmpty) ? rawPhoto : null,
        friendStatusText:
            (rawStatus != null && rawStatus.isNotEmpty) ? rawStatus : null,
        friendIds: (data['friends'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .where((id) => id.isNotEmpty)
            .toList(),
        friendTelemetry: rawTelemetry is Map<String, dynamic>
            ? TelemetryData.fromJson(rawTelemetry)
            : null,
      );
    } catch (e) {
      return AcceptInviteResult(
        ok: false,
        error: 'Lỗi kết nối máy chủ: $e',
      );
    }
  }

  Future<List<FriendPeerSummary>> fetchFriendsList({
    required String token,
  }) async {
    final response = await http
        .post(
          AppConstants.friendsListEndpoint,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'token': token}),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) return const [];
    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return (data['friends'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(FriendPeerSummary.fromJson)
        .where((e) => e.userId.isNotEmpty)
        .toList();
  }

  Future<List<String>> removeFriend({
    required String token,
    required String friendId,
  }) async {
    final response = await http
        .post(
          AppConstants.friendsRemoveEndpoint,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'token': token, 'friendId': friendId}),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) return const [];
    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return (data['friends'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .where((id) => id.isNotEmpty)
        .toList();
  }

  Future<List<SuggestedFriendItem>> fetchSuggestions({
    required String token,
  }) async {
    try {
      final response = await http
          .post(
            AppConstants.friendsSuggestionsEndpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'token': token}),
          )
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return const [];
      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return (data['suggestions'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SuggestedFriendItem.fromJson)
          .where((e) => e.userId.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<AcceptInviteResult> connectSuggestion({
    required String token,
    required String targetId,
  }) async {
    try {
      final response = await http
          .post(
            AppConstants.friendsConnectSuggestionEndpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'token': token, 'targetId': targetId}),
          )
          .timeout(const Duration(seconds: 8));
      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        return AcceptInviteResult(
          ok: false,
          error: data['error']?.toString() ?? 'Không thể kết bạn.',
        );
      }
      final rawTelemetry = data['friendTelemetry'];
      final rawName = data['friendNickname']?.toString().trim();
      final rawPhoto = data['friendAvatarPhoto']?.toString().trim();
      final rawStatus = data['friendStatusText']?.toString().trim();
      return AcceptInviteResult(
        ok: true,
        friendId: data['friendId']?.toString(),
        friendNickname:
            (rawName != null && rawName.isNotEmpty) ? rawName : null,
        friendAvatarColor: (data['friendAvatarColor'] as num?)?.toInt() ?? 0,
        friendAvatarPhoto:
            (rawPhoto != null && rawPhoto.isNotEmpty) ? rawPhoto : null,
        friendStatusText:
            (rawStatus != null && rawStatus.isNotEmpty) ? rawStatus : null,
        friendIds: (data['friends'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .where((id) => id.isNotEmpty)
            .toList(),
        friendTelemetry: rawTelemetry is Map<String, dynamic>
            ? TelemetryData.fromJson(rawTelemetry)
            : null,
      );
    } catch (e) {
      return AcceptInviteResult(ok: false, error: 'Lỗi kết nối: $e');
    }
  }
}
