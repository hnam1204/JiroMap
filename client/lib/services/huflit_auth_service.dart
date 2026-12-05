import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/constants/app_constants.dart';
import '../models/session_credential.dart';
import 'session_service.dart';

class HuflitAuthResult {
  final bool success;
  final String? error;
  final SessionCredential? credential;

  const HuflitAuthResult({
    required this.success,
    this.error,
    this.credential,
  });
}

class HuflitCampusSpot {
  final String id;
  final String name;
  final String shortName;
  final double lat;
  final double lng;

  const HuflitCampusSpot({
    required this.id,
    required this.name,
    required this.shortName,
    required this.lat,
    required this.lng,
  });

  factory HuflitCampusSpot.fromJson(Map<String, dynamic> json) {
    return HuflitCampusSpot(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'HUFLIT',
      shortName: json['shortName']?.toString() ?? 'HUFLIT',
      lat: (json['lat'] as num?)?.toDouble() ?? 10.776019,
      lng: (json['lng'] as num?)?.toDouble() ?? 106.667397,
    );
  }
}

class HuflitDirectoryPeer {
  final String userId;
  final String studentId;
  final String fullName;
  final bool online;

  const HuflitDirectoryPeer({
    required this.userId,
    required this.studentId,
    required this.fullName,
    required this.online,
  });

  factory HuflitDirectoryPeer.fromJson(Map<String, dynamic> json) {
    return HuflitDirectoryPeer(
      userId: json['userId']?.toString() ?? '',
      studentId: json['studentId']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      online: json['online'] == true,
    );
  }
}

class HuflitDirectoryResult {
  final bool allowed;
  final String? error;
  final List<HuflitCampusSpot> campuses;
  final List<HuflitDirectoryPeer> students;

  const HuflitDirectoryResult({
    required this.allowed,
    this.error,
    this.campuses = const [],
    this.students = const [],
  });
}

class HuflitAuthService {
  final SessionService _sessionService = SessionService();

  Future<HuflitAuthResult> login({
    required String studentId,
    required String password,
  }) async {
    try {
      final verifyEndpoint = AppConstants.huflitVerifyEndpoint;

      final response = await http
          .post(
            verifyEndpoint,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'username': studentId.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 12));

      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

      if (response.statusCode == 200 &&
          data['success'] == true &&
          data['session'] is Map<String, dynamic>) {
        final sessionData = data['session'] as Map<String, dynamic>;
        final credential = SessionCredential.fromJson(sessionData);
        await _sessionService.saveCredential(credential);
        return HuflitAuthResult(success: true, credential: credential);
      } else {
        final errorMsg =
            data['error']?.toString() ?? 'Đăng nhập không thành công';
        return HuflitAuthResult(success: false, error: errorMsg);
      }
    } catch (e) {
      return HuflitAuthResult(
        success: false,
        error: 'Lỗi kết nối cổng xác thực HUFLIT: $e',
      );
    }
  }

  Future<HuflitDirectoryResult> fetchDirectory({required String token}) async {
    try {
      final response = await http
          .post(
            AppConstants.huflitDirectoryEndpoint,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'token': token}),
          )
          .timeout(const Duration(seconds: 8));
      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

      if (response.statusCode == 403) {
        return HuflitDirectoryResult(
          allowed: false,
          error: data['error']?.toString() ?? 'Yêu cầu tài khoản HUFLIT',
        );
      }
      if (response.statusCode != 200) {
        return HuflitDirectoryResult(
          allowed: false,
          error: data['error']?.toString() ??
              'Không thể tải danh bạ HUFLIT (${response.statusCode})',
        );
      }

      final campuses = (data['campuses'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(HuflitCampusSpot.fromJson)
          .toList();
      final students = (data['students'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(HuflitDirectoryPeer.fromJson)
          .toList();

      return HuflitDirectoryResult(
        allowed: true,
        campuses: campuses,
        students: students,
      );
    } catch (e) {
      return HuflitDirectoryResult(
        allowed: false,
        error: 'Lỗi tải danh bạ HUFLIT: $e',
      );
    }
  }

  Future<void> logout() async {
    await _sessionService.clearCached();
  }
}
