import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../models/connection_config.dart';
import '../../models/app_update_info.dart';
import '../../services/app_update_service.dart';

class SettingsDialog extends StatefulWidget {
  final ConnectionConfig config;
  final Function(ConnectionConfig newConfig) onSave;

  const SettingsDialog({
    super.key,
    required this.config,
    required this.onSave,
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
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 400),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.glassSurfaceLight,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.glassBorderLight, width: 1),
          boxShadow: const [
            BoxShadow(
                color: AppColors.ambientShadow,
                blurRadius: 24,
                offset: Offset(0, 8)),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Cấu hình Kết nối',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _myIdController,
                decoration: _inputDeco('Mã định danh của bạn (My ID)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _friendIdController,
                decoration: _inputDeco('Mã định danh bạn bè (Friend ID)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _serverController,
                decoration: _inputDeco('WebSocket Edge Server URL'),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Hủy',
                        style: TextStyle(color: AppColors.textMuted)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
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
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'Vui lòng nhập ID và WebSocket URL hợp lệ.')),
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
                ],
              ),
              const SizedBox(height: 16),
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
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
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
              message:
                  'Có bản cài đặt mới: v${data.binaryUpdate!.version}',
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
