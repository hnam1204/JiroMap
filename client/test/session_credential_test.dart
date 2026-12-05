import 'package:flutter_test/flutter_test.dart';
import 'package:client/models/session_credential.dart';

void main() {
  test('parses a valid session credential and normalizes UTC expiry', () {
    final credential = SessionCredential.fromJson({
      'token': 'signed-token',
      'userId': 'u_device',
      'expiresAt': '2030-01-01T00:00:00+07:00',
    });

    expect(credential.token, 'signed-token');
    expect(credential.userId, 'u_device');
    expect(credential.expiresAt.isUtc, isTrue);
    expect(credential.isExpired, isFalse);
  });

  test('rejects incomplete credentials', () {
    expect(
      () => SessionCredential.fromJson({'token': 'only-token'}),
      throwsFormatException,
    );
  });

  test('marks expired credentials as expired', () {
    final credential = SessionCredential(
      token: 'signed-token',
      userId: 'u_device',
      expiresAt: DateTime.utc(2020),
    );

    expect(credential.isExpired, isTrue);
  });
}
