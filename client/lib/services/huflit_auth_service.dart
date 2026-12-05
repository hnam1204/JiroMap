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

      final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

      if (response.statusCode == 200 &&
          data['success'] == true &&
          data['session'] is Map<String, dynamic>) {
        final sessionData = data['session'] as Map<String, dynamic>;
        final credential = SessionCredential.fromJson(sessionData);
        await _sessionService.saveCredential(credential);
        return HuflitAuthResult(success: true, credential: credential);
      } else {
        final errorMsg = data['error']?.toString() ?? 'Đăng nhập không thành công';
        return HuflitAuthResult(success: false, error: errorMsg);
      }
    } catch (e) {
      return HuflitAuthResult(
        success: false,
        error: 'Lỗi kết nối cổng xác thực HUFLIT: $e',
      );
    }
  }

  Future<void> logout() async {
    await _sessionService.clearCached();
  }
}
