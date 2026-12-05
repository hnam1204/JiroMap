import 'package:shorebird_code_push/shorebird_code_push.dart';

class AppUpdateInfo {
  final String version;
  final String releaseUrl;
  final String? androidApkUrl;
  final String? iosIpaUrl;
  final String title;
  final String notes;

  const AppUpdateInfo({
    required this.version,
    required this.releaseUrl,
    required this.androidApkUrl,
    required this.iosIpaUrl,
    required this.title,
    required this.notes,
  });

  factory AppUpdateInfo.fromGitHubRelease(Map<String, dynamic> json) {
    final assets = (json['assets'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    String? findAsset(String suffix) {
      for (final asset in assets) {
        final name = asset['name']?.toString().toLowerCase() ?? '';
        if (name.endsWith(suffix)) {
          return asset['browser_download_url']?.toString();
        }
      }
      return null;
    }

    return AppUpdateInfo(
      version:
          (json['tag_name']?.toString() ?? '').replaceFirst(RegExp(r'^v'), ''),
      releaseUrl: json['html_url']?.toString() ?? '',
      androidApkUrl: findAsset('.apk'),
      iosIpaUrl: findAsset('.ipa'),
      title: json['name']?.toString() ?? 'Jiro Map update',
      notes: json['body']?.toString() ?? '',
    );
  }
}

class AppUpdateSnapshot {
  final String appVersion;
  final int? currentPatchNumber;
  final bool otaSupported;
  final UpdateStatus otaStatus;
  final AppUpdateInfo? binaryUpdate;
  final String? otaError;
  final String? binaryError;

  const AppUpdateSnapshot({
    required this.appVersion,
    required this.currentPatchNumber,
    required this.otaSupported,
    required this.otaStatus,
    required this.binaryUpdate,
    this.otaError,
    this.binaryError,
  });

  bool get hasOtaPatch => otaStatus == UpdateStatus.outdated;
  bool get needsRestart => otaStatus == UpdateStatus.restartRequired;
  bool get hasBinaryUpdate => binaryUpdate != null;
  bool get hasAnyUpdate => hasOtaPatch || needsRestart || hasBinaryUpdate;

  String get versionLabel => currentPatchNumber != null
      ? 'v$appVersion (Bản vá #$currentPatchNumber)'
      : 'v$appVersion';
}
