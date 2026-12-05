import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../models/session_credential.dart';
import '../../services/haptic_motion_service.dart';
import '../../services/huflit_auth_service.dart';
import 'tactile_motion.dart';

class HuflitLoginDialog extends StatefulWidget {
  final SessionCredential? currentCredential;
  final ValueChanged<SessionCredential> onLoginSuccess;
  final VoidCallback onLogout;

  const HuflitLoginDialog({
    super.key,
    required this.currentCredential,
    required this.onLoginSuccess,
    required this.onLogout,
  });

  @override
  State<HuflitLoginDialog> createState() => _HuflitLoginDialogState();
}

class _HuflitLoginDialogState extends State<HuflitLoginDialog> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = HuflitAuthService();
  final _shakeController = ShakeController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (!_formKey.currentState!.validate()) {
      _shakeController.shake(amplitude: 12);
      await HapticMotionService.instance.vibrateError();
      return;
    }
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await _authService.login(
      studentId: _usernameController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });

    if (result.success && result.credential != null) {
      await HapticMotionService.instance.vibrateSuccess();
      if (!mounted) return;
      widget.onLoginSuccess(result.credential!);
      Navigator.of(context).pop();
    } else {
      _shakeController.shake(amplitude: 14);
      await HapticMotionService.instance.vibrateError();
      if (!mounted) return;
      setState(() {
        _errorMessage = result.error ?? 'Đăng nhập không thành công';
      });
    }
  }

  Future<void> _handleLogout() async {
    await HapticMotionService.instance.tapMedium();
    await _authService.logout();
    widget.onLogout();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _openPortalInBrowser() async {
    await launchUrl(
      Uri.parse('https://portal.huflit.edu.vn/Login'),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVerified = widget.currentCredential?.role.isHuflit ?? false;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ShakeContainer(
        controller: _shakeController,
        child: GlassSurface(
          borderRadius: BorderRadius.circular(28),
          blurSigma: 18,
          tintColor: AppColors.glassSurfaceLight,
          borderColor: isVerified
              ? AppColors.emeraldPulse.withValues(alpha: 0.45)
              : Colors.white.withValues(alpha: 0.85),
          padding: const EdgeInsets.all(22),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.huflitGlow, AppColors.huflitBlue],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.school_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Cổng Sinh viên HUFLIT',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            isVerified
                                ? 'Role: Sinh viên HUFLIT (Đã xác thực)'
                                : 'Mở khóa định danh MSSV & Danh bạ trường',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isVerified
                                  ? const Color(0xFF059669)
                                  : AppColors.textMuted,
                              fontWeight: isVerified
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.grey),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const Divider(height: 28),
                if (isVerified) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Column(
                      children: [
                        const RadarPulseRing(
                          size: 68,
                          color: AppColors.emeraldPulse,
                          child: CircleAvatar(
                            radius: 26,
                            backgroundColor: AppColors.emeraldPulse,
                            child: Icon(Icons.verified_user_rounded,
                                color: Colors.white, size: 30),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.currentCredential?.fullName ?? 'Sinh viên HUFLIT',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'MSSV: ${widget.currentCredential?.studentId ?? "N/A"}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFF047857),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: _handleLogout,
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Đăng xuất về chế độ Khách'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red[50],
                      foregroundColor: Colors.red[700],
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.red.shade200),
                      ),
                    ),
                  ),
                ] else ...[
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red[50],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.red.shade200),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline_rounded,
                                    color: Colors.red, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _errorMessage!,
                                    style: const TextStyle(
                                        color: Colors.red, fontSize: 12.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        TextFormField(
                          controller: _usernameController,
                          keyboardType: TextInputType.text,
                          decoration: InputDecoration(
                            labelText: 'Mã số sinh viên (MSSV)',
                            hintText: 'VD: 24DH111148',
                            prefixIcon: const Icon(Icons.badge_outlined,
                                color: AppColors.huflitBlue),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: Colors.grey.shade300),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Vui lòng nhập MSSV';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          onFieldSubmitted: (_) => _submitLogin(),
                          decoration: InputDecoration(
                            labelText: 'Mật khẩu cổng Portal HUFLIT',
                            prefixIcon: const Icon(Icons.lock_outline_rounded,
                                color: AppColors.huflitBlue),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: Colors.grey,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: Colors.grey.shade300),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Vui lòng nhập mật khẩu';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0F9FF),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFBAE6FD)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.info_outline_rounded,
                                  size: 16, color: AppColors.huflitBlue),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Dùng mật khẩu cổng portal.huflit.edu.vn (nếu trước giờ chỉ đăng nhập Office 365, bấm Quên mật khẩu trên Portal để đặt).',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.35,
                                    color: Color(0xFF334155),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _openPortalInBrowser,
                            icon: const Icon(Icons.open_in_new_rounded, size: 14),
                            label: const Text(
                              'Mở Portal HUFLIT',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton(
                          onPressed: _isLoading ? null : _submitLogin,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.huflitBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Xác thực sinh viên HUFLIT',
                                  style: TextStyle(
                                      fontSize: 15, fontWeight: FontWeight.w800),
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
