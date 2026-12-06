import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/telemetry_data.dart';
import '../../models/user_profile.dart';
import '../../services/chat_history_service.dart';
import '../../services/haptic_motion_service.dart';
import 'avatar_badge.dart';
import 'jiro_icons.dart';
import 'tactile_motion.dart';

class QuickAction {
  final String label;
  final IconData icon;
  final String message;

  const QuickAction({
    required this.label,
    required this.icon,
    required this.message,
  });
}

class ChatSheet extends StatefulWidget {
  final List<String> friendIds;
  final String? initialFriendId;
  final Map<String, TelemetryData> friendsTelemetry;
  final Map<String, UserProfile> friendProfiles;
  final bool Function(String targetId, String text, {bool isQuickAction})
      onSendMessage;
  final ValueChanged<String>? onNudgeFriend;
  final VoidCallback? onOpenFriends;

  const ChatSheet({
    super.key,
    required this.friendIds,
    this.initialFriendId,
    this.friendsTelemetry = const {},
    this.friendProfiles = const {},
    required this.onSendMessage,
    this.onNudgeFriend,
    this.onOpenFriends,
  });

  @override
  State<ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends State<ChatSheet> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _msgController = TextEditingController();
  String? _activePeerId;
  String _searchQuery = '';
  double _lastSnap = 0.72;

  static const List<QuickAction> _quickActions = [
    QuickAction(
      label: 'Đang tới nơi',
      icon: Icons.route_outlined,
      message: 'Tôi đang trên đường tới nơi.',
    ),
    QuickAction(
      label: 'Chờ chút nhé',
      icon: Icons.schedule_outlined,
      message: 'Chờ tôi khoảng vài phút nhé.',
    ),
    QuickAction(
      label: 'Vị trí hiện tại',
      icon: Icons.location_on_outlined,
      message: 'Đã cập nhật vị trí trực tiếp trên bản đồ.',
    ),
    QuickAction(
      label: 'Lái xe an toàn',
      icon: Icons.shield_outlined,
      message: 'Đường đông, giữ khoảng cách an toàn nhé.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialFriendId;
    if (initial != null && initial.isNotEmpty) {
      _activePeerId = initial;
      ChatHistoryService.instance.markThreadRead(initial);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _msgController.dispose();
    super.dispose();
  }

  List<String> get _allPeerIds {
    final ids = <String>{
      ...widget.friendIds,
      ...widget.friendsTelemetry.keys,
    };
    return ids.where((id) => id.trim().isNotEmpty).toList();
  }

  String _labelFor(String peerId) {
    final tele = widget.friendsTelemetry[peerId];
    if (tele != null) return tele.displayLabel;
    final prof = widget.friendProfiles[peerId];
    if (prof != null) return prof.displayNameOr(peerId);
    return peerId;
  }

  int _colorFor(String peerId) {
    return widget.friendsTelemetry[peerId]?.avatarColor ??
        widget.friendProfiles[peerId]?.avatarColor ??
        0;
  }

  String? _photoFor(String peerId) {
    return widget.friendProfiles[peerId]?.avatarPhoto;
  }

  void _openThread(String peerId) {
    HapticMotionService.instance.selection();
    ChatHistoryService.instance.markThreadRead(peerId);
    setState(() => _activePeerId = peerId);
  }

  void _sendText(String text, {bool isQuickAction = false}) {
    final peerId = _activePeerId;
    if (peerId == null || peerId.isEmpty) return;
    final clean = text.trim();
    if (clean.isEmpty) return;
    HapticMotionService.instance.vibratePing();
    widget.onSendMessage(peerId, clean, isQuickAction: isQuickAction);
    ChatHistoryService.instance.recordOutgoing(
      peerId: peerId,
      text: clean,
      isQuickAction: isQuickAction,
    );
    _msgController.clear();
  }

  String _formatTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<DraggableScrollableNotification>(
      onNotification: (n) {
        if ((n.extent - 0.50).abs() < 0.02 ||
            (n.extent - 0.72).abs() < 0.02 ||
            (n.extent - 0.92).abs() < 0.02) {
          if ((n.extent - _lastSnap).abs() > 0.12) {
            _lastSnap = n.extent;
            HapticMotionService.instance.vibrateSheetSnap();
          }
        }
        return false;
      },
      child: DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        expand: false,
        snap: true,
        snapSizes: const [0.50, 0.72, 0.92],
        builder: (context, scrollController) {
          return ValueListenableBuilder<int>(
            valueListenable: ChatHistoryService.instance.version,
            builder: (context, _, __) {
              final activePeer = _activePeerId;
              return activePeer == null
                  ? _buildPeerList(context, scrollController)
                  : _buildThreadView(context, scrollController, activePeer);
            },
          );
        },
      ),
    );
  }

