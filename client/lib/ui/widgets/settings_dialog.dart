import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/app_colors.dart';
import '../../models/app_update_info.dart';
import '../../models/connection_config.dart';
import '../../models/user_profile.dart';
import '../../services/app_update_service.dart';
import '../../services/haptic_motion_service.dart';
import '../../services/profile_service.dart';
import 'avatar_badge.dart';
import 'tactile_motion.dart';

class SettingsDialog extends StatefulWidget {
  final ConnectionConfig config;
  final UserProfile profile;
  final String? inviteCode;
  final Future<void> Function(UserProfile newProfile)? onSaveProfile;
  final Function(ConnectionConfig newConfig) onSave;

  const SettingsDialog({
    super.key,
    required this.config,
    this.profile = const UserProfile(),
    this.inviteCode,
    this.onSaveProfile,
    required this.onSave,
  });

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  final _updateService = AppUpdateService();
  late final TextEditingController _nicknameController;
  late final TextEditingController _myIdController;
  late final TextEditingController _friendIdController;
  late final TextEditingController _serverController;
  late int _selectedColor;
  String? _avatarPhoto;
  String? _statusText;
  bool _savingProfile = false;
  bool _profileSavedFeedback = false;
  late Future<AppUpdateSnapshot> _updateFuture;

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.profile.avatarColor;
    _avatarPhoto = widget.profile.avatarPhoto;
    _statusText = widget.profile.cleanStatusText;
    _nicknameController =
        TextEditingController(text: widget.profile.nickname ?? '');
    _myIdController = TextEditingController(text: widget.config.myId);
    _friendIdController = TextEditingController(text: widget.config.friendId);
    _serverController = TextEditingController(text: widget.config.serverUrl);
    _updateFuture = _updateService.checkAll();
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _myIdController.dispose();
    _friendIdController.dispose();
    _serverController.dispose();
    super.dispose();
  }

  Future<void> _savePersonalProfile() async {
    if (_savingProfile) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _savingProfile = true;
      _profileSavedFeedback = false;
    });
    final nextProfile = UserProfile(
      nickname: _nicknameController.text.trim().isEmpty
          ? null
          : _nicknameController.text.trim(),
      avatarColor: _selectedColor,
      avatarPhoto: _avatarPhoto,
      statusText: _statusText,
    );
    if (widget.onSaveProfile != null) {
      await widget.onSaveProfile!(nextProfile);
    }
    await HapticMotionService.instance.vibrateSuccess();
    if (!mounted) return;
    setState(() {
      _savingProfile = false;
      _profileSavedFeedback = true;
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
      setState(() {
        _avatarPhoto = encoded;
        _profileSavedFeedback = false;
      });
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

  @override
  Widget build(BuildContext context) {
    final gradColors = AvatarPalette.colorsFor(_selectedColor);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: GlassSurface(
        constraints: const BoxConstraints(maxWidth: 420),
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
                  const Expanded(
                    child: Text(
                      'Hồ sơ & Cài đặt',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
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
              const SizedBox(height: 8),

              // 1. Khối 1 — Hồ sơ Cá nhân nhẹ (Không cần đăng nhập)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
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
                                    size: 56,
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
                            const SizedBox(height: 4),
                            GestureDetector(
                              onTap: _avatarPhoto != null
                                  ? () => setState(() {
                                        _avatarPhoto = null;
                                        _profileSavedFeedback = false;
                                      })
                                  : _pickAvatarPhoto,
                              child: Text(
                                _avatarPhoto != null ? 'Xóa ảnh' : 'Chọn ảnh',
                                style: const TextStyle(
                                  fontSize: 10.5,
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
                              const Text(
                                'Màu Avatar của bạn',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textMuted,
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
                                          setState(() {
                                            _selectedColor = idx;
                                            _profileSavedFeedback = false;
                                          });
                                        },
                                        child: AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 180),
                                          width: 26,
                                          height: 26,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient:
                                                LinearGradient(colors: colors),
                                            border: Border.all(
                                              color: selected
                                                  ? AppColors.primary
                                                  : Colors.white,
                                              width: selected ? 2.5 : 1.5,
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
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _nicknameController,
                            maxLength: 24,
                            onChanged: (_) => setState(
                                () => _profileSavedFeedback = false),
                            onSubmitted: (_) => _savePersonalProfile(),
                            decoration: InputDecoration(
                              counterText: '',
                              labelText: 'Tên hiển thị với bạn bè',
                              hintText: 'VD: Hải Nam',
                              hintStyle: const TextStyle(fontSize: 12.5),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 11),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                    color: Color(0xFFE2E8F0)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                    color: Color(0xFFE2E8F0)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed:
                              _savingProfile ? null : _savePersonalProfile,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _profileSavedFeedback
                                ? AppColors.emeraldPulse
                                : AppColors.accentBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _savingProfile
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : Text(
                                  _profileSavedFeedback ? 'Đã lưu' : 'Lưu',
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800),
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Trạng thái hiện tại',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ...UserProfile.statusPresets.map((preset) {
                          final active = _statusText == preset;
                          return ChoiceChip(
                            label: Text(preset),
                            labelStyle: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : AppColors.textDark,
                            ),
                            selected: active,
                            selectedColor: AppColors.accentBlue,
                            backgroundColor: Colors.white,
                            side: BorderSide(
                              color: active
                                  ? AppColors.accentBlue
                                  : const Color(0xFFE2E8F0),
                            ),
                            visualDensity: VisualDensity.compact,
                            onSelected: (val) {
                              HapticMotionService.instance.selection();
                              setState(() {
                                _statusText = val ? preset : null;
                                _profileSavedFeedback = false;
                              });
                            },
                          );
                        }),
                      ],
                    ),
                    if (widget.inviteCode != null &&
                        widget.inviteCode!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: _copyInviteCode,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: AppColors.accentBlue.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.qr_code_2_rounded,
                                  size: 16, color: AppColors.accentBlue),
                              const SizedBox(width: 6),
                              Text(
                                'Mã kết bạn: ${widget.inviteCode}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.accentBlue,
                                ),
                              ),
                              const Spacer(),
                              const Icon(Icons.copy_rounded,
                                  size: 14, color: AppColors.accentBlue),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 2. Strong Haptics & Animation switch
              ValueListenableBuilder<bool>(
                valueListenable:
                    HapticMotionService.instance.strongMotionEnabled,
                builder: (context, strongEnabled, _) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: SwitchListTile.adaptive(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Rung & Hiệu ứng mạnh',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Rung mạnh khi huých bạn bè, lắc máy để huých & báo gần < 200m',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: strongEnabled,
                      onChanged: (val) => HapticMotionService.instance
                          .setStrongMotionEnabled(val),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),

              // 3. Updates
              _UpdateSection(
                future: _updateFuture,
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
              const SizedBox(height: 10),

              // 4. Advanced Technical Config
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Theme(
                  data: Theme.of(context)
                      .copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                    childrenPadding:
                        const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    leading: const Icon(Icons.tune_rounded,
                        size: 18, color: AppColors.textMuted),
                    title: const Text(
                      'Cài đặt nâng cao (Kết nối)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    children: [
                      TextField(
                        controller: _myIdController,
                        decoration:
                            _inputDeco('Mã định danh thiết bị (My ID)'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _friendIdController,
                        decoration:
                            _inputDeco('Mã định danh bạn bè mặc định'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _serverController,
                        decoration: _inputDeco('WebSocket Edge Server URL'),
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDeco(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
    );
  }
}

class _UpdateSection extends StatefulWidget {
  final Future<AppUpdateSnapshot> future;
  final VoidCallback onRetry;
  final Future<void> Function() onApplyOta;
  final Future<bool> Function(AppUpdateInfo update,
      {ValueChanged<double>? onProgress}) onOpenBinary;

  const _UpdateSection({
    required this.future,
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
    return FutureBuilder<AppUpdateSnapshot>(
      future: widget.future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2)),
            title: Text('Đang kiểm tra bản cập nhật OTA...',
                style: TextStyle(fontSize: 12)),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return _UpdateMessage(
            icon: Icons.cloud_off_rounded,
            message: 'Không thể kiểm tra bản cập nhật lúc này.',
            actionLabel: 'Thử lại',
            onAction: widget.onRetry,
          );
        }

        final data = snapshot.data!;
        final children = <Widget>[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Text(
                  'Phiên bản: ${data.versionLabel}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                  ),
                ),
                const Spacer(),
                Text(
                  data.otaSupported ? 'OTA sẵn sàng' : 'Bản cài đặt chuẩn',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: data.otaSupported
                        ? AppColors.emeraldPulse
                        : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ];

        if (_otaInstallError != null) {
          children.add(
            _UpdateMessage(
              icon: Icons.error_outline_rounded,
              iconColor: AppColors.roseAlert,
              message: _otaInstallError!,
              actionLabel: 'Thử lại',
              onAction: _startOtaInstall,
            ),
          );
        } else if (_isUpdatingOta) {
          children.add(
            _UpdateMessage(
              icon: Icons.downloading_rounded,
              message: _binaryProgress != null && _binaryProgress! > 0
                  ? 'Đang tải bản cài đặt mới (${(_binaryProgress! * 100).toInt()}%)...'
                  : 'Đang tải và cài bản cập nhật trực tiếp trong app...',
            ),
          );
        } else if (data.needsRestart) {
          children.add(
            const _UpdateMessage(
              icon: Icons.restart_alt_rounded,
              iconColor: AppColors.emeraldPulse,
              message:
                  'Bản cập nhật đã sẵn sàng! Hãy đóng và mở lại Jiro Map để áp dụng.',
            ),
          );
        } else if (data.hasOtaPatch) {
          children.add(
            _UpdateMessage(
              icon: Icons.system_update_rounded,
              iconColor: AppColors.accentBlue,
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
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _UpdateMessage({
    required this.icon,
    this.iconColor = AppColors.primary,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
              child: Text(message,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textDark))),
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
