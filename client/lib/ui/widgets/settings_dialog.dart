import 'package:flutter/material.dart';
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

    return AlertDialog(
      title: const Text('Cấu hình kết nối'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: myIdController,
            decoration: const InputDecoration(labelText: 'Tên của tôi (My ID)'),
          ),
          TextField(
            controller: friendIdController,
            decoration: const InputDecoration(labelText: 'Tên bạn bè (Friend ID)'),
          ),
          TextField(
            controller: serverController,
            decoration: const InputDecoration(
              labelText: 'Server WebSocket URL',
              hintText: 'ws://192.168.1.x:8080',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: () {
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
    );
  }
}
