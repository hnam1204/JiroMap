import 'package:flutter_test/flutter_test.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';
import 'package:client/models/app_update_info.dart';
import 'package:client/services/app_update_service.dart';

class _FakeShorebirdUpdater implements ShorebirdUpdater {
  UpdateStatus status = UpdateStatus.outdated;
  bool updateCalled = false;

  @override
  bool get isAvailable => true;

  @override
  Future<UpdateStatus> checkForUpdate({UpdateTrack? track}) async => status;

  @override
  Future<Patch?> readCurrentPatch() async => null;

  @override
  Future<Patch?> readNextPatch() async => null;

  @override
  Future<void> update({UpdateTrack? track}) async {
    updateCalled = true;
    status = UpdateStatus.restartRequired;
  }
}

void main() {
  test('compares semantic app versions correctly', () {
    expect(VersionComparator.isNewer('v1.0.2', '1.0.1'), isTrue);
    expect(VersionComparator.isNewer('1.0.1+9', '1.0.1+1'), isFalse);
    expect(VersionComparator.isNewer('1.0.0', '1.0.0'), isFalse);
    expect(VersionComparator.isNewer('2.0.0', '1.9.9'), isTrue);
  });

  test('computes update snapshot state flags and version label', () {
    const otaSnapshot = AppUpdateSnapshot(
      appVersion: '1.0.10',
      currentPatchNumber: 2,
      otaSupported: true,
      otaStatus: UpdateStatus.outdated,
      binaryUpdate: null,
    );
    expect(otaSnapshot.hasOtaPatch, isTrue);
    expect(otaSnapshot.needsRestart, isFalse);
    expect(otaSnapshot.hasAnyUpdate, isTrue);
    expect(otaSnapshot.versionLabel, 'v1.0.10 (Bản vá #2)');

    const cleanSnapshot = AppUpdateSnapshot(
      appVersion: '1.0.10',
      currentPatchNumber: null,
      otaSupported: false,
      otaStatus: UpdateStatus.unavailable,
      binaryUpdate: null,
    );
    expect(cleanSnapshot.hasAnyUpdate, isFalse);
    expect(cleanSnapshot.versionLabel, 'v1.0.10');
  });

  test('applyOtaPatch notifies and invokes restart handler when restartRequired',
      () async {
    final fakeUpdater = _FakeShorebirdUpdater();
    var notified = false;
    var restarted = false;

    final service = AppUpdateService(
      updater: fakeUpdater,
      notifyUpdateReadyHandler: () async {
        notified = true;
      },
      restartAppHandler: () async {
        restarted = true;
        return true;
      },
    );

    final result = await service.applyOtaPatch();
    expect(fakeUpdater.updateCalled, isTrue);
    expect(result, UpdateStatus.restartRequired);
    expect(notified, isTrue);
    expect(restarted, isTrue);

    restarted = false;
    await service.applyOtaPatch(autoRestart: false);
    expect(restarted, isFalse);
  });
}
