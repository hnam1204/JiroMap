import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../models/connection_config.dart';

class SettingsDialog extends StatelessWidget {
  final ConnectionConfig config;
  final Function(ConnectionConfig newConfig) onSave;

  const SettingsDialog({
    super.key,
    required this.config,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final myIdController = TextEditingController(text: config.myId);
    final friendIdController = TextEditingController(text: config.friendId);
    final serverController = TextEditingController(text: config.serverUrl);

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
            BoxShadow(color: AppColors.ambientShadow, blurRadius: 24, offset: Offset(0, 8)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Cấu hình Kết nối',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: myIdController,
              decoration: _inputDeco('Mã định danh của bạn (My ID)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: friendIdController,
              decoration: _inputDeco('Mã định danh bạn bè (Friend ID)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: serverController,
              decoration: _inputDeco('WebSocket Edge Server URL'),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Hủy', style: TextStyle(color: AppColors.textMuted)),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () {
                    final serverUri = Uri.tryParse(serverController.text.trim());
                    final validServer = serverUri != null &&
                        (serverUri.scheme == 'wss' || serverUri.scheme == 'ws') &&
                        serverUri.host.isNotEmpty;
                    if (myIdController.text.trim().isEmpty ||
                        friendIdController.text.trim().isEmpty ||
                        !validServer) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Vui lòng nhập ID và WebSocket URL hợp lệ.')),
                      );
                      return;
                    }
                    onSave(ConnectionConfig(
                      myId: myIdController.text.trim(),
                      friendId: friendIdController.text.trim(),
                      serverUrl: serverController.text.trim(),
                    ));
                    Navigator.pop(context);
                  },
                  child: const Text('Lưu & Kết nối'),
                ),
              ],
            ),
          ],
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
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
    );
  }
}
