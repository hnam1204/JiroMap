import 'package:flutter/material.dart';

class ToastService {
  static OverlayEntry? _activeToast;

  static void show(
    BuildContext context, {
    required String message,
    IconData icon = Icons.info_outline_rounded,
    Color iconColor = const Color(0xFF3B82F6),
  }) {
    _activeToast?.remove();
    final overlay = Overlay.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: topInset + 12,
        left: 16,
        right: 16,
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xF2111827), // Kính tối màu cao cấp
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0x33FFFFFF)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40000000),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: iconColor, size: 16),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    _activeToast = overlayEntry;
    overlay.insert(overlayEntry);
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (identical(_activeToast, overlayEntry)) {
        overlayEntry.remove();
        _activeToast = null;
      }
    });
  }
}
