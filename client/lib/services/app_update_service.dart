import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_update_info.dart';
import 'local_notification_service.dart';

class AppUpdateService {
  static const repository = 'hnam1204/JiroMap';
  static const _apkChannel = MethodChannel('jiromap/apk_installer');
  static final _latestReleaseUri = Uri.parse(
    'https://api.github.com/repos/$repository/releases/latest',
  );

  final ShorebirdUpdater _updater;
  final Future<bool> Function()? _restartAppHandler;
  final Future<void> Function()? _notifyUpdateReadyHandler;

  AppUpdateService({
    ShorebirdUpdater? updater,
    Future<bool> Function()? restartAppHandler,
    Future<void> Function()? notifyUpdateReadyHandler,
  })  : _updater = updater ?? ShorebirdUpdater(),
        _restartAppHandler = restartAppHandler,
        _notifyUpdateReadyHandler = notifyUpdateReadyHandler;

  bool get isOtaSupported => _updater.isAvailable;

  Future<String> currentVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  Future<AppUpdateSnapshot> checkAll() async {
    final version = await currentVersion();
    final otaSupported = _updater.isAvailable;

    int? currentPatchNumber;
    UpdateStatus otaStatus = UpdateStatus.unavailable;
    String? otaError;

    if (otaSupported) {
      try {
        final patch = await _updater.readCurrentPatch();
        currentPatchNumber = patch?.number;
      } catch (_) {}

      try {
        otaStatus = await _updater.checkForUpdate();
      } catch (e) {
        otaError = e.toString();
      }
    }

    AppUpdateInfo? binaryUpdate;
    String? binaryError;
    try {
      binaryUpdate = await checkForUpdate(installedVersion: version);
    } catch (e) {
      binaryError = e.toString();
    }

    return AppUpdateSnapshot(
      appVersion: version,
      currentPatchNumber: currentPatchNumber,
      otaSupported: otaSupported,
      otaStatus: otaStatus,
      binaryUpdate: binaryUpdate,
      otaError: otaError,
      binaryError: binaryError,
    );
  }

  Future<bool> restartApp() async {
    if (_restartAppHandler != null) {
      return _restartAppHandler();
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final ok = await _apkChannel.invokeMethod<bool>('restartApp');
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  Future<UpdateStatus> applyOtaPatch({bool autoRestart = true}) async {
    if (!_updater.isAvailable) {
      return UpdateStatus.unavailable;
    }
    await _updater.update();
    final nextStatus = await _updater.checkForUpdate();
    if (nextStatus == UpdateStatus.restartRequired) {
      try {
        if (_notifyUpdateReadyHandler != null) {
          await _notifyUpdateReadyHandler();
        } else {
          await LocalNotificationService.instance.showUpdateReadyNotification();
        }
      } catch (_) {}

      if (autoRestart) {
        await restartApp();
      }
    }
    return nextStatus;
  }

  Future<AppUpdateInfo?> checkForUpdate({String? installedVersion}) async {
    final response = await http.get(
      _latestReleaseUri,
      headers: const {'Accept': 'application/vnd.github+json'},
    ).timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw Exception('GitHub release check failed: ${response.statusCode}');
    }

    final release = AppUpdateInfo.fromGitHubRelease(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
    final current = installedVersion ?? await currentVersion();
    if (!VersionComparator.isNewer(release.version, current)) {
      return null;
    }
    return release;
  }

  bool get canInstallApkInApp =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> openUpdate(
    AppUpdateInfo update, {
    ValueChanged<double>? onProgress,
  }) async {
    final apkUrl = update.androidApkUrl;
    if (canInstallApkInApp &&
        apkUrl != null &&
        apkUrl.toLowerCase().endsWith('.apk')) {
      final installed = await _downloadAndInstallApk(
        apkUrl,
        onProgress: onProgress,
      );
      if (installed) return true;
    }

    final url = defaultTargetPlatform == TargetPlatform.android
        ? (update.androidApkUrl ?? update.releaseUrl)
        : defaultTargetPlatform == TargetPlatform.iOS
            ? (update.iosIpaUrl ?? update.releaseUrl)
            : update.releaseUrl;
    if (url.isEmpty) return false;
    return launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<bool> _downloadAndInstallApk(
    String apkUrl, {
    ValueChanged<double>? onProgress,
  }) async {
    http.Client? client;
    try {
      final cacheDir = await _apkChannel.invokeMethod<String>('getCacheDir');
      if (cacheDir == null || cacheDir.isEmpty) return false;
      final dir = Directory('$cacheDir/updates');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final apkFile = File('${dir.path}/jiromap_update.apk');

      client = http.Client();
      final req = http.Request('GET', Uri.parse(apkUrl));
      final res = await client.send(req).timeout(const Duration(seconds: 15));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return false;
      }

      final total = res.contentLength ?? 0;
      int received = 0;
      final sink = apkFile.openWrite();
      await for (final chunk in res.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0 && onProgress != null) {
          onProgress((received / total).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
      await sink.close();

      final launched = await _apkChannel.invokeMethod<bool>(
        'installApk',
        {'path': apkFile.path},
      );
      return launched == true;
    } catch (_) {
      return false;
    } finally {
      client?.close();
    }
  }
}

class VersionComparator {
  static bool isNewer(String candidate, String current) =>
      _compare(candidate, current) > 0;

  static int _compare(String left, String right) {
    final a = _parts(left);
    final b = _parts(right);
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i].compareTo(b[i]);
    }
    return 0;
  }

  static List<int> _parts(String value) {
    final clean = value.trim().replaceFirst(RegExp(r'^v'), '').split('+').first;
    final parts = clean.split('.');
    return List<int>.generate(
      3,
      (index) => int.tryParse(parts.elementAtOrNull(index) ?? '') ?? 0,
    );
  }
}
