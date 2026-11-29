import 'package:permission_handler/permission_handler.dart';

enum NotificationPermissionState {
  granted,
  denied,
  permanentlyDenied,
  unavailable,
}

class NotificationPermissionService {
  Future<NotificationPermissionState> status() async {
    try {
      return _map(await Permission.notification.status);
    } catch (_) {
      return NotificationPermissionState.unavailable;
    }
  }

  Future<NotificationPermissionState> request() async {
    try {
      return _map(await Permission.notification.request());
    } catch (_) {
      return NotificationPermissionState.unavailable;
    }
  }

  NotificationPermissionState _map(PermissionStatus status) {
    if (status.isGranted || status.isLimited) {
      return NotificationPermissionState.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return NotificationPermissionState.permanentlyDenied;
    }
    return NotificationPermissionState.denied;
  }
}
