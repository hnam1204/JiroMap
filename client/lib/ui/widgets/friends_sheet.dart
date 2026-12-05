import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/telemetry_data.dart';
import '../../models/user_profile.dart';
import '../../services/contacts_service.dart';
import '../../services/friend_invite_service.dart';
import '../../services/haptic_motion_service.dart';
import 'qr_scanner_dialog.dart';
import 'tactile_motion.dart';

class FriendsSheet extends StatefulWidget {
  final String myId;
  final String currentFriendId;
  final String? sessionToken;
  final List<String> mutualFriendIds;
  final Map<String, TelemetryData> friendsTelemetry;
  final Map<String, UserProfile> friendProfiles;
  final ValueChanged<String> onSelectFriendId;
  final ValueChanged<String>? onNudgeFriend;
  final Future<AcceptInviteResult> Function(String rawCodeOrUrl)
      onAcceptInviteCode;
  final Future<void> Function(String friendId) onRemoveFriend;

  const FriendsSheet({
    super.key,
    required this.myId,
    required this.currentFriendId,
    required this.sessionToken,
    this.mutualFriendIds = const [],
    this.friendsTelemetry = const {},
    this.friendProfiles = const {},
    required this.onSelectFriendId,
    this.onNudgeFriend,
    required this.onAcceptInviteCode,
    required this.onRemoveFriend,
  });

  @override
  State<FriendsSheet> createState() => _FriendsSheetState();
}

class _FriendsSheetState extends State<FriendsSheet> {
  final FriendInviteService _inviteService = FriendInviteService();
  final ContactsDiscoveryService _contactsService = ContactsDiscoveryService();
  final TextEditingController _codeInputController = TextEditingController();
  final ShakeController _codeErrorShake = ShakeController();

  FriendInviteBundle? _inviteBundle;
  bool _loadingInvite = true;
  bool _submittingCode = false;
  String? _statusMessage;
  bool _statusIsError = false;
  late List<String> _friendIds;

  bool _loadingContacts = false;
  bool _contactsLoaded = false;
  List<MatchedJiroUser> _matchedUsers = const [];

  @override
  void initState() {
    super.initState();
    _friendIds = List<String>.from(widget.mutualFriendIds);
    _loadInvite();
  }

  @override
  void dispose() {
    _codeInputController.dispose();
    _codeErrorShake.dispose();
    super.dispose();
  }

  Future<void> _loadInvite({bool regenerate = false}) async {
    final token = widget.sessionToken;
    if (token == null || token.isEmpty) {
      if (mounted) setState(() => _loadingInvite = false);
      return;
    }
    setState(() => _loadingInvite = true);
    try {
      final bundle = await _inviteService.fetchMyInvite(
        token: token,
        regenerate: regenerate,
      );
      if (!mounted) return;
      setState(() {
        _loadingInvite = false;
        if (bundle != null) {
          _inviteBundle = bundle;
          if (bundle.friendIds.isNotEmpty) {
            _friendIds = bundle.friendIds;
          }
        }
      });
    } catch (_) {
      if (mounted) setState(() => _loadingInvite = false);
    }
  }

  Future<void> _copyInviteLink() async {
    final bundle = _inviteBundle;
    if (bundle == null) return;
    await Clipboard.setData(ClipboardData(text: bundle.inviteUrl));
    await HapticMotionService.instance.selection();
    if (!mounted) return;
    setState(() {
      _statusMessage = 'Đã sao chép liên kết kết bạn (${bundle.code}).';
      _statusIsError = false;
    });
  }

  Future<void> _shareInviteLink() async {
    final bundle = _inviteBundle;
    if (bundle == null) return;
    await HapticMotionService.instance.selection();
    await SharePlus.instance.share(
      ShareParams(
        subject: 'Kết bạn trên Jiro Map',
        text:
            'Kết bạn với tôi trên Jiro Map qua liên kết: ${bundle.inviteUrl}\nHoặc nhập mã mời: ${bundle.code}',
      ),
    );
  }

