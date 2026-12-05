import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/app_role.dart';
import '../models/session_credential.dart';

class SessionService {
  static const _tokenKey = 'jiromap.session.token';
  static const _userIdKey = 'jiromap.session.user_id';
  static const _expiresAtKey = 'jiromap.session.expires_at';
  static const _studentIdKey = 'jiromap.session.student_id';
  static const _fullNameKey = 'jiromap.session.full_name';
  static const _isHuflitKey = 'jiromap.session.is_huflit';
  static const _roleKey = 'jiromap.session.role';
  static const _legacyTokenKey = 'jiromap.session.token';
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  Future<SessionCredential?> loadCached() async {
    final preferences = await SharedPreferences.getInstance();
    final token = await _secureStorage.read(key: _tokenKey);
    final userId = preferences.getString(_userIdKey);
    final expiresAt = DateTime.tryParse(
      preferences.getString(_expiresAtKey) ?? '',
    );
    if (token == null || userId == null || expiresAt == null) {
      await _clearMetadata(preferences);
      return null;
    }
    final isHuflit = preferences.getBool(_isHuflitKey) ?? false;
    final role = AppRole.fromWire(
      preferences.getString(_roleKey),
      fallbackIsHuflit: isHuflit,
    );
    final credential = SessionCredential(
      token: token,
      userId: userId,
      expiresAt: expiresAt.toUtc(),
      studentId: preferences.getString(_studentIdKey),
      fullName: preferences.getString(_fullNameKey),
      isHuflit: role.isHuflit,
      role: role,
    );
    if (credential.isExpired) {
      await clearCached();
      return null;
    }
    return credential;
  }

  Future<SessionCredential> create({required Uri endpoint}) async {
    final response =
        await http.post(endpoint).timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw Exception('Session creation failed: ${response.statusCode}');
    }
    final credential = SessionCredential.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
    await saveCredential(credential);
    return credential;
  }

  Future<void> saveCredential(SessionCredential credential) async {
    final preferences = await SharedPreferences.getInstance();
    await Future.wait([
      _secureStorage.write(key: _tokenKey, value: credential.token),
      preferences.setString(_userIdKey, credential.userId),
      preferences.setString(
        _expiresAtKey,
        credential.expiresAt.toIso8601String(),
      ),
      if (credential.studentId != null)
        preferences.setString(_studentIdKey, credential.studentId!)
      else
        preferences.remove(_studentIdKey),
      if (credential.fullName != null)
        preferences.setString(_fullNameKey, credential.fullName!)
      else
        preferences.remove(_fullNameKey),
      preferences.setBool(_isHuflitKey, credential.isHuflit),
      preferences.setString(_roleKey, credential.role.wireName),
    ]);
    // Remove the pre-hardening preferences entry if an older build created it.
    await preferences.remove(_legacyTokenKey);
  }

  Future<void> clearCached() async {
    final preferences = await SharedPreferences.getInstance();
    await _secureStorage.delete(key: _tokenKey);
    await _clearMetadata(preferences);
  }

  Future<void> _clearMetadata(SharedPreferences preferences) async {
    await Future.wait([
      preferences.remove(_userIdKey),
      preferences.remove(_expiresAtKey),
      preferences.remove(_studentIdKey),
      preferences.remove(_fullNameKey),
      preferences.remove(_isHuflitKey),
      preferences.remove(_roleKey),
      preferences.remove(_legacyTokenKey),
    ]);
  }
}
