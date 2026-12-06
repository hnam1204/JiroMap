import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../models/user_profile.dart';

class ProfileService {
  static const _nicknameKey = 'jiromap.profile.nickname';
  static const _avatarColorKey = 'jiromap.profile.avatar_color';
  static const _avatarPhotoKey = 'jiromap.profile.avatar_photo';
  static const _statusTextKey = 'jiromap.profile.status_text';

  Future<UserProfile> loadCached() async {
    final prefs = await SharedPreferences.getInstance();
    final nickname = prefs.getString(_nicknameKey);
    final color = prefs.getInt(_avatarColorKey) ?? 0;
    final photo = prefs.getString(_avatarPhotoKey);
    final status = prefs.getString(_statusTextKey);
    return UserProfile(
      nickname: (nickname != null && nickname.trim().isNotEmpty)
          ? nickname.trim()
          : null,
      avatarColor: (color >= 0 && color <= 4) ? color : 0,
      avatarPhoto: (photo != null && photo.isNotEmpty) ? photo : null,
      statusText: (status != null && status.trim().isNotEmpty)
          ? status.trim()
          : null,
    );
  }

  Future<void> saveLocal(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    final cleanName = profile.cleanNickname;
    if (cleanName != null) {
      await prefs.setString(_nicknameKey, cleanName);
    } else {
      await prefs.remove(_nicknameKey);
    }
    await prefs.setInt(_avatarColorKey, profile.avatarColor.clamp(0, 4));
    if (profile.hasPhoto) {
      await prefs.setString(_avatarPhotoKey, profile.avatarPhoto!);
    } else {
      await prefs.remove(_avatarPhotoKey);
    }
    final cleanStatus = profile.cleanStatusText;
    if (cleanStatus != null) {
      await prefs.setString(_statusTextKey, cleanStatus);
    } else {
      await prefs.remove(_statusTextKey);
    }
  }

  static String? encodeJpegDataUri(Uint8List bytes) {
    if (bytes.isEmpty || bytes.lengthInBytes > 24000) return null;
    return 'data:image/jpeg;base64,${base64Encode(bytes)}';
  }

  Future<bool> syncRemote({
    required String token,
    required UserProfile profile,
  }) async {
    try {
      final response = await http
          .post(
            AppConstants.profileUpdateEndpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'token': token,
              'nickname': profile.cleanNickname,
              'avatarColor': profile.avatarColor.clamp(0, 4),
              'avatarPhoto': profile.avatarPhoto,
              'statusText': profile.cleanStatusText,
            }),
          )
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<void> recordProfileView({
    required String token,
    required String targetId,
  }) async {
    try {
      await http
          .post(
            AppConstants.profileViewEndpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'token': token, 'targetId': targetId}),
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }
}
