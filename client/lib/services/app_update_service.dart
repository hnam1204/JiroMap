import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_update_info.dart';

class AppUpdateService {
  static const repository = 'hnam1204/JiroMap';
  static final _latestReleaseUri = Uri.parse(
    'https://api.github.com/repos/$repository/releases/latest',
  );

  final ShorebirdUpdater _updater;

  AppUpdateService({ShorebirdUpdater? updater})
      : _updater = updater ?? ShorebirdUpdater();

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

  Future<UpdateStatus> applyOtaPatch() async {
    if (!_updater.isAvailable) {
      return UpdateStatus.unavailable;
    }
    await _updater.update();
    return _updater.checkForUpdate();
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

  Future<bool> openUpdate(AppUpdateInfo update) {
    final url = defaultTargetPlatform == TargetPlatform.android
        ? (update.androidApkUrl ?? update.releaseUrl)
        : defaultTargetPlatform == TargetPlatform.iOS
            ? (update.iosIpaUrl ?? update.releaseUrl)
            : update.releaseUrl;
    if (url.isEmpty) return Future.value(false);
    return launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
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
