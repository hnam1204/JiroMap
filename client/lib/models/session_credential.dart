class SessionCredential {
  final String token;
  final String userId;
  final DateTime expiresAt;
  final String? studentId;
  final String? fullName;
  final bool isHuflit;

  const SessionCredential({
    required this.token,
    required this.userId,
    required this.expiresAt,
    this.studentId,
    this.fullName,
    this.isHuflit = false,
  });

  factory SessionCredential.fromJson(Map<String, dynamic> json) {
    final token = json['token']?.toString() ?? '';
    final userId = json['userId']?.toString() ?? '';
    final expiresAt = DateTime.tryParse(json['expiresAt']?.toString() ?? '');
    if (token.isEmpty || userId.isEmpty || expiresAt == null) {
      throw const FormatException('Invalid session credential');
    }
    return SessionCredential(
      token: token,
      userId: userId,
      expiresAt: expiresAt.toUtc(),
      studentId: json['studentId']?.toString(),
      fullName: json['fullName']?.toString(),
      isHuflit: json['isHuflit'] == true,
    );
  }

  bool get isExpired => !expiresAt.isAfter(DateTime.now().toUtc());
}
