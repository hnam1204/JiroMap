import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

class AvatarPalette {
  static const List<List<Color>> gradients = [
    [Color(0xFF0EA5E9), Color(0xFF1D4ED8)], // 0: Electric Blue
    [Color(0xFF10B981), Color(0xFF047857)], // 1: Emerald
    [Color(0xFF8B5CF6), Color(0xFF4F46E5)], // 2: Violet Indigo
    [Color(0xFFF43F5E), Color(0xFFE11D48)], // 3: Sunset Coral
    [Color(0xFFF59E0B), Color(0xFFD97706)], // 4: Amber Gold
  ];

  static List<Color> colorsFor(int index) {
    if (index < 0 || index >= gradients.length) return gradients[0];
    return gradients[index];
  }

  static Color primaryFor(int index) => colorsFor(index).first;
}

class UserProfile {
  static const List<String> statusPresets = [
    'Đang đi học',
    'Chạy xe',
    'Ở quán cà phê',
    'Rảnh rỗi',
  ];

  final String? nickname;
  final int avatarColor;
  final String? avatarPhoto;
  final String? statusText;

  const UserProfile({
    this.nickname,
    this.avatarColor = 0,
    this.avatarPhoto,
    this.statusText,
  });

  String? get cleanStatusText {
    final trimmed = statusText?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  String? get cleanNickname {
    final trimmed = nickname?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  bool get hasPhoto => avatarPhoto != null && avatarPhoto!.isNotEmpty;

  Uint8List? decodePhotoBytes() => decodeDataUri(avatarPhoto);

  static Uint8List? decodeDataUri(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final comma = raw.indexOf(',');
      final payload = comma >= 0 ? raw.substring(comma + 1) : raw;
      return base64Decode(payload);
    } catch (_) {
      return null;
    }
  }

  String displayNameOr(String fallbackId) => cleanNickname ?? fallbackId;

  static String? initialsFrom(String? nickname) {
    final clean = nickname?.trim() ?? '';
    if (clean.isEmpty) return null;
    final parts = clean
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts[parts.length - 2][0]}${parts.last[0]}'.toUpperCase();
    }
    return parts.first
        .substring(0, parts.first.length >= 2 ? 2 : 1)
        .toUpperCase();
  }

  UserProfile copyWith({
    String? nickname,
    int? avatarColor,
    String? avatarPhoto,
    String? statusText,
    bool clearPhoto = false,
    bool clearStatus = false,
  }) {
    return UserProfile(
      nickname: nickname ?? this.nickname,
      avatarColor: avatarColor ?? this.avatarColor,
      avatarPhoto: clearPhoto ? null : (avatarPhoto ?? this.avatarPhoto),
      statusText: clearStatus ? null : (statusText ?? this.statusText),
    );
  }
}
