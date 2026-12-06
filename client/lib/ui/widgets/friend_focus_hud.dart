import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../models/telemetry_data.dart';
import 'avatar_badge.dart';
import 'tactile_motion.dart';

class _ReactionPreset {
  final String emoji;
  final String label;

  const _ReactionPreset(this.emoji, this.label);
}

class FriendFocusHud extends StatefulWidget {
  final TelemetryData data;
  final String? avatarPhoto;
  final double? myLat;
  final double? myLng;
  final bool darkMode;
  final VoidCallback onClose;
  final VoidCallback onNudge;
  final VoidCallback onOpenChat;
  final VoidCallback onFocusCamera;
  final Future<bool> Function(String text)? onSendQuickMessage;
  final void Function(String emoji, String label)? onSendReaction;

  const FriendFocusHud({
    super.key,
    required this.data,
    this.avatarPhoto,
    this.myLat,
    this.myLng,
    this.darkMode = false,
    required this.onClose,
    required this.onNudge,
    required this.onOpenChat,
    required this.onFocusCamera,
    this.onSendQuickMessage,
    this.onSendReaction,
  });

  static String formatRelativeTime(int timestampMs, {DateTime? now}) {
    if (timestampMs <= 0) return 'Vừa cập nhật';
    final current = now ?? DateTime.now();
    final updated = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final diff = current.difference(updated);
    if (diff.isNegative || diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    return '${diff.inDays} ngày trước';
  }

  static (String value, String unit) formatDistanceParts(double meters) {
    if (!meters.isFinite || meters < 0) return ('--', 'km');
    if (meters < 1000) {
      return (meters.round().toString(), 'm');
    }
    final km = (meters / 1000).toStringAsFixed(1).replaceAll('.', ',');
    return (km, 'km');
  }

  static String formatDistance(double meters) {
    final (value, unit) = formatDistanceParts(meters);
    return '$value $unit';
  }

  @override
  State<FriendFocusHud> createState() => _FriendFocusHudState();
}

class _FriendFocusHudState extends State<FriendFocusHud> {
  static const List<_ReactionPreset> _reactions = [
    _ReactionPreset('❤️', 'Trái tim'),
    _ReactionPreset('🔥', 'Fire'),
    _ReactionPreset('👍', 'Yessssss'),
    _ReactionPreset('💩', 'Poop'),
    _ReactionPreset('👀', 'Đôi mắt'),
    _ReactionPreset('😭', 'Cry cry'),
    _ReactionPreset('👋', 'Hello!'),
    _ReactionPreset('🧋', 'Đồ uống?'),
  ];

  final TextEditingController _msgController = TextEditingController();
  bool _sending = false;
  String? _burstEmoji;
  int _burstSeq = 0;

  @override
  void dispose() {
    _msgController.dispose();
    super.dispose();
  }