  Future<void> _openQrScanner() async {
    await HapticMotionService.instance.selection();
    if (!mounted) return;
    final scannedCode = await showSpringDialog<String>(
      context: context,
      builder: (_) => const QrScannerDialog(),
    );
    if (scannedCode != null && mounted) {
      _codeInputController.text = scannedCode;
      await _submitCode(scannedCode);
    }
  }

  Future<void> _submitCode([String? overrideRaw]) async {
    final raw = (overrideRaw ?? _codeInputController.text).trim();
    if (raw.isEmpty || _submittingCode) {
      _codeErrorShake.shake(amplitude: 10);
      await HapticMotionService.instance.vibrateError();
      return;
    }
    setState(() {
      _submittingCode = true;
      _statusMessage = null;
      _statusIsError = false;
    });
    final res = await widget.onAcceptInviteCode(raw);
    if (!mounted) return;
    if (res.ok) {
      await HapticMotionService.instance.vibrateSuccess();
      if (!mounted) return;
      _codeInputController.clear();
      setState(() {
        _submittingCode = false;
        if (res.friendIds.isNotEmpty) _friendIds = res.friendIds;
        _statusMessage = 'Đã kết bạn 2 chiều với ${res.friendId}!';
        _statusIsError = false;
      });
    } else {
      _codeErrorShake.shake(amplitude: 12);
      await HapticMotionService.instance.vibrateError();
      if (!mounted) return;
      setState(() {
        _submittingCode = false;
        _statusMessage = res.error ?? 'Mã mời không hợp lệ.';
        _statusIsError = true;
      });
    }
  }

