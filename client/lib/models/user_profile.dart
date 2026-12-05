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
  final String? nickname;
  final int avatarColor;

  const UserProfile({
    this.nickname,
    this.avatarColor = 0,
  });

  String? get cleanNickname {
    final trimmed = nickname?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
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

  UserProfile copyWith({String? nickname, int? avatarColor}) {
    return UserProfile(
      nickname: nickname ?? this.nickname,
      avatarColor: avatarColor ?? this.avatarColor,
    );
  }
}
