import 'dart:async';
import 'package:flutter/material.dart';
import 'core/constants/app_colors.dart';
import 'services/haptic_motion_service.dart';
import 'services/local_notification_service.dart';
import 'ui/screens/startup_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(LocalNotificationService.instance.initialize());
  unawaited(HapticMotionService.instance.initialize());
  runApp(const JiroMapApp());
}

class JiroMapApp extends StatelessWidget {
  const JiroMapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Jiro Map',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const StartupScreen(),
    );
  }
}
