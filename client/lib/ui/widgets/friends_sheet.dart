import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/telemetry_data.dart';
import '../../services/contacts_service.dart';

class FriendsSheet extends StatefulWidget {
  final String myId;
  final String currentFriendId;
  final String? sessionToken;
  final TelemetryData? friendData;
  final bool backgroundEnabled;
  final bool ghostMode;
  final ValueChanged<String> onSelectFriendId;
  final ValueChanged<String> onSendFriendInvite;
  final Future<bool> Function(bool enabled) onToggleBackground;
  final ValueChanged<bool> onToggleGhostMode;

  const FriendsSheet({
    super.key,
    required this.myId,
    required this.currentFriendId,
    required this.sessionToken,
    required this.friendData,
    required this.backgroundEnabled,
    required this.ghostMode,
    required this.onSelectFriendId,
    required this.onSendFriendInvite,
    required this.onToggleBackground,
    required this.onToggleGhostMode,
  });

  @override
  State<FriendsSheet> createState() => _FriendsSheetState();
}

class _FriendsSheetState extends State<FriendsSheet> {
  final ContactsDiscoveryService _contactsService = ContactsDiscoveryService();
  late final TextEditingController _friendIdController;
  final TextEditingController _myPhoneController = TextEditingController();

  bool _loadingContacts = false;
  bool _contactsLoaded = false;
  bool _registeringPhone = false;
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
  }

  @override
  void dispose() {
    _friendIdController.dispose();
    _myPhoneController.dispose();
    super.dispose();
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
      child: Container(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 620),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.glassSurfaceLight,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.glassBorderLight, width: 1),
          boxShadow: const [
            BoxShadow(
              color: AppColors.ambientShadow,
              blurRadius: 28,
              offset: Offset(0, 10),
            ),
          ],
        ),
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
                        setState(() => _ghost = val);
                        widget.onToggleGhostMode(val);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 2. Kết nối trực tiếp theo Friend ID
              Text(
                'Mã của bạn: ${widget.myId}',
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
                        hintText: 'Nhập ID bạn bè (vd: sv_21DH...)',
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
                          '${friend.userId} đang trực tuyến • ${friend.speed.toInt()} km/h • Pin ${friend.battery}%',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),

              // 3. Liên kết SĐT & Tìm bạn từ Danh bạ (SHA-256)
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
}
