import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/app_update_info.dart';

class UpdateBanner extends StatefulWidget {
  final AppUpdateSnapshot snapshot;
  final Future<void> Function() onApplyOta;
  final Future<bool> Function(AppUpdateInfo update,
      {ValueChanged<double>? onProgress}) onOpenBinary;
  final VoidCallback onDismiss;

  const UpdateBanner({
    super.key,
    required this.snapshot,
    required this.onApplyOta,
    required this.onOpenBinary,
    required this.onDismiss,
  });

  @override
  State<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends State<UpdateBanner>
    with SingleTickerProviderStateMixin {
  bool _isDownloading = false;
  double? _binaryProgress;
  String? _errorText;
  late final AnimationController _entryController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    )..forward();
    _fadeAnimation =
        CurvedAnimation(parent: _entryController, curve: Curves.easeOut);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.25),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    ));
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
  }

  Future<void> _handleOtaUpdate() async {
    if (_isDownloading) return;
    setState(() {
      _isDownloading = true;
      _errorText = null;
    });
    try {
      await widget.onApplyOta();
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = 'Không thể tải bản vá: $e');
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  Future<void> _handleBinaryUpdate(AppUpdateInfo update) async {
    if (_isDownloading) return;
    setState(() {
      _isDownloading = true;
      _binaryProgress = 0.0;
      _errorText = null;
    });
    try {
      await widget.onOpenBinary(
        update,
        onProgress: (p) {
          if (mounted) setState(() => _binaryProgress = p);
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = 'Không thể tải bản cài đặt: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _binaryProgress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    final isRestart = snapshot.needsRestart;
    final isOta = snapshot.hasOtaPatch;
    final binary = snapshot.binaryUpdate;

    final accentColor = isRestart
        ? AppColors.emeraldPulse
        : AppColors.accentBlue;

    final title = _errorText != null
        ? _errorText!
        : isRestart
            ? 'Đã tải bản cập nhật! Mở lại app để áp dụng.'
            : isOta
                ? 'Đã có bản cập nhật OTA mới'
                : 'Có phiên bản mới: v${binary?.version ?? ""}';

    final buttonLabel = isOta ? 'Cập nhật' : 'Tải về';

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.glassSurfaceLight,
            borderRadius: BorderRadius.circular(AppTokens.cardRadius),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.35),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: 0.16),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: _isDownloading
                    ? Padding(
                        padding: const EdgeInsets.all(8),
                        child: CircularProgressIndicator(
                          value: _binaryProgress != null && _binaryProgress! > 0
                              ? _binaryProgress
                              : null,
                          strokeWidth: 2.2,
                          color: accentColor,
                        ),
                      )
                    : Icon(
                        isRestart
                            ? Icons.restart_alt_rounded
                            : Icons.system_update_rounded,
                        color: accentColor,
                        size: 18,
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _isDownloading
                      ? (_binaryProgress != null && _binaryProgress! > 0
                          ? 'Đang tải bản cập nhật ${(_binaryProgress! * 100).toInt()}%...'
                          : 'Đang tải bản cập nhật trong app...')
                      : title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTokens.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
              if (!isRestart && !_isDownloading && (isOta || binary != null)) ...[
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: isOta
                      ? _handleOtaUpdate
                      : () => _handleBinaryUpdate(binary!),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    minimumSize: const Size(0, 34),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    buttonLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 4),
              InkWell(
                onTap: widget.onDismiss,
                borderRadius: BorderRadius.circular(14),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: AppTokens.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
