import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/app_role.dart';
import '../../models/telemetry_data.dart';
import '../../services/contacts_service.dart';
import '../../services/haptic_motion_service.dart';
import '../../services/huflit_auth_service.dart';
import 'tactile_motion.dart';

class FriendsSheet extends StatefulWidget {
  final String myId;
  final String currentFriendId;
  final String? sessionToken;
  final AppRole role;
  final TelemetryData? friendData;
  final bool backgroundEnabled;
  final bool ghostMode;
  final ValueChanged<String> onSelectFriendId;
  final ValueChanged<String> onSendFriendInvite;
  final ValueChanged<String>? onNudgeFriend;
  final ValueChanged<HuflitCampusSpot>? onFocusCampus;
  final VoidCallback? onRequestHuflitUpgrade;
  final Future<bool> Function(bool enabled) onToggleBackground;
  final ValueChanged<bool> onToggleGhostMode;

  const FriendsSheet({
    super.key,
    required this.myId,
    required this.currentFriendId,
    required this.sessionToken,
    this.role = AppRole.guest,
    required this.friendData,
    required this.backgroundEnabled,
    required this.ghostMode,
    required this.onSelectFriendId,
    required this.onSendFriendInvite,
    this.onNudgeFriend,
    this.onFocusCampus,
    this.onRequestHuflitUpgrade,
    required this.onToggleBackground,
    required this.onToggleGhostMode,
  });

  @override
  State<FriendsSheet> createState() => _FriendsSheetState();
}

class _FriendsSheetState extends State<FriendsSheet> {
  final ContactsDiscoveryService _contactsService = ContactsDiscoveryService();
  final HuflitAuthService _huflitService = HuflitAuthService();
  final ShakeController _huflitLockShake = ShakeController();
  late final TextEditingController _friendIdController;
  final TextEditingController _myPhoneController = TextEditingController();

  bool _loadingContacts = false;
  bool _contactsLoaded = false;
  bool _registeringPhone = false;
  bool _loadingDirectory = false;
  HuflitDirectoryResult? _directory;
  late bool _bgEnabled;
  late bool _ghost;
  String? _statusMessage;
  List<MatchedJiroUser> _matchedUsers = const [];
  List<DeviceContactEntry> _inviteCandidates = const [];

  @override
  void initState() {
    super.initState();
    _friendIdController = TextEditingController(text: widget.currentFriendId);
    _bgEnabled = widget.backgroundEnabled;
    _ghost = widget.ghostMode;
    if (widget.role.isHuflit && widget.sessionToken != null) {
      _loadHuflitDirectory();
    }
  }

  @override
  void dispose() {
    _friendIdController.dispose();
    _myPhoneController.dispose();
    _huflitLockShake.dispose();
    super.dispose();
  }

  Future<void> _loadHuflitDirectory() async {
    if (widget.sessionToken == null || _loadingDirectory) return;
    setState(() => _loadingDirectory = true);
    final res = await _huflitService.fetchDirectory(token: widget.sessionToken!);
    if (!mounted) return;
    setState(() {
      _loadingDirectory = false;
      _directory = res;
    });
  }

  Future<void> _scanContacts() async {
    if (_loadingContacts) return;
    setState(() {
      _loadingContacts = true;
      _statusMessage = null;
    });

    try {
      final granted = await _contactsService.requestPermission();
      if (!granted) {
        if (!mounted) return;
        setState(() {
          _loadingContacts = false;
          _statusMessage =
              'Chưa có quyền Danh bạ. Hãy bật trong Cài đặt khi muốn tìm bạn.';
        });
        return;
      }

      final entries = await _contactsService.loadContacts();
      List<MatchedJiroUser> matches = const [];
      if (widget.sessionToken != null && entries.isNotEmpty) {
        matches = await _contactsService.matchContacts(
          token: widget.sessionToken!,
          entries: entries,
        );
      }

      final matchedHashes = matches.map((m) => m.phoneHash).toSet();
      final unmatched = entries
          .where((e) => !matchedHashes.contains(e.phoneHash))
          .take(15)
          .toList();

      if (!mounted) return;
      setState(() {
        _loadingContacts = false;
        _contactsLoaded = true;
        _matchedUsers = matches;
        _inviteCandidates = unmatched;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingContacts = false;
        _statusMessage = 'Không thể đồng bộ danh bạ: $e';
      });
    }
  }

