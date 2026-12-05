import 'package:flutter/material.dart';

class AppColors {
  // Brand & High-Tech Core Palette
  static const Color primary = Color(0xFF0F172A); // Dark Slate Obsidian
  static const Color surfaceMatte = Color(0xFF1E293B); // Matte Slate
  static const Color accentBlue = Color(0xFF0284C7); // Electric Hyper Blue
  static const Color huflitBlue = Color(0xFF005AAB); // HUFLIT Campus Blue
  static const Color huflitGlow = Color(0xFF38BDF8); // Verified Sky Halo
  static const Color iceCyan = Color(0xFF06B6D4); // Neon Ice Cyan
  static const Color emeraldPulse = Color(0xFF10B981); // Emerald Active Beacon
  static const Color roseAlert = Color(0xFFF43F5E); // Crimson Rose

  // Status Indicators
  static const Color online = Color(0xFF10B981);
  static const Color offline = Color(0xFF64748B);
  static const Color driving = Color(0xFF0284C7);
  static const Color speeding = Color(0xFFF43F5E);

  // Glassmorphic Surfaces
  static const Color glassSurfaceLight = Color(0xF2FFFFFF); // Frosted 95% White
  static const Color glassSurfaceDark = Color(0xE60F172A); // Frosted 90% Obsidian
  static const Color glassBorderLight = Color(0x1F0F172A); // 12% Slate Border
  static const Color glassBorderDark = Color(0x26FFFFFF); // 15% White Rim
  static const Color ambientShadow = Color(0x18000000); // Smooth Ambient Shadow

  // Deprecated Aliases for Backward Compatibility
  static const Color surfaceLight = glassSurfaceLight;
  static const Color surfaceDark = glassSurfaceDark;
  static const Color borderLight = glassBorderLight;
  static const Color borderDark = glassBorderDark;
  static const Color shadowColor = ambientShadow;
  static const Color iceBlue = iceCyan;

  // Typography
  static const Color textDark = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textWhite = Color(0xFFF8FAFC);
}
