import 'package:flutter_test/flutter_test.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';
import 'package:client/models/app_update_info.dart';
import 'package:client/services/app_update_service.dart';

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
}
