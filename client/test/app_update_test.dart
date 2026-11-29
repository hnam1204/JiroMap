import 'package:flutter_test/flutter_test.dart';
import 'package:client/services/app_update_service.dart';

void main() {
  test('compares semantic app versions correctly', () {
    expect(VersionComparator.isNewer('v1.0.2', '1.0.1'), isTrue);
    expect(VersionComparator.isNewer('1.0.1+9', '1.0.1+1'), isFalse);
    expect(VersionComparator.isNewer('1.0.0', '1.0.0'), isFalse);
    expect(VersionComparator.isNewer('2.0.0', '1.9.9'), isTrue);
  });
}
