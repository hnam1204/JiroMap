import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../models/telemetry_data.dart';
import '../models/user_profile.dart';

class _FriendMarkerHandle {
  Circle? fallbackCircle;
  Symbol symbol;
  String avatarSignature;

  _FriendMarkerHandle({
    this.fallbackCircle,
    required this.symbol,
    required this.avatarSignature,
  });
}

class MapMarkerService {
  Future<void> _updateQueue = Future<void>.value();
  final Map<String, _FriendMarkerHandle> _markers = {};
  _FriendMarkerHandle? _selfMarker;

  static String _hexColorFor(int paletteIndex) {
    final c = AvatarPalette.colorsFor(paletteIndex).first;
    final argb = c.toARGB32() & 0xFFFFFF;
    return '#${argb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  Future<void> updateFriendMarker(
    MapLibreMapController controller,
    TelemetryData data, {
    String? avatarPhoto,
  }) {
    return _enqueue(
        () => _updateFriendMarker(controller, data, avatarPhoto: avatarPhoto));
  }

  static String? staleBadgeForTimestamp(int timestampMs, {DateTime? now}) {
    if (timestampMs <= 0) return null;
    final current = now ?? DateTime.now();
    final mins = current
        .difference(DateTime.fromMillisecondsSinceEpoch(timestampMs))
        .inMinutes;
    if (mins < 2) return null;
    if (mins < 60) return '$mins PHÚT TRƯỚC';
    final hours = mins ~/ 60;
    if (hours < 24) return '$hours GIỜ TRƯỚC';
    return '${hours ~/ 24} NGÀY TRƯỚC';
  }

  Future<void> _updateFriendMarker(
    MapLibreMapController controller,
    TelemetryData data, {
    String? avatarPhoto,
  }) async {
    final pos = LatLng(data.lat, data.lng);
    final existing = _markers[data.userId];
    final hexColor = _hexColorFor(data.avatarColor);
    final badgeText = data.speed >= 5
        ? '${data.displayLabel}\n${data.speed.toInt()} km/h'
        : data.displayLabel;
    final timeBadge = staleBadgeForTimestamp(data.timestamp);
    final sig =
        '${data.displayLabel}|${data.avatarColor}|${avatarPhoto?.hashCode ?? 0}|${timeBadge ?? ''}';
    final imageKey = 'jm_avatar_${data.userId}';

    bool hasIconImage = existing?.fallbackCircle == null;

    if (existing == null || existing.avatarSignature != sig) {
      final pngBytes = await _renderCircularMarkerPng(
        nickname: data.nickname ?? data.userId,
        avatarColor: data.avatarColor,
        avatarPhoto: avatarPhoto,
        timeBadgeText: timeBadge,
        showClockBadge: timeBadge != null,
      );
      if (pngBytes != null) {
        try {
          await controller.addImage(imageKey, pngBytes);
          hasIconImage = true;
        } catch (_) {
          hasIconImage = false;
        }
      } else {
        hasIconImage = false;
      }
    }

    if (existing != null) {
      try {
        existing.avatarSignature = sig;
        if (existing.fallbackCircle != null) {
          await controller.updateCircle(
            existing.fallbackCircle!,
            CircleOptions(geometry: pos, circleColor: hexColor),
          );
        }
        await controller.updateSymbol(
          existing.symbol,
          SymbolOptions(
            geometry: pos,
            iconImage: hasIconImage ? imageKey : null,
            iconSize: hasIconImage ? 0.56 : null,
            iconAnchor: hasIconImage ? 'bottom' : null,
            textField: badgeText,
            textOffset: hasIconImage
                ? const Offset(0, 0.95)
                : const Offset(0, -2.3),
          ),
        );
        return;
      } catch (_) {
        _markers.remove(data.userId);
      }
    }

    Circle? circle;
    if (!hasIconImage) {
      circle = await controller.addCircle(CircleOptions(
        geometry: pos,
        circleColor: hexColor,
        circleRadius: 11.5,
        circleStrokeWidth: 3.2,
        circleStrokeColor: '#FFFFFF',
      ));
    }

    final symbol = await controller.addSymbol(SymbolOptions(
      geometry: pos,
      iconImage: hasIconImage ? imageKey : null,
      iconSize: hasIconImage ? 0.56 : null,
      iconAnchor: hasIconImage ? 'bottom' : null,
      textField: badgeText,
      fontNames: const ['Noto Sans Regular'],
      textSize: 11.5,
      textColor: '#0F172A',
      textHaloColor: '#FFFFFF',
      textHaloWidth: 2.2,
      textOffset: hasIconImage
          ? const Offset(0, 0.95)
          : const Offset(0, -2.3),
    ));

    _markers[data.userId] = _FriendMarkerHandle(
      fallbackCircle: circle,
      symbol: symbol,
      avatarSignature: sig,
    );
  }

