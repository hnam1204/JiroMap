import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../models/app_role.dart';
import '../../models/app_update_info.dart';
import '../../models/connection_config.dart';
import '../../models/session_credential.dart';
import '../../services/app_update_service.dart';
import '../../services/haptic_motion_service.dart';
import 'tactile_motion.dart';

class SettingsDialog extends StatefulWidget {
  final ConnectionConfig config;
  final SessionCredential? credential;
  final Function(ConnectionConfig newConfig) onSave;
  final VoidCallback? onOpenHuflitLogin;
  final VoidCallback? onLogoutHuflit;

  const SettingsDialog({
    super.key,
    required this.config,
    required this.onSave,
    this.credential,
    this.onOpenHuflitLogin,
    this.onLogoutHuflit,
  });

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  final _updateService = AppUpdateService();
  late final TextEditingController _myIdController;
  late final TextEditingController _friendIdController;
  late final TextEditingController _serverController;
  late Future<AppUpdateSnapshot> _updateFuture;

  @override
  void initState() {
    super.initState();
    _myIdController = TextEditingController(text: widget.config.myId);
    _friendIdController = TextEditingController(text: widget.config.friendId);
    _serverController = TextEditingController(text: widget.config.serverUrl);
    _updateFuture = _updateService.checkAll();
  }

  @override
  void dispose() {
    _myIdController.dispose();
    _friendIdController.dispose();
    _serverController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.credential?.role ?? AppRole.guest;
    final isHuflit = role.isHuflit;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: GlassSurface(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.all(20),
        borderRadius: BorderRadius.circular(28),
        blurSigma: 18,
        tintColor: AppColors.glassSurfaceLight,
        borderColor: isHuflit
            ? AppColors.huflitGlow.withValues(alpha: 0.45)
            : Colors.white.withValues(alpha: 0.85),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Tài khoản & Cài đặt',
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

              // 1. Role & Identity summary card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: isHuflit
                      ? const LinearGradient(
                          colors: [Color(0xFFE0F2FE), Color(0xFFF0FDF4)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                  color: isHuflit ? null : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isHuflit
                        ? const Color(0xFF7DD3FC)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: isHuflit
                              ? AppColors.huflitBlue
                              : AppColors.primary,
                          child: Icon(
                            isHuflit
                                ? Icons.school_rounded
                                : Icons.person_outline_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isHuflit
                                    ? (widget.credential?.fullName ??
                                        'Sinh viên HUFLIT')
                                    : 'Chế độ Vào thẳng (Khách)',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isHuflit
                                    ? 'MSSV: ${widget.credential?.studentId ?? widget.config.myId}'
                                    : 'ID thiết bị: ${widget.config.myId}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isHuflit
                                      ? const Color(0xFF0369A1)
                                      : AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (!isHuflit && widget.onOpenHuflitLogin != null)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            widget.onOpenHuflitLogin!();
                          },
                          icon: const Icon(Icons.school_rounded, size: 17),
                          label: const Text(
                            'Đăng nhập HUFLIT để mở khóa thêm',
                            style: TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w800),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.huflitBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    if (isHuflit && widget.onLogoutHuflit != null)
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            widget.onLogoutHuflit!();
                          },
                          icon: const Icon(Icons.logout_rounded, size: 16),
                          label: const Text(
                            'Đăng xuất về Khách',
                            style: TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red[700],
                            side: BorderSide(color: Colors.red.shade200),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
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
                        'Rung lắc khi nhận huých từ bạn bè hoặc báo gần < 200m',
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
                onOpenBinary: (update) => _updateService.openUpdate(update),
              ),
              const SizedBox(height: 10),

              // 4. Advanced Technical Config (collapsed by default for clean UX)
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
                        const EdgeInsets.fromLTRB(12, 0, 12, 12),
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
                            _inputDeco('Mã định danh của bạn (My ID)'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _friendIdController,
                        decoration:
                            _inputDeco('Mã định danh bạn bè (Friend ID)'),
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
  final Future<bool> Function(AppUpdateInfo update) onOpenBinary;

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
  String? _otaInstallError;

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
            const _UpdateMessage(
              icon: Icons.downloading_rounded,
              message: 'Đang tải và cài bản vá trực tiếp trong app...',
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
              message: 'Có bản cài đặt mới: v${data.binaryUpdate!.version}',
              actionLabel: 'Tải bản mới',
              onAction: () => widget.onOpenBinary(data.binaryUpdate!),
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
