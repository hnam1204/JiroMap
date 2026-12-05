import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import '../core/constants/app_constants.dart';

class DeviceContactEntry {
  final String displayName;
  final String rawPhone;
  final String normalizedPhone;
  final String phoneHash;

  const DeviceContactEntry({
    required this.displayName,
    required this.rawPhone,
    required this.normalizedPhone,
    required this.phoneHash,
  });
}

class MatchedJiroUser {
  final String userId;
  final String? studentId;
  final String? fullName;
  final bool isHuflit;
  final String phoneHash;

  const MatchedJiroUser({
    required this.userId,
    this.studentId,
    this.fullName,
    required this.isHuflit,
    required this.phoneHash,
  });

  factory MatchedJiroUser.fromJson(Map<String, dynamic> json) {
    return MatchedJiroUser(
      userId: json['userId']?.toString() ?? '',
      studentId: json['studentId']?.toString(),
      fullName: json['fullName']?.toString(),
      isHuflit: json['isHuflit'] == true,
      phoneHash: json['phoneHash']?.toString() ?? '',
    );
  }
}

class ContactsDiscoveryService {
  Future<bool> hasPermission() async {
    if (kIsWeb) return false;
    try {
      return await FlutterContacts.permissions.has(PermissionType.read);
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    try {
      final status =
          await FlutterContacts.permissions.request(PermissionType.read);
      return status == PermissionStatus.granted ||
          status == PermissionStatus.limited;
    } catch (_) {
      return false;
    }
  }

  Future<void> openSettings() async {
    if (kIsWeb) return;
    await FlutterContacts.permissions.openSettings();
  }

  static String normalizePhone(String raw) {
    final digitsOnly = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digitsOnly.isEmpty) return '';
    if (digitsOnly.startsWith('+')) {
      return '+${digitsOnly.substring(1).replaceAll('+', '')}';
    }
    if (digitsOnly.startsWith('84') && digitsOnly.length >= 10) {
      return '+$digitsOnly';
    }
    if (digitsOnly.startsWith('0') && digitsOnly.length >= 9) {
      return '+84${digitsOnly.substring(1)}';
    }
    return '+$digitsOnly';
  }

  static String hashPhone(String normalizedPhone) {
    return sha256.convert(utf8.encode(normalizedPhone)).toString();
  }

  Future<List<DeviceContactEntry>> loadContacts() async {
    if (kIsWeb) return const [];
    final contacts = await FlutterContacts.getAll(
      properties: {ContactProperty.name, ContactProperty.phone},
    );
    final seenHashes = <String>{};
    final result = <DeviceContactEntry>[];

    for (final contact in contacts) {
      final name = (contact.displayName ?? '').trim();
      for (final phone in contact.phones) {
        final normalized = normalizePhone(phone.number);
        if (normalized.length < 9) continue;
        final hash = hashPhone(normalized);
        if (!seenHashes.add(hash)) continue;
        result.add(DeviceContactEntry(
          displayName: name.isNotEmpty ? name : phone.number,
          rawPhone: phone.number,
          normalizedPhone: normalized,
          phoneHash: hash,
        ));
      }
    }
    return result;
  }

  Future<bool> registerMyPhone({
    required String token,
    required String rawPhone,
  }) async {
    final normalized = normalizePhone(rawPhone);
    if (normalized.length < 9) return false;
    final hash = hashPhone(normalized);
    final response = await http
        .post(
          AppConstants.friendsRegisterPhoneEndpoint,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'token': token,
            'phoneHash': hash,
          }),
        )
        .timeout(const Duration(seconds: 8));
    return response.statusCode == 200;
  }

  Future<List<MatchedJiroUser>> matchContacts({
    required String token,
    required List<DeviceContactEntry> entries,
  }) async {
    if (entries.isEmpty) return const [];
    final hashes = entries.take(500).map((e) => e.phoneHash).toList();
    final response = await http
        .post(
          AppConstants.friendsMatchEndpoint,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'token': token,
            'hashes': hashes,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw Exception('Match failed: ${response.statusCode}');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final list = (data['matches'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    return list.map(MatchedJiroUser.fromJson).toList();
  }

  Future<void> inviteFriend({required String myId, String? friendName}) async {
    final greeting = friendName != null ? 'Chào $friendName, ' : '';
    await SharePlus.instance.share(
      ShareParams(
        subject: 'Kết nối trên Jiro Map',
        text:
            '${greeting}tham gia Jiro Map để xem vị trí và tốc độ cùng tôi! Mã định danh của tôi: $myId\nTải bản mới nhất: https://github.com/hnam1204/JiroMap/releases/latest',
      ),
    );
  }
}