  Future<void> _submitQuickMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty || _sending) return;
    final sender = widget.onSendQuickMessage;
    if (sender == null) {
      widget.onOpenChat();
      return;
    }
    setState(() => _sending = true);
    final ok = await sender(text);
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (ok) _msgController.clear();
    });
    if (ok) {
      FocusScope.of(context).unfocus();
    }
  }

  void _triggerReaction(_ReactionPreset item) {
    setState(() {
      _burstEmoji = item.emoji;
      _burstSeq++;
    });
    widget.onSendReaction?.call(item.emoji, item.label);
    final seq = _burstSeq;
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted && _burstSeq == seq) {
        setState(() => _burstEmoji = null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.of(context).padding.top;
    final safeBottom = MediaQuery.of(context).padding.bottom;
    final keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;
    final data = widget.data;
    final hasStatus =
        data.statusText != null && data.statusText!.trim().isNotEmpty;
    final headline = hasStatus ? data.statusText!.trim() : data.displayLabel;
    final timeLabel = FriendFocusHud.formatRelativeTime(data.timestamp);
    final isMoving = data.speed >= 4.0;
    final fg = widget.darkMode ? AppTokens.textWhite : AppColors.textDark;
    final muted =
        widget.darkMode ? AppTokens.textWhiteMuted : AppColors.textMuted;

    double? distanceMeters;
    double? bearingDeg;
    if (widget.myLat != null && widget.myLng != null) {
      distanceMeters = Geolocator.distanceBetween(
        widget.myLat!,
        widget.myLng!,
        data.lat,
        data.lng,
      );
      bearingDeg = Geolocator.bearingBetween(
        widget.myLat!,
        widget.myLng!,
        data.lat,
        data.lng,
      );
    }

    return Stack(
      children: [
        // Top Focus Header (Bump-style status + relative time + avatar + close)
        Positioned(
          top: safeTop + 10,
          left: 16,
          right: 16,
          child: GlassSurface(
            borderRadius: const BorderRadius.all(Radius.circular(24)),
            blurSigma: 16,
            darkMode: widget.darkMode,
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              headline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: fg,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  AppColors.accentBlue.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.schedule_rounded,
                                  size: 11,
                                  color: AppColors.accentBlue,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  timeLabel,
                                  style: const TextStyle(
                                    color: AppColors.accentBlue,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (hasStatus) ...[
                            Flexible(
                              child: Text(
                                data.displayLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: fg,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(' • ',
                                style: TextStyle(color: muted, fontSize: 12)),
                          ],
                          Icon(
                            Icons.speed_rounded,
                            size: 13,
                            color: isMoving ? AppColors.emeraldPulse : muted,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            Formatters.formatSpeed(data.speed),
                            style: TextStyle(
                              color: isMoving ? AppColors.emeraldPulse : muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            data.battery <= 15
                                ? ' • Pin yếu ${data.battery}%'
                                : ' • ${data.battery}% pin',
                            style: TextStyle(
                              color: data.battery <= 15
                                  ? AppColors.roseAlert
                                  : muted,
                              fontSize: 12,
                              fontWeight: data.battery <= 15
                                  ? FontWeight.w800
                                  : FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: widget.onFocusCamera,
                  child: RadarPulseRing(
                    size: 46,
                    color:
                        isMoving ? AppColors.emeraldPulse : AppColors.accentBlue,
                    child: JiroAvatarBadge(
                      nickname: data.nickname,
                      avatarColor: data.avatarColor,
                      avatarPhoto: widget.avatarPhoto,
                      size: 38,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                SpringPressButton(
                  pressedScale: 0.88,
                  onTap: widget.onClose,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: widget.darkMode
                          ? const Color(0x26FFFFFF)
                          : const Color(0x140F172A),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.close_rounded, size: 18, color: fg),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Floating Emoji Reaction Burst
        if (_burstEmoji != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: math.max(safeBottom + 16, keyboardBottom + 10) + 196,
            child: IgnorePointer(
              child: Center(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey<int>(_burstSeq),
                  tween: Tween<double>(begin: 0.5, end: 1.35),
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.elasticOut,
                  builder: (context, scale, child) {
                    return Transform.scale(scale: scale, child: child);
                  },
                  child: Text(
                    _burstEmoji!,
                    style: const TextStyle(fontSize: 52),
                  ),
                ),
              ),
            ),
          ),

        // Bottom Focus Interaction Dock (Compass Dial + Quick Chat + 2x4 Reactions)
        Positioned(
          left: 14,
          right: 14,
          bottom: math.max(safeBottom + 14, keyboardBottom + 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _DistanceCompassDial(
                    distanceMeters: distanceMeters,
                    bearingDeg: bearingDeg,
                    darkMode: widget.darkMode,
                    onTap: widget.onFocusCamera,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GlassSurface(
                      borderRadius: const BorderRadius.all(Radius.circular(24)),
                      blurSigma: 16,
                      darkMode: widget.darkMode,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _msgController,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _submitQuickMessage(),
                              style: TextStyle(
                                color: fg,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                hintText: 'Tin nhắn',
                                hintStyle: TextStyle(
                                  color: muted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          if (_sending)
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              icon: const Icon(
                                Icons.send_rounded,
                                size: 19,
                                color: AppColors.accentBlue,
                              ),
                              onPressed: _submitQuickMessage,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SpringPressButton(
                    pressedScale: 0.9,
                    onTap: widget.onNudge,
                    child: GlassSurface(
                      borderRadius: const BorderRadius.all(Radius.circular(999)),
                      blurSigma: 16,
                      darkMode: widget.darkMode,
                      padding: const EdgeInsets.all(13),
                      child: const Icon(
                        Icons.vibration_rounded,
                        size: 20,
                        color: AppColors.accentBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SpringPressButton(
                    pressedScale: 0.9,
                    onTap: widget.onOpenChat,
                    child: GlassSurface(
                      borderRadius: const BorderRadius.all(Radius.circular(999)),
                      blurSigma: 16,
                      darkMode: widget.darkMode,
                      padding: const EdgeInsets.all(13),
                      child: Icon(
                        Icons.forum_outlined,
                        size: 20,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
              if (keyboardBottom < 40) ...[
                const SizedBox(height: 10),
                GlassSurface(
                  borderRadius: const BorderRadius.all(Radius.circular(24)),
                  blurSigma: 16,
                  darkMode: widget.darkMode,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ReactionRow(
                        items: _reactions.sublist(0, 4),
                        textColor: fg,
                        onTap: _triggerReaction,
                      ),
                      const SizedBox(height: 8),
                      _ReactionRow(
                        items: _reactions.sublist(4, 8),
                        textColor: fg,
                        onTap: _triggerReaction,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DistanceCompassDial extends StatelessWidget {
  final double? distanceMeters;
  final double? bearingDeg;
  final bool darkMode;
  final VoidCallback onTap;

  const _DistanceCompassDial({
    required this.distanceMeters,
    required this.bearingDeg,
    required this.darkMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final (value, unit) = distanceMeters != null
        ? FriendFocusHud.formatDistanceParts(distanceMeters!)
        : ('--', 'km');
    final fg = darkMode ? AppTokens.textWhite : AppColors.textDark;
    final muted = darkMode ? AppTokens.textWhiteMuted : AppColors.textMuted;

    return SpringPressButton(
      pressedScale: 0.92,
      onTap: onTap,
      child: Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          color: darkMode ? const Color(0xCC0F172A) : const Color(0xF5FFFFFF),
          shape: BoxShape.circle,
          border: Border.all(
            color: darkMode
                ? const Color(0x33FFFFFF)
                : const Color(0x260F172A),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x240F172A),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (bearingDeg != null)
              Transform.rotate(
                angle: bearingDeg! * math.pi / 180.0,
                child: const Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: EdgeInsets.only(top: 3),
                    child: Icon(
                      Icons.navigation_rounded,
                      size: 11,
                      color: AppColors.accentBlue,
                    ),
                  ),
                ),
              ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    color: fg,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                  ),
                ),
                Text(
                  unit,
                  style: TextStyle(
                    color: muted,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReactionRow extends StatelessWidget {
  final List<_ReactionPreset> items;
  final Color textColor;
  final ValueChanged<_ReactionPreset> onTap;

  const _ReactionRow({
    required this.items,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: items
          .map(
            (item) => Expanded(
              child: SpringPressButton(
                pressedScale: 0.84,
                onTap: () => onTap(item),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.emoji,
                        style: const TextStyle(fontSize: 28, height: 1.1),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}
