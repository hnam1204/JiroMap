import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../models/user_profile.dart';

class ProfileService {
  static const _nicknameKey = 'jiromap.profile.nickname';
  static const _avatarColorKey = 'jiromap.profile.avatar_color';

  Future<UserProfile> loadCached() async {
    final prefs = await SharedPreferences.getInstance();
    final nickname = prefs.getString(_nicknameKey);
    final color = prefs.getInt(_avatarColorKey) ?? 0;
    return UserProfile(
      nickname: (nickname != null && nickname.trim().isNotEmpty)
          ? nickname.trim()
          : null,
      avatarColor: (color >= 0 && color <= 4) ? color : 0,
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
            }),
          )
          .timeout(const Duration(seconds: 6));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
