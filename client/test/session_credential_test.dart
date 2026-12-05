import 'package:flutter_test/flutter_test.dart';
import 'package:client/models/app_role.dart';
import 'package:client/models/session_credential.dart';

void main() {
  test('parses a valid guest session credential and normalizes UTC expiry', () {
    final credential = SessionCredential.fromJson({
      'token': 'signed-token',
      'userId': 'u_device',
      'expiresAt': '2030-01-01T00:00:00+07:00',
    });

    expect(credential.token, 'signed-token');
    expect(credential.userId, 'u_device');
    expect(credential.role, AppRole.guest);
    expect(credential.isHuflit, isFalse);
    expect(credential.expiresAt.isUtc, isTrue);
    expect(credential.isExpired, isFalse);
  });

  test('parses huflit role explicitly and from isHuflit flag', () {
    final byRole = SessionCredential.fromJson({
      'token': 'signed-token',
      'userId': 'sv_24DH111148',
      'studentId': '24DH111148',
      'fullName': 'Nguyễn Hải Nam',
      'role': 'huflit',
      'expiresAt': '2030-01-01T00:00:00Z',
    });
    final byFlag = SessionCredential.fromJson({
      'token': 'signed-token',
      'userId': 'sv_24DH111148',
      'isHuflit': true,
      'expiresAt': '2030-01-01T00:00:00Z',
    });

    expect(byRole.role, AppRole.huflit);
    expect(byRole.isHuflit, isTrue);
    expect(byFlag.role, AppRole.huflit);
    expect(byFlag.isHuflit, isTrue);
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
