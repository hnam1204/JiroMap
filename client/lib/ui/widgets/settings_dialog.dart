import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/app_colors.dart';
import '../../models/app_update_info.dart';
import '../../models/connection_config.dart';
import '../../models/user_profile.dart';
import '../../services/app_update_service.dart';
import '../../services/contacts_service.dart';
import '../../services/haptic_motion_service.dart';
import '../../services/location_service.dart';
import '../../services/notification_permission_service.dart';
import '../../services/profile_service.dart';
import 'avatar_badge.dart';
import 'tactile_motion.dart';

class SettingsDialog extends StatefulWidget {
  final ConnectionConfig config;
  final UserProfile profile;
  final String? inviteCode;
  final bool darkMode;
  final Future<void> Function(UserProfile newProfile)? onSaveProfile;
  final Function(ConnectionConfig newConfig) onSave;

  const SettingsDialog({
    super.key,
    required this.config,
    this.profile = const UserProfile(),
    this.inviteCode,
    this.darkMode = false,
    this.onSaveProfile,
    required this.onSave,
  });

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog>
    with WidgetsBindingObserver {
  final _updateService = AppUpdateService();
  final _locationService = LocationService();
  final _notifService = NotificationPermissionService();
  final _contactsService = ContactsDiscoveryService();

  late final TextEditingController _nicknameController;
  late final TextEditingController _myIdController;
  late final TextEditingController _friendIdController;
  late final TextEditingController _serverController;

  late int _selectedColor;
  String? _avatarPhoto;
  String? _statusText;
  bool _savingProfile = false;
  bool _profileSynced = false;
  bool _showDevConfig = false;
  int _versionTapCount = 0;
  Timer? _nicknameDebounce;
  late Future<AppUpdateSnapshot> _updateFuture;

  LocationPermission _locPermission = LocationPermission.denied;
  bool _locServiceEnabled = true;
  bool _preciseLocation = true;
  NotificationPermissionState _notifStatus = NotificationPermissionState.denied;
  bool _contactsGranted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedColor = widget.profile.avatarColor;
    _avatarPhoto = widget.profile.avatarPhoto;
    _statusText = widget.profile.cleanStatusText;
    _nicknameController =
        TextEditingController(text: widget.profile.nickname ?? '');
    _myIdController = TextEditingController(text: widget.config.myId);
    _friendIdController = TextEditingController(text: widget.config.friendId);
    _serverController = TextEditingController(text: widget.config.serverUrl);
    _updateFuture = _updateService.checkAll();
    unawaited(_refreshPermissions());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nicknameDebounce?.cancel();
    _nicknameController.dispose();
    _myIdController.dispose();
    _friendIdController.dispose();
    _serverController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshPermissions());
    }
  }

  Future<void> _refreshPermissions() async {
    final results = await Future.wait<dynamic>([
      _locationService.inspectReadiness(),
      _notifService.status(),
      _contactsService.hasPermission(),
    ]);
    if (!mounted) return;
    final readiness = results[0] as LocationReadiness;
    setState(() {
      _locPermission = readiness.permission;
      _locServiceEnabled = readiness.serviceEnabled;
      _preciseLocation = readiness.preciseAccuracy;
      _notifStatus = results[1] as NotificationPermissionState;
      _contactsGranted = results[2] as bool;
    });
  }

  UserProfile _buildProfile() {
    final nick = _nicknameController.text.trim();
    return UserProfile(
      nickname: nick.isEmpty ? null : nick,
      avatarColor: _selectedColor,
      avatarPhoto: _avatarPhoto,
      statusText: _statusText,
    );
  }

  Future<void> _autoSaveProfile({bool withHaptic = false}) async {
    if (widget.onSaveProfile == null) return;
    _nicknameDebounce?.cancel();
    if (mounted) {
      setState(() {
        _savingProfile = true;
        _profileSynced = false;
      });
    }
    await widget.onSaveProfile!(_buildProfile());
    if (withHaptic) {
      await HapticMotionService.instance.vibrateSuccess();
    }
    if (!mounted) return;
    setState(() {
      _savingProfile = false;
      _profileSynced = true;
    });
  }

  void _scheduleNicknameSave() {
    setState(() => _profileSynced = false);
    _nicknameDebounce?.cancel();
    _nicknameDebounce = Timer(const Duration(milliseconds: 650), () {
      if (mounted) unawaited(_autoSaveProfile());
    });
  }

  Future<void> _pickAvatarPhoto() async {
    try {
      await HapticMotionService.instance.selection();
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 160,
        maxHeight: 160,
        imageQuality: 66,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final encoded = ProfileService.encodeJpegDataUri(bytes);
      if (encoded == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ảnh vượt giới hạn 24KB, hãy chọn ảnh nhẹ hơn.'),
          ),
        );
        return;
      }
      setState(() => _avatarPhoto = encoded);
      await _autoSaveProfile(withHaptic: true);
    } catch (_) {}
  }

  Future<void> _copyInviteCode() async {
    final code = widget.inviteCode;
    if (code == null || code.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: code));
    await HapticMotionService.instance.selection();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã sao chép mã kết bạn: $code'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _handlePermissionTap(int kind) async {
    await HapticMotionService.instance.selection();
    if (kind == 0) {
      if (_locPermission == LocationPermission.deniedForever) {
        await _locationService.openPermissionSettings();
      } else if (!_locServiceEnabled) {
        await _locationService.openLocationSettings();
      } else if (_locPermission == LocationPermission.denied) {
        await _locationService.requestPermissionOnce();
      } else if (!_preciseLocation) {
        await _locationService.openPermissionSettings();
      }
    } else if (kind == 1) {
      if (_locPermission != LocationPermission.always) {
        final ok = await _locationService.requestAlwaysPermission();
        if (!ok) await _locationService.openPermissionSettings();
      }
    } else if (kind == 2) {
      if (_notifStatus == NotificationPermissionState.permanentlyDenied) {
        await _locationService.openPermissionSettings();
      } else if (_notifStatus != NotificationPermissionState.granted) {
        await _notifService.request();
      }
    } else if (kind == 3) {
      if (!_contactsGranted) {
        final ok = await _contactsService.requestPermission();
        if (!ok) await _locationService.openPermissionSettings();
      }
    }
    await _refreshPermissions();
  }

  void _onVersionTap() {
    _versionTapCount++;
    if (_versionTapCount >= 3) {
      _versionTapCount = 0;
      HapticMotionService.instance.selection();
      setState(() => _showDevConfig = !_showDevConfig);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.darkMode;
    final gradColors = AvatarPalette.colorsFor(_selectedColor);
    final cardFill = dark ? const Color(0x14FFFFFF) : const Color(0xFFF8FAFC);
    final cardBorder = dark ? const Color(0x26FFFFFF) : const Color(0xFFE2E8F0);
    final textPrimary = dark ? AppColors.textWhite : AppColors.textDark;
    final textSecondary = dark ? const Color(0xFF94A3B8) : AppColors.textMuted;

    final locWhileInUse = _locPermission == LocationPermission.whileInUse ||
        _locPermission == LocationPermission.always;
    final locAlways = _locPermission == LocationPermission.always;
    final notifGranted = _notifStatus == NotificationPermissionState.granted;

    return DraggableScrollableSheet(
      initialChildSize: 0.84,
      minChildSize: 0.54,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return SpatialSheetFrame(
          darkMode: dark,
          scrollController: scrollController,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hồ sơ & Cài đặt',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _savingProfile
                              ? 'Đang đồng bộ lên máy chủ...'
                              : _profileSynced
                                  ? '✓ Đã tự động lưu hồ sơ'
                                  : 'Thay đổi được tự động lưu ngay',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _profileSynced
                                ? AppColors.emeraldPulse
                                : textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded,
                        size: 20, color: textSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 1. Profile Card (Auto-sync)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardFill,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Column(
                          children: [
                            GestureDetector(
                              onTap: _pickAvatarPhoto,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  JiroAvatarBadge(
                                    nickname: _nicknameController.text,
                                    avatarColor: _selectedColor,
                                    avatarPhoto: _avatarPhoto,
                                    size: 58,
                                    fontSize: 18,
                                    boxShadow: [
                                      BoxShadow(
                                        color: gradColors.first
                                            .withValues(alpha: 0.35),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  Positioned(
                                    right: -2,
                                    bottom: -2,
                                    child: Container(
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        color: AppColors.primary,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: Colors.white, width: 1.8),
                                      ),
                                      child: const Icon(
                                          Icons.camera_alt_rounded,
                                          size: 11,
                                          color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 5),
                            GestureDetector(
                              onTap: _avatarPhoto != null
                                  ? () {
                                      setState(() => _avatarPhoto = null);
                                      unawaited(
                                          _autoSaveProfile(withHaptic: true));
                                    }
                                  : _pickAvatarPhoto,
                              child: Text(
                                _avatarPhoto != null ? 'Xóa ảnh' : 'Chọn ảnh',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.accentBlue,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Màu Avatar',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: List.generate(
                                  AvatarPalette.gradients.length,
                                  (idx) {
                                    final colors =
                                        AvatarPalette.colorsFor(idx);
                                    final selected = idx == _selectedColor;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: GestureDetector(
                                        onTap: () {
                                          HapticMotionService.instance
                                              .selection();
                                          setState(() => _selectedColor = idx);
                                          unawaited(_autoSaveProfile());
                                        },
                                        child: AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 180),
                                          width: 27,
                                          height: 27,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient:
                                                LinearGradient(colors: colors),
                                            border: Border.all(
                                              color: selected
                                                  ? AppColors.skyGlow
                                                  : Colors.white,
                                              width: selected ? 2.5 : 1.4,
                                            ),
                                          ),
                                          child: selected
                                              ? const Icon(Icons.check_rounded,
                                                  size: 14, color: Colors.white)
                                              : null,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _nicknameController,
                      maxLength: 24,
                      style: TextStyle(
                        color: textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                      onChanged: (_) => _scheduleNicknameSave(),
                      onSubmitted: (_) => _autoSaveProfile(withHaptic: true),
                      decoration: _inputDeco('Tên hiển thị với bạn bè', dark)
                          .copyWith(
                        counterText: '',
                        hintText: 'VD: Hải Nam',
                        suffixIcon: _savingProfile
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                ),
                              )
                            : (_profileSynced
                                ? const Icon(Icons.check_circle_rounded,
                                    color: AppColors.emeraldPulse, size: 19)
                                : null),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Trạng thái hiện tại',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: UserProfile.statusPresets.map((preset) {
                        final active = _statusText == preset;
                        return ChoiceChip(
                          label: Text(preset),
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.white : textPrimary,
                          ),
                          selected: active,
                          selectedColor: AppColors.accentBlue,
                          backgroundColor:
                              dark ? const Color(0x18FFFFFF) : Colors.white,
                          side: BorderSide(
                            color: active ? AppColors.accentBlue : cardBorder,
                          ),
                          visualDensity: VisualDensity.compact,
                          onSelected: (val) {
                            HapticMotionService.instance.selection();
                            setState(
                                () => _statusText = val ? preset : null);
                            unawaited(_autoSaveProfile());
                          },
                        );
                      }).toList(),
                    ),
                    if (widget.inviteCode != null &&
                        widget.inviteCode!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: _copyInviteCode,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.accentBlue
                                .withValues(alpha: dark ? 0.20 : 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.qr_code_2_rounded,
                                  size: 16, color: AppColors.skyGlow),
                              const SizedBox(width: 7),
                              Text(
                                'Mã kết bạn: ${widget.inviteCode}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: dark
                                      ? AppColors.skyGlow
                                      : AppColors.accentBlue,
                                ),
                              ),
                              const Spacer(),
                              Icon(
                                Icons.copy_rounded,
                                size: 14,
                                color: dark
                                    ? AppColors.skyGlow
                                    : AppColors.accentBlue,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 2. Permissions Manager Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardFill,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quyền thiết bị',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _PermissionRow(
                      icon: Icons.near_me_rounded,
                      title: 'Vị trí khi dùng app',
                      statusText: !locWhileInUse
                          ? 'Chưa bật'
                          : !_locServiceEnabled
                              ? 'GPS tắt'
                              : !_preciseLocation
                                  ? 'Gần đúng'
                                  : 'Đã bật',
                      ok: locWhileInUse && _locServiceEnabled && _preciseLocation,
                      darkMode: dark,
                      onTap: () => _handlePermissionTap(0),
                    ),
                    const SizedBox(height: 6),
                    _PermissionRow(
                      icon: Icons.public_rounded,
                      title: 'Vị trí nền (Always)',
                      statusText: locAlways ? 'Đã bật' : 'Chưa bật',
                      ok: locAlways,
                      darkMode: dark,
                      onTap: () => _handlePermissionTap(1),
                    ),
                    const SizedBox(height: 6),
                    _PermissionRow(
                      icon: Icons.notifications_rounded,
                      title: 'Thông báo & Huých',
                      statusText: notifGranted ? 'Đã bật' : 'Chưa bật',
                      ok: notifGranted,
                      darkMode: dark,
                      onTap: () => _handlePermissionTap(2),
                    ),
                    const SizedBox(height: 6),
                    _PermissionRow(
                      icon: Icons.contacts_outlined,
                      title: 'Danh bạ tìm bạn',
                      statusText: _contactsGranted ? 'Đã bật' : 'Chưa bật',
                      ok: _contactsGranted,
                      darkMode: dark,
                      onTap: () => _handlePermissionTap(3),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 3. Strong Haptics & Animation switch
              ValueListenableBuilder<bool>(
                valueListenable:
                    HapticMotionService.instance.strongMotionEnabled,
                builder: (context, strongEnabled, _) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: cardFill,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: cardBorder),
                    ),
                    child: SwitchListTile.adaptive(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Rung & Hiệu ứng mạnh',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Rung mạnh khi huých, lắc máy để huých & báo gần < 200m',
                        style: TextStyle(fontSize: 11, color: textSecondary),
                      ),
                      value: strongEnabled,
                      onChanged: (val) => HapticMotionService.instance
                          .setStrongMotionEnabled(val),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),

              // 4. Updates + Hidden Developer Server Config
              _UpdateSection(
                future: _updateFuture,
                darkMode: dark,
                onVersionTap: _onVersionTap,
                onVersionLongPress: () {
                  HapticMotionService.instance.selection();
                  setState(() => _showDevConfig = !_showDevConfig);
                },
                onRetry: () => setState(
                    () => _updateFuture = _updateService.checkAll()),
                onApplyOta: () async {
                  await _updateService.applyOtaPatch();
                  if (mounted) {
                    setState(() => _updateFuture = _updateService.checkAll());
                  }
                },
                onOpenBinary: (update, {onProgress}) =>
                    _updateService.openUpdate(update, onProgress: onProgress),
              ),

              if (_showDevConfig) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardFill,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.tune_rounded,
                              size: 16, color: textSecondary),
                          const SizedBox(width: 6),
                          Text(
                            'Cấu hình máy chủ (Dev)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _myIdController,
                        style: TextStyle(color: textPrimary, fontSize: 13),
                        decoration:
                            _inputDeco('Mã định danh thiết bị (My ID)', dark),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _friendIdController,
                        style: TextStyle(color: textPrimary, fontSize: 13),
                        decoration:
                            _inputDeco('Mã định danh bạn bè mặc định', dark),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _serverController,
                        style: TextStyle(color: textPrimary, fontSize: 13),
                        decoration: _inputDeco('WebSocket Edge Server URL', dark),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () {
                            final serverUri =
                                Uri.tryParse(_serverController.text.trim());
                            final validServer = serverUri != null &&
                                (serverUri.scheme == 'wss' ||
                                    serverUri.scheme == 'ws') &&
                                serverUri.host.isNotEmpty;
                            if (_myIdController.text.trim().isEmpty ||
                                _friendIdController.text.trim().isEmpty ||
                                !validServer) {
                              HapticMotionService.instance.vibrateError();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Vui lòng nhập ID và WebSocket URL hợp lệ.',
                                  ),
                                ),
                              );
                              return;
                            }
                            widget.onSave(ConnectionConfig(
                              myId: _myIdController.text.trim(),
                              friendId: _friendIdController.text.trim(),
                              serverUrl: _serverController.text.trim(),
                            ));
                            Navigator.pop(context);
                          },
                          child: const Text('Lưu & Kết nối'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  InputDecoration _inputDeco(String label, bool dark) {
    final borderColor =
        dark ? const Color(0x2BFFFFFF) : const Color(0xFFE2E8F0);
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(
        fontSize: 12,
        color: dark ? const Color(0xFF94A3B8) : AppColors.textMuted,
      ),
      filled: true,
      fillColor: dark ? const Color(0x1AFFFFFF) : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String statusText;
  final bool ok;
  final bool darkMode;
  final VoidCallback onTap;

  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.statusText,
    required this.ok,
    required this.darkMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = darkMode ? AppColors.textWhite : AppColors.textDark;
    final badgeColor = ok ? AppColors.emeraldPulse : const Color(0xFFF59E0B);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        child: Row(
          children: [
            Icon(icon,
                size: 16, color: ok ? AppColors.emeraldPulse : AppColors.skyGlow),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: darkMode ? 0.22 : 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                statusText,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: badgeColor,
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: darkMode ? const Color(0xFF94A3B8) : AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _UpdateSection extends StatefulWidget {
  final Future<AppUpdateSnapshot> future;
  final bool darkMode;
  final VoidCallback onVersionTap;
  final VoidCallback onVersionLongPress;
  final VoidCallback onRetry;
  final Future<void> Function() onApplyOta;
  final Future<bool> Function(AppUpdateInfo update,
      {ValueChanged<double>? onProgress}) onOpenBinary;

  const _UpdateSection({
    required this.future,
    required this.darkMode,
    required this.onVersionTap,
    required this.onVersionLongPress,
    required this.onRetry,
    required this.onApplyOta,
    required this.onOpenBinary,
  });

  @override
  State<_UpdateSection> createState() => _UpdateSectionState();
}

class _UpdateSectionState extends State<_UpdateSection> {
  bool _isUpdatingOta = false;
  double? _binaryProgress;
  String? _otaInstallError;

  Future<void> _startBinaryInstall(AppUpdateInfo info) async {
    if (_isUpdatingOta) return;
    setState(() {
      _isUpdatingOta = true;
      _binaryProgress = 0.0;
      _otaInstallError = null;
    });
    try {
      await widget.onOpenBinary(
        info,
        onProgress: (p) {
          if (mounted) setState(() => _binaryProgress = p);
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() => _otaInstallError = 'Lỗi tải bản cài đặt: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingOta = false;
          _binaryProgress = null;
        });
      }
    }
  }

  Future<void> _startOtaInstall() async {
    if (_isUpdatingOta) return;
    setState(() {
      _isUpdatingOta = true;
      _otaInstallError = null;
    });
    try {
      await widget.onApplyOta();
    } catch (e) {
      if (mounted) {
        setState(() => _otaInstallError = 'Lỗi cập nhật OTA: $e');
      }
    } finally {
      if (mounted) setState(() => _isUpdatingOta = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.darkMode;
    final muted = dark ? const Color(0xFF94A3B8) : AppColors.textMuted;

    return FutureBuilder<AppUpdateSnapshot>(
      future: widget.future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2)),
            title: Text('Đang kiểm tra bản cập nhật OTA...',
                style: TextStyle(fontSize: 12, color: muted)),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return _UpdateMessage(
            icon: Icons.cloud_off_rounded,
            darkMode: dark,
            message: 'Không thể kiểm tra bản cập nhật lúc này.',
            actionLabel: 'Thử lại',
            onAction: widget.onRetry,
          );
        }

        final data = snapshot.data!;
        final children = <Widget>[
          GestureDetector(
            onTap: widget.onVersionTap,
            onLongPress: widget.onVersionLongPress,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Text(
                    'Phiên bản: ${data.versionLabel}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: muted,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    data.otaSupported ? 'OTA sẵn sàng' : 'Bản cài đặt chuẩn',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: data.otaSupported ? AppColors.emeraldPulse : muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ];

        if (_otaInstallError != null) {
          children.add(
            _UpdateMessage(
              icon: Icons.error_outline_rounded,
              iconColor: AppColors.roseAlert,
              darkMode: dark,
              message: _otaInstallError!,
              actionLabel: 'Thử lại',
              onAction: _startOtaInstall,
            ),
          );
        } else if (_isUpdatingOta) {
          children.add(
            _UpdateMessage(
              icon: Icons.downloading_rounded,
              darkMode: dark,
              message: _binaryProgress != null && _binaryProgress! > 0
                  ? 'Đang tải bản cài đặt mới (${(_binaryProgress! * 100).toInt()}%)...'
                  : 'Đang tải và cài bản cập nhật trực tiếp trong app...',
            ),
          );
        } else if (data.needsRestart) {
          children.add(
            _UpdateMessage(
              icon: Icons.restart_alt_rounded,
              iconColor: AppColors.emeraldPulse,
              darkMode: dark,
              message:
                  'Bản cập nhật đã sẵn sàng! Đóng và mở lại Jiro Map để áp dụng (dữ liệu giữ nguyên).',
            ),
          );
        } else if (data.hasOtaPatch) {
          children.add(
            _UpdateMessage(
              icon: Icons.system_update_rounded,
              iconColor: AppColors.accentBlue,
              darkMode: dark,
              message: 'Có bản cập nhật mới — tải thẳng trong app (OTA).',
              actionLabel: 'Cập nhật ngay',
              onAction: _startOtaInstall,
            ),
          );
        } else if (data.binaryUpdate != null) {
          children.add(
            _UpdateMessage(
              icon: Icons.install_mobile_rounded,
              iconColor: AppColors.accentBlue,
              darkMode: dark,
              message: 'Có bản cập nhật mới: v${data.binaryUpdate!.version}',
              actionLabel: 'Cập nhật ngay',
              onAction: () => _startBinaryInstall(data.binaryUpdate!),
            ),
          );
        } else {
          children.add(
            _UpdateMessage(
              icon: Icons.verified_rounded,
              iconColor: AppColors.emeraldPulse,
              darkMode: dark,
              message: data.binaryError != null && !data.otaSupported
                  ? 'Không thể kiểm tra máy chủ cập nhật.'
                  : 'Jiro Map đang ở phiên bản mới nhất.',
              actionLabel: 'Kiểm tra',
              onAction: widget.onRetry,
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      },
    );
  }
}

class _UpdateMessage extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final bool darkMode;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _UpdateMessage({
    required this.icon,
    this.iconColor = AppColors.primary,
    this.darkMode = false,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: darkMode ? const Color(0x14FFFFFF) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: darkMode ? const Color(0x26FFFFFF) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                color: darkMode ? AppColors.textWhite : AppColors.textDark,
              ),
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                actionLabel!,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }
}
