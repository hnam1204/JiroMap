import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../models/user_profile.dart';

class JiroAvatarBadge extends StatelessWidget {
  final String? nickname;
  final int avatarColor;
  final String? avatarPhoto;
  final double size;
  final double fontSize;
  final Border? border;
  final List<BoxShadow>? boxShadow;

  const JiroAvatarBadge({
    super.key,
    this.nickname,
    this.avatarColor = 0,
    this.avatarPhoto,
    this.size = 44,
    this.fontSize = 14,
    this.border,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final grad = AvatarPalette.colorsFor(avatarColor);
    final initials = UserProfile.initialsFrom(nickname);
    final Uint8List? bytes = UserProfile.decodeDataUri(avatarPhoto);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: grad,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: border,
        boxShadow: boxShadow,
      ),
      child: ClipOval(
        child: bytes != null
            ? Image.memory(
                bytes,
                width: size,
                height: size,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => _fallback(initials),
              )
            : _fallback(initials),
      ),
    );
  }

  Widget _fallback(String? initials) {
    return Center(
      child: initials != null
          ? Text(
              initials,
              style: TextStyle(
                color: Colors.white,
                fontSize: fontSize,
                fontWeight: FontWeight.w900,
              ),
            )
          : Icon(
              Icons.person_rounded,
              color: Colors.white,
              size: size * 0.5,
            ),
      );
  }
}