  Future<void> _linkMyPhone() async {
    final phone = _myPhoneController.text.trim();
    if (phone.isEmpty || widget.sessionToken == null || _registeringPhone) {
      return;
    }
    setState(() => _registeringPhone = true);
    try {
      final ok = await _contactsService.registerMyPhone(
        token: widget.sessionToken!,
        rawPhone: phone,
      );
      if (!mounted) return;
      setState(() {
        _registeringPhone = false;
        _statusMessage = ok
            ? 'Đã liên kết SĐT (mã hóa SHA-256) để bạn bè tìm thấy bạn.'
            : 'Số điện thoại chưa hợp lệ.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _registeringPhone = false;
        _statusMessage = 'Lỗi liên kết SĐT: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final friend = widget.friendData;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: GlassSurface(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 650),
        padding: const EdgeInsets.all(20),
        borderRadius: BorderRadius.circular(28),
        blurSigma: 18,
        tintColor: AppColors.glassSurfaceLight,
        borderColor: Colors.white.withValues(alpha: 0.85),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.accentBlue.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.groups_rounded,
                        color: AppColors.accentBlue, size: 20),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Bạn bè & Quyền riêng tư',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        size: 20, color: AppColors.textMuted),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(height: 18),

              // 1. Trạng thái chia sẻ nền & Ghost mode
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    SwitchListTile.adaptive(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Chia sẻ vị trí nền (Always)',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Tiếp tục cập nhật GPS khi khóa màn hình',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: _bgEnabled,
                      onChanged: (val) async {
                        final actual = await widget.onToggleBackground(val);
                        if (mounted) setState(() => _bgEnabled = actual);
                      },
                    ),
                    const Divider(height: 4),
                    SwitchListTile.adaptive(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Chế độ ẩn danh (Ghost Mode)',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Tạm dừng phát vị trí của bạn cho bạn bè',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: _ghost,
                      onChanged: (val) {
                        HapticMotionService.instance.selection();
                        setState(() => _ghost = val);
                        widget.onToggleGhostMode(val);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 2. Role-Gated Khu vực Sinh viên HUFLIT
              _buildHuflitSection(context),
              const SizedBox(height: 14),

              // 3. Kết nối trực tiếp theo Friend ID
              Text(
                'Mã của bạn (${widget.role.shortBadge}): ${widget.myId}',
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _friendIdController,
                      decoration: InputDecoration(
                        hintText: 'Nhập ID bạn bè (vd: sv_24DH...)',
                        hintStyle: const TextStyle(fontSize: 12),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      final target = _friendIdController.text.trim();
                      if (target.isEmpty) return;
                      widget.onSelectFriendId(target);
                      widget.onSendFriendInvite(target);
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Kết nối',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),

              if (friend != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.radio_button_checked,
                          color: AppColors.emeraldPulse, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${friend.userId} đang online • ${friend.speed.toInt()} km/h • Pin ${friend.battery}%',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (widget.onNudgeFriend != null)
                        TextButton.icon(
                          onPressed: () {
                            widget.onNudgeFriend!(friend.userId);
                          },
                          icon: const Icon(Icons.vibration_rounded, size: 15),
                          label: const Text(
                            'Huých',
                            style: TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w800),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.huflitBlue,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),

              // 4. Liên kết SĐT & Tìm bạn từ Danh bạ (SHA-256)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _myPhoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        hintText: 'SĐT của bạn (tùy chọn)',
                        hintStyle: const TextStyle(fontSize: 12),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _registeringPhone ? null : _linkMyPhone,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      _registeringPhone ? '...' : 'Gắn SĐT',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: _loadingContacts ? null : _scanContacts,
                icon: _loadingContacts
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.contacts_rounded, size: 18),
                label: Text(
                  _loadingContacts
                      ? 'Đang quét danh bạ bảo mật...'
                      : 'Tìm & mời bạn từ Danh bạ',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),

              if (_statusMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _statusMessage!,
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColors.accentBlue),
                ),
              ],

              if (_contactsLoaded) ...[
                const SizedBox(height: 10),
                if (_matchedUsers.isNotEmpty) ...[
                  const Text(
                    'Đang dùng Jiro Map:',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppTokens.textPrimary),
                  ),
                  const SizedBox(height: 6),
                  ..._matchedUsers.map(
                    (user) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 16,
                        backgroundColor: AppColors.emeraldPulse,
                        child: Icon(
                          user.isHuflit ? Icons.school : Icons.person,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                      title: Text(user.fullName ?? user.userId,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: Text(user.userId,
                          style: const TextStyle(fontSize: 11)),
                      trailing: TextButton(
                        onPressed: () {
                          widget.onSelectFriendId(user.userId);
                          widget.onSendFriendInvite(user.userId);
                          Navigator.pop(context);
                        },
                        child: const Text('Kết bạn'),
                      ),
                    ),
                  ),
                ],
                if (_inviteCandidates.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  const Text(
                    'Mời tham gia Jiro Map:',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppTokens.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  ..._inviteCandidates.map(
                    (entry) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        radius: 16,
                        backgroundColor: Color(0xFFE2E8F0),
                        child: Icon(Icons.person_outline,
                            size: 16, color: AppColors.textDark),
                      ),
                      title: Text(entry.displayName,
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700)),
                      subtitle: Text(entry.rawPhone,
                          style: const TextStyle(fontSize: 11)),
                      trailing: TextButton(
                        onPressed: () => _contactsService.inviteFriend(
                          myId: widget.myId,
                          friendName: entry.displayName,
                        ),
                        child: const Text('Mời'),
                      ),
                    ),
                  ),
                ],
                if (_matchedUsers.isEmpty && _inviteCandidates.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Danh bạ chưa có liên hệ hợp lệ nào.',
                      style:
                          TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHuflitSection(BuildContext context) {
    if (!widget.role.isHuflit) {
      return ShakeContainer(
        controller: _huflitLockShake,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            _huflitLockShake.shake(amplitude: 10);
            HapticMotionService.instance.vibrateError();
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.huflitBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.lock_rounded,
                      color: AppColors.huflitBlue, size: 18),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Campus & Danh bạ Sinh viên HUFLIT',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                      Text(
                        'Chỉ mở khi đăng nhập bằng tài khoản sinh viên HUFLIT.',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                if (widget.onRequestHuflitUpgrade != null)
                  TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onRequestHuflitUpgrade!();
                    },
                    child: const Text(
                      'Mở khóa',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.huflitBlue,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final directory = _directory;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBAE6FD)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.school_rounded,
                  size: 17, color: AppColors.huflitBlue),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Campus & Sinh viên HUFLIT',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.huflitBlue,
                  ),
                ),
              ),
              if (_loadingDirectory)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: _loadHuflitDirectory,
                ),
            ],
          ),
          if (directory != null && directory.campuses.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: directory.campuses.map((campus) {
                return ActionChip(
                  avatar: const Icon(Icons.location_on_rounded,
                      size: 14, color: AppColors.huflitBlue),
                  label: Text(
                    campus.shortName,
                    style: const TextStyle(
                        fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFBAE6FD)),
                  onPressed: () {
                    widget.onFocusCampus?.call(campus);
                    Navigator.pop(context);
                  },
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 8),
          if (directory == null || !directory.allowed)
            Text(
              directory?.error ?? 'Đang tải danh sách sinh viên HUFLIT...',
              style:
                  const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            )
          else if (directory.students.isEmpty)
            const Text(
              'Chưa có sinh viên HUFLIT khác đang trực tuyến lúc này.',
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            )
          else
            ...directory.students.take(6).map(
                  (peer) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 15,
                      backgroundColor: peer.online
                          ? AppColors.emeraldPulse
                          : AppColors.huflitBlue,
                      child: const Icon(Icons.school_rounded,
                          size: 15, color: Colors.white),
                    ),
                    title: Text(
                      peer.fullName,
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${peer.studentId} • ${peer.online ? "Đang online" : "Gần đây"}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        if (widget.onNudgeFriend != null && peer.online)
                          IconButton(
                            icon: const Icon(Icons.vibration_rounded,
                                size: 17, color: AppColors.huflitBlue),
                            tooltip: 'Huých rung máy',
                            onPressed: () =>
                                widget.onNudgeFriend!(peer.userId),
                          ),
                        TextButton(
                          onPressed: () {
                            widget.onSelectFriendId(peer.userId);
                            widget.onSendFriendInvite(peer.userId);
                            Navigator.pop(context);
                          },
                          child: const Text('Kết nối',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}
