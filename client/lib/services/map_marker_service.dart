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
    final sig = '${data.displayLabel}|${data.avatarColor}|${avatarPhoto?.hashCode ?? 0}';
    final imageKey = 'jm_avatar_${data.userId}';

    bool hasIconImage = existing?.fallbackCircle == null;

    if (existing == null || existing.avatarSignature != sig) {
      final pngBytes = await _renderCircularMarkerPng(
        nickname: data.nickname ?? data.userId,
        avatarColor: data.avatarColor,
        avatarPhoto: avatarPhoto,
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
            iconSize: hasIconImage ? 0.50 : null,
            textField: badgeText,
            textOffset: hasIconImage
                ? const Offset(0, 2.3)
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
      iconSize: hasIconImage ? 0.50 : null,
      textField: badgeText,
      fontNames: const ['Noto Sans Regular'],
      textSize: 11.5,
      textColor: '#0F172A',
      textHaloColor: '#FFFFFF',
      textHaloWidth: 2.2,
      textOffset: hasIconImage
          ? const Offset(0, 2.3)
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
  }) async {
    try {
      const double size = 88.0;
      const double center = size / 2;
      const double radius = 36.0;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      // Ambient shadow
      final shadowPaint = Paint()
        ..color = const Color(0x400F172A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      canvas.drawCircle(const Offset(center, center + 3), radius, shadowPaint);

      // White outer border ring
      final borderPaint = Paint()..color = Colors.white;
      canvas.drawCircle(const Offset(center, center), radius + 3.5, borderPaint);

      // Clip inner circle
      canvas.save();
      final clipPath = Path()
        ..addOval(Rect.fromCircle(
            center: const Offset(center, center), radius: radius));
      canvas.clipPath(clipPath);

      final gradColors = AvatarPalette.colorsFor(avatarColor);
      final bgPaint = Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 0),
          const Offset(size, size),
          gradColors,
        );
      canvas.drawCircle(const Offset(center, center), radius, bgPaint);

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
              center: const Offset(center, center), radius: radius);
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
              fontSize: 28,
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(center - tp.width / 2, center - tp.height / 2),
        );
      }
      canvas.restore();

      final picture = recorder.endRecording();
      final image = await picture.toImage(size.toInt(), size.toInt());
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
            iconSize: hasIconImage ? 0.54 : null,
            textField: badgeText,
            textOffset: hasIconImage
                ? const Offset(0, 2.35)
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
      iconSize: 0.54,
      textField: badgeText,
      fontNames: const ['Noto Sans Regular'],
      textSize: 11.5,
      textColor: '#0F172A',
      textHaloColor: '#FFFFFF',
      textHaloWidth: 2.2,
      textOffset: const Offset(0, 2.35),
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