  Widget _buildPeerList(
      BuildContext context, ScrollController scrollController) {
    final query = _searchQuery.trim().toLowerCase();
    final peers = _allPeerIds.where((id) {
      if (query.isEmpty) return true;
      return _labelFor(id).toLowerCase().contains(query) ||
          id.toLowerCase().contains(query);
    }).toList();

    return SpatialSheetFrame(
      scrollController: scrollController,
      footer: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: 'Tìm kiếm bạn bè...',
                hintStyle: const TextStyle(
                    fontSize: 13, color: AppColors.textMuted),
                prefixIcon: const Icon(Icons.search_rounded,
                    size: 19, color: AppColors.textMuted),
                filled: true,
                fillColor: const Color(0xFFF1F5F9),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (widget.onOpenFriends != null) ...[
            const SizedBox(width: 10),
            SpringPressButton(
              onTap: () {
                Navigator.pop(context);
                widget.onOpenFriends!();
              },
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Icon(Icons.person_add_alt_1_rounded,
                    color: AppColors.accentBlue, size: 20),
              ),
            ),
          ],
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Trò chuyện',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppTokens.textPrimary,
                  ),
                ),
              ),
              Text(
                '${peers.length} bạn',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.close_rounded,
                    size: 20, color: AppColors.textMuted),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (peers.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEFF6FF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.chat_bubble_outline_rounded,
                        color: AppColors.accentBlue, size: 26),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Chưa có cuộc trò chuyện nào',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Kết bạn qua QR hoặc link mời để nhắn nhanh ngay trên bản đồ.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ],
              ),
            )
          else
            ...peers.map((peerId) {
              final label = _labelFor(peerId);
              final colorIdx = _colorFor(peerId);
              final photo = _photoFor(peerId);
              final tele = widget.friendsTelemetry[peerId];
              final last = ChatHistoryService.instance.lastMessageFor(peerId);
              final unread = ChatHistoryService.instance.unreadFor(peerId);

              final subtitle = last != null
                  ? '${last.isMe ? "Bạn: " : ""}${last.text}'
                  : (tele != null
                      ? 'Đang bật GPS • ${tele.speed.toInt()} km/h'
                      : 'Gửi tin nhắn đầu tiên');

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _openThread(peerId),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: unread > 0
                          ? const Color(0xFFEFF6FF)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: unread > 0
                            ? const Color(0xFF93C5FD)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Row(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            JiroAvatarBadge(
                              nickname: widget.friendsTelemetry[peerId]?.nickname ??
                                  widget.friendProfiles[peerId]?.nickname,
                              avatarColor: colorIdx,
                              avatarPhoto: photo,
                              size: 44,
                              fontSize: 14,
                            ),
                            if (tele != null)
                              Positioned(
                                right: -1,
                                bottom: -1,
                                child: Container(
                                  width: 13,
                                  height: 13,
                                  decoration: BoxDecoration(
                                    color: AppColors.emeraldPulse,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 2),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: AppTokens.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (last != null)
                                    Text(
                                      _formatTime(last.timestamp),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: unread > 0
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: unread > 0
                                            ? AppColors.accentBlue
                                            : AppColors.textMuted,
                                      ),
                                    ),
                                  ),
                                  if (unread > 0)
                                    Container(
                                      margin: const EdgeInsets.only(left: 6),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.accentBlue,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        '$unread',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildThreadView(
      BuildContext context, ScrollController scrollController, String peerId) {
    final label = _labelFor(peerId);
    final colorIdx = _colorFor(peerId);
    final photo = _photoFor(peerId);
    final tele = widget.friendsTelemetry[peerId];
    final messages = ChatHistoryService.instance.messagesFor(peerId);

    return SpatialSheetFrame(
      scrollController: scrollController,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _quickActions.map((action) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => _sendText(action.message, isQuickAction: true),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(action.icon,
                              size: 13, color: AppColors.accentBlue),
                          const SizedBox(width: 5),
                          Text(
                            action.label,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _msgController,
                  onSubmitted: (v) => _sendText(v),
                  style: const TextStyle(fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Nhắn tới $label...',
                    hintStyle: const TextStyle(
                        fontSize: 12.5, color: AppColors.textMuted),
                    filled: true,
                    fillColor: const Color(0xFFF1F5F9),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SpringPressButton(
                onTap: () => _sendText(_msgController.text),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.send_rounded,
                      color: Colors.white, size: 18),
                ),
              ),
            ],
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    size: 18, color: AppColors.textDark),
                onPressed: () => setState(() => _activePeerId = null),
              ),
              JiroAvatarBadge(
                nickname: widget.friendsTelemetry[peerId]?.nickname ??
                    widget.friendProfiles[peerId]?.nickname,
                avatarColor: colorIdx,
                avatarPhoto: photo,
                size: 36,
                fontSize: 12,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                    Text(
                      tele != null
                          ? (tele.speed >= 5
                              ? 'Đang đi ${tele.speed.toInt()} km/h'
                              : 'Đang trực tuyến')
                          : 'Ngoại tuyến',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: tele != null
                            ? AppColors.emeraldPulse
                            : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.onNudgeFriend != null)
                IconButton(
                  tooltip: 'Huých rung',
                  icon: const JiroShockwaveNudgeIcon(
                      color: AppColors.accentBlue, size: 20),
                  onPressed: () => widget.onNudgeFriend!(peerId),
                ),
              IconButton(
                icon: const Icon(Icons.close_rounded,
                    size: 20, color: AppColors.textMuted),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const Divider(height: 16),
          if (messages.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 34),
              child: Text(
                'Gửi tín hiệu nhanh hoặc tin nhắn đầu tiên cho $label.',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
              ),
            )
          else
            ...messages.map((m) {
              final align =
                  m.isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: align,
                  children: [
                    Container(
                      constraints: const BoxConstraints(maxWidth: 280),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 13, vertical: 9),
                      decoration: BoxDecoration(
                        color: m.isMe
                            ? AppColors.accentBlue
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        m.text,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: m.isMe ? Colors.white : AppColors.textDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatTime(m.timestamp),
                      style: const TextStyle(
                          fontSize: 10, color: AppColors.textMuted),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