  Future<Uint8List?> _renderCircularMarkerPng({
    required String nickname,
    required int avatarColor,
    String? avatarPhoto,
    String? timeBadgeText,
    bool showClockBadge = false,
  }) async {
    try {
      final hasBadge = timeBadgeText != null && timeBadgeText.isNotEmpty;
      final double width = hasBadge ? 176.0 : 98.0;
      final double topOffset = hasBadge ? 34.0 : 4.0;
      const double radius = 34.0;
      const double outerRadius = radius + 4.0;
      const double pointerHeight = 12.0;
      final double centerX = width / 2;
      final double centerY = topOffset + outerRadius + 4.0;
      final double height = centerY + outerRadius + pointerHeight + 4.0;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      // Optional top time pill ("30 PHÚT TRƯỚC")
      if (hasBadge) {
        final badgeTp = TextPainter(
          text: TextSpan(
            text: timeBadgeText,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final pillW = badgeTp.width + 20.0;
        final pillH = badgeTp.height + 10.0;
        final pillRect = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(centerX, pillH / 2 + 2.0),
            width: pillW,
            height: pillH,
          ),
          const Radius.circular(6.0),
        );
        canvas.drawRRect(
          pillRect.shift(const Offset(0, 2)),
          Paint()
            ..color = const Color(0x280F172A)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        canvas.drawRRect(pillRect, Paint()..color = const Color(0xFAFFFFFF));
        badgeTp.paint(
          canvas,
          Offset(centerX - badgeTp.width / 2, 2.0 + (pillH - badgeTp.height) / 2),
        );
      }

      // Pin shadow (circle + bottom tip)
      final shadowPaint = Paint()
        ..color = const Color(0x3D0F172A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      canvas.drawCircle(Offset(centerX, centerY + 3), outerRadius, shadowPaint);

      // White outer pin body + bottom pointer tail
      final tipY = centerY + outerRadius + pointerHeight;
      final pinPath = Path()
        ..addOval(Rect.fromCircle(
            center: Offset(centerX, centerY), radius: outerRadius))
        ..moveTo(centerX - 10.0, centerY + outerRadius - 4.0)
        ..quadraticBezierTo(centerX - 3.0, tipY - 4.0, centerX, tipY)
        ..quadraticBezierTo(
            centerX + 3.0, tipY - 4.0, centerX + 10.0, centerY + outerRadius - 4.0)
        ..close();
      canvas.drawPath(pinPath, Paint()..color = Colors.white);

      // Clip inner circle
      canvas.save();
      final clipPath = Path()
        ..addOval(
            Rect.fromCircle(center: Offset(centerX, centerY), radius: radius));
      canvas.clipPath(clipPath);

      final gradColors = AvatarPalette.colorsFor(avatarColor);
      final bgPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(centerX - radius, centerY - radius),
          Offset(centerX + radius, centerY + radius),
          gradColors,
        );
      canvas.drawCircle(Offset(centerX, centerY), radius, bgPaint);

      bool drewPhoto = false;
      final photoBytes = UserProfile.decodeDataUri(avatarPhoto);
      if (photoBytes != null) {
        try {
          final codec = await ui.instantiateImageCodec(
            photoBytes,
            targetWidth: 80,
            targetHeight: 80,
          );
          final frame = await codec.getNextFrame();
          final img = frame.image;
          final src = Rect.fromLTWH(
              0, 0, img.width.toDouble(), img.height.toDouble());
          final dst = Rect.fromCircle(
              center: Offset(centerX, centerY), radius: radius);
          canvas.drawImageRect(img, src, dst, Paint());
          img.dispose();
          drewPhoto = true;
        } catch (_) {}
      }

      if (!drewPhoto) {
        final initials = UserProfile.initialsFrom(nickname) ?? 'JM';
        final tp = TextPainter(
          text: TextSpan(
            text: initials,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(centerX - tp.width / 2, centerY - tp.height / 2),
        );
      }
      canvas.restore();

      // Optional bottom-right clock badge when stale >= 2 min
      if (showClockBadge) {
        final badgeCenter = Offset(centerX + radius * 0.72, centerY + radius * 0.72);
        canvas.drawCircle(badgeCenter, 12.5, Paint()..color = Colors.white);
        canvas.drawCircle(
            badgeCenter, 10.5, Paint()..color = const Color(0xFF94A3B8));
        final clockPaint = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9
          ..strokeCap = StrokeCap.round;
        canvas.drawCircle(badgeCenter, 6.2, clockPaint);
        canvas.drawLine(badgeCenter, badgeCenter + const Offset(0, -3.5), clockPaint);
        canvas.drawLine(badgeCenter, badgeCenter + const Offset(2.6, 1.5), clockPaint);
      }

      final picture = recorder.endRecording();
      final image = await picture.toImage(width.ceil(), height.ceil());
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<void> clearFriendMarker(MapLibreMapController controller,
      [String? userId]) {
    return _enqueue(() async {
      final targets = userId != null
          ? [if (_markers.containsKey(userId)) userId]
          : _markers.keys.toList();
      for (final id in targets) {
        final handle = _markers.remove(id);
        if (handle == null) continue;
        try {
          if (handle.fallbackCircle != null) {
            await controller.removeCircle(handle.fallbackCircle!);
          }
          await controller.removeSymbol(handle.symbol);
        } catch (_) {}
      }
    });
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final result = _updateQueue.then((_) => operation());
    _updateQueue = result.catchError((_) {});
    return result;
  }

  Future<void> updateSelfMarker(
    MapLibreMapController controller, {
    required double lat,
    required double lng,
    required UserProfile profile,
    required String fallbackId,
    double speedKmh = 0.0,
  }) {
    return _enqueue(() => _updateSelfMarker(
          controller,
          lat: lat,
          lng: lng,
          profile: profile,
          fallbackId: fallbackId,
          speedKmh: speedKmh,
        ));
  }

  Future<void> _updateSelfMarker(
    MapLibreMapController controller, {
    required double lat,
    required double lng,
    required UserProfile profile,
    required String fallbackId,
    required double speedKmh,
  }) async {
    final pos = LatLng(lat, lng);
    final existing = _selfMarker;
    final labelName = profile.displayNameOr('Bạn');
    final badgeText = speedKmh >= 5.0
        ? '$labelName\n${speedKmh.toInt()} km/h'
        : labelName;
    final sig =
        '${profile.displayNameOr(fallbackId)}|${profile.avatarColor}|${profile.avatarPhoto?.hashCode ?? 0}';
    const imageKey = 'jm_avatar_self';

    bool hasIconImage = existing?.fallbackCircle == null;
    if (existing == null || existing.avatarSignature != sig) {
      final pngBytes = await _renderCircularMarkerPng(
        nickname: profile.displayNameOr(fallbackId),
        avatarColor: profile.avatarColor,
        avatarPhoto: profile.avatarPhoto,
      );
      if (pngBytes != null) {
        try {
          await controller.addImage(imageKey, pngBytes);
          hasIconImage = true;
        } catch (_) {
          hasIconImage = false;
        }
      } else {
        hasIconImage = false;
      }
    }

    if (existing != null) {
      try {
        existing.avatarSignature = sig;
        await controller.updateSymbol(
          existing.symbol,
          SymbolOptions(
            geometry: pos,
            iconImage: hasIconImage ? imageKey : null,
            iconSize: hasIconImage ? 0.56 : null,
            iconAnchor: hasIconImage ? 'bottom' : null,
            textField: badgeText,
            textOffset: hasIconImage
                ? const Offset(0, 0.95)
                : const Offset(0, -2.35),
          ),
        );
        return;
      } catch (_) {
        _selfMarker = null;
      }
    }

    if (!hasIconImage) return;
    final symbol = await controller.addSymbol(SymbolOptions(
      geometry: pos,
      iconImage: imageKey,
      iconSize: 0.56,
      iconAnchor: 'bottom',
      textField: badgeText,
      fontNames: const ['Noto Sans Regular'],
      textSize: 11.5,
      textColor: '#0F172A',
      textHaloColor: '#FFFFFF',
      textHaloWidth: 2.2,
      textOffset: const Offset(0, 0.95),
    ));
    _selfMarker = _FriendMarkerHandle(
      symbol: symbol,
      avatarSignature: sig,
    );
  }

  String? friendIdForSymbol(Symbol symbol) {
    for (final entry in _markers.entries) {
      if (entry.value.symbol.id == symbol.id) {
        return entry.key;
      }
    }
    return null;
  }

  void reset() {
    _markers.clear();
    _selfMarker = null;
  }
}