  Future<void> _scanContacts() async {
    if (_loadingContacts) return;
    setState(() {
      _loadingContacts = true;
      _statusMessage = null;
      _statusIsError = false;
    });
    try {
      final granted = await _contactsService.requestPermission();
      if (!granted) {
        if (!mounted) return;
        setState(() {
          _loadingContacts = false;
          _statusMessage = 'Chưa có quyền Danh bạ.';
          _statusIsError = true;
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
      if (!mounted) return;
      setState(() {
        _loadingContacts = false;
        _contactsLoaded = true;
        _matchedUsers = matches;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingContacts = false;
        _statusMessage = 'Không thể quét danh bạ: $e';
        _statusIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bundle = _inviteBundle;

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
                    child: const Icon(Icons.qr_code_2_rounded,
                        color: AppColors.accentBlue, size: 20),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Kết bạn & Mã QR',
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

              // 1. Auto-generated QR + Invite Link Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E3A5F)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: _loadingInvite
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        ),
                      )
                    : bundle == null
                        ? Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Chưa kết nối máy chủ để tạo mã QR.',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 12.5),
                                ),
                              ),
                              TextButton(
                                onPressed: () => _loadInvite(),
                                child: const Text('Thử lại',
                                    style: TextStyle(color: AppColors.skyGlow)),
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: QrImageView(
                                  data: bundle.inviteUrl,
                                  size: 98,
                                  padding: EdgeInsets.zero,
                                  backgroundColor: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Text(
                                          'MÃ KẾT BẠN',
                                          style: TextStyle(
                                            color: AppColors.skyGlow,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.9,
                                          ),
                                        ),
                                        const Spacer(),
                                        InkWell(
                                          onTap: () =>
                                              _loadInvite(regenerate: true),
                                          child: const Icon(
                                              Icons.refresh_rounded,
                                              size: 16,
                                              color: Colors.white70),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    SelectableText(
                                      bundle.code,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 19,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed: _copyInviteLink,
                                            icon: const Icon(
                                                Icons.copy_rounded,
                                                size: 14),
                                            label: const Text('Sao chép',
                                                style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight:
                                                        FontWeight.w800)),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  Colors.white.withValues(alpha: 0.16),
                                              foregroundColor: Colors.white,
                                              elevation: 0,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 8),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12)),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed: _shareInviteLink,
                                            icon: const Icon(
                                                Icons.ios_share_rounded,
                                                size: 14),
                                            label: const Text('Gửi link',
                                                style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight:
                                                        FontWeight.w800)),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.accentBlue,
                                              foregroundColor: Colors.white,
                                              elevation: 0,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 8),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12)),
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
              const SizedBox(height: 12),

              // 2. Scan QR & Paste Code / Link
              SpringPressButton(
                pressedScale: 0.96,
                onTap: _openQrScanner,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.qr_code_scanner_rounded,
                          color: AppColors.skyGlow, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Quét mã QR để kết bạn ngay',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ShakeContainer(
                controller: _codeErrorShake,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _codeInputController,
                        textCapitalization: TextCapitalization.characters,
                        onSubmitted: (_) => _submitCode(),
                        decoration: InputDecoration(
                          hintText: 'Hoặc dán link / mã JM-XXXXXX',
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
                      onPressed: _submittingCode ? null : () => _submitCode(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _submittingCode
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Kết bạn',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),

              if (_statusMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _statusMessage!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _statusIsError
                        ? AppColors.roseAlert
                        : AppColors.emeraldPulse,
                  ),
                ),
              ],
              const SizedBox(height: 14),

              // 3. Mutual Friends List
              Row(
                children: [
                  Text(
                    'Bạn bè đã kết nối (${_friendIds.length})',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppTokens.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (_friendIds.isEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Text(
                    'Chưa có bạn bè nào. Gửi link mời hoặc quét QR của nhau để thấy vị trí ngay.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                )
              else
                ..._friendIds.map((fid) {
                  final data = widget.friendsTelemetry[fid];
                  final profile = widget.friendProfiles[fid];
                  final label = data?.displayLabel ??
                      profile?.displayNameOr(fid) ??
                      fid;
                  final colorIndex =
                      data?.avatarColor ?? profile?.avatarColor ?? 0;
                  final initials =
                      UserProfile.initialsFrom(data?.nickname ?? profile?.nickname);
                  final grad = AvatarPalette.colorsFor(colorIndex);
                  final isSelected = fid == widget.currentFriendId;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFEFF6FF)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF93C5FD)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: ListTile(
                      dense: true,
                      onTap: () {
                        widget.onSelectFriendId(fid);
                        Navigator.pop(context);
                      },
                      leading: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: grad),
                          border: Border.all(
                            color: data != null
                                ? AppColors.emeraldPulse
                                : Colors.transparent,
                            width: 1.8,
                          ),
                        ),
                        child: Center(
                          child: initials != null
                              ? Text(
                                  initials,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800),
                                )
                              : const Icon(Icons.person_rounded,
                                  size: 16, color: Colors.white),
                        ),
                      ),
                      title: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        data != null
                            ? '${data.speed.toInt()} km/h • Pin ${data.battery}%'
                            : 'Chờ tín hiệu vị trí',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.onNudgeFriend != null)
                            IconButton(
                              tooltip: 'Huých rung',
                              icon: const Icon(Icons.vibration_rounded,
                                  size: 18, color: AppColors.accentBlue),
                              onPressed: () => widget.onNudgeFriend!(fid),
                            ),
                          IconButton(
                            tooltip: 'Xóa bạn',
                            icon: const Icon(Icons.person_remove_outlined,
                                size: 17, color: AppColors.textMuted),
                            onPressed: () async {
                              await widget.onRemoveFriend(fid);
                              if (mounted) {
                                setState(() => _friendIds.remove(fid));
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }),

              const SizedBox(height: 8),
              // 4. Optional Contacts lookup
              TextButton.icon(
                onPressed: _loadingContacts ? null : _scanContacts,
                icon: _loadingContacts
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.contacts_outlined, size: 16),
                label: Text(
                  _loadingContacts
                      ? 'Đang kiểm tra danh bạ...'
                      : 'Tìm bạn qua danh bạ SĐT',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              if (_contactsLoaded && _matchedUsers.isNotEmpty)
                ..._matchedUsers.map(
                  (u) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      radius: 14,
                      backgroundColor: AppColors.emeraldPulse,
                      child: Icon(Icons.person, color: Colors.white, size: 14),
                    ),
                    title: Text(u.userId,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                    trailing: TextButton(
                      onPressed: () {
                        widget.onSelectFriendId(u.userId);
                        Navigator.pop(context);
                      },
                      child: const Text('Xem'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
