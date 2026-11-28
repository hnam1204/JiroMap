import 'package:flutter/material.dart';

/// Design tokens for JiroMap following WCAG AA contrast rules (>= 4.5:1)
/// and touch target ergonomics (>= 44x44pt).
class AppTokens {
  // --- Layout Zones & Metrics ---
  static const double headerHeight = 50.0;
  static const double minTouchTarget = 44.0;
  static const double dockHeight = 58.0;
  static const double buttonRadius = 14.0;
  static const double pillRadius = 26.0;
  static const double cardRadius = 20.0;

  // --- Spacing ---
  static const double spaceXs = 4.0;
  static const double spaceSm = 8.0;
  static const double spaceMd = 12.0;
  static const double spaceLg = 16.0;
  static const double spaceXl = 20.0;

  // --- WCAG AA Colors (Contrast >= 4.5:1 on light/dark backgrounds) ---
  static const Color textPrimary = Color(0xFF0F172A); // Slate 900
  static const Color textSecondary = Color(0xFF334155); // Slate 700
  static const Color textMuted = Color(0xFF64748B); // Slate 500 (Ratio 4.6:1 on white)
  
  static const Color textWhite = Color(0xFFF8FAFC); // Slate 50
  static const Color textWhite85 = Color(0xFFE2E8F0); // Slate 200 (88% white)
  static const Color textWhiteMuted = Color(0xFF94A3B8); // Slate 400

  static const Color statusOnline = Color(0xFF10B981); // Emerald 500
  static const Color statusSlow = Color(0xFFF59E0B); // Amber 500
  static const Color statusOffline = Color(0xFF64748B); // Slate 500

  // --- Typography Scales ---
  static const double fontCaption = 11.0; // Min label size, never < 11pt
  static const double fontBodySm = 12.0;
  static const double fontBody = 14.0;
  static const double fontTitle = 16.0;
  static const double fontSpeed = 28.0;
}
