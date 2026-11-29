import 'dart:async';
import 'package:flutter/material.dart';

class ToastService {
  static OverlayEntry? _activeToast;
  static _ToastHandle? _activeHandle;

  static void show(
    BuildContext context, {
    required String message,
    IconData icon = Icons.info_outline_rounded,
    Color iconColor = const Color(0xFF3B82F6),
    Duration duration = const Duration(milliseconds: 2200),
  }) {
    _removeActive();
    final overlay = Overlay.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final handle = _ToastHandle();
    late final OverlayEntry overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (_) => _ToastOverlay(
        handle: handle,
        topInset: topInset,
        message: message,
        icon: icon,
        iconColor: iconColor,
        duration: duration,
        onDismissed: () {
          if (identical(_activeToast, overlayEntry)) {
            _activeToast = null;
            _activeHandle = null;
          }
          overlayEntry.remove();
        },
      ),
    );

    _activeToast = overlayEntry;
    _activeHandle = handle;
    overlay.insert(overlayEntry);
  }

  static void toggle(
    BuildContext context, {
    required String message,
    IconData icon = Icons.info_outline_rounded,
    Color iconColor = const Color(0xFF3B82F6),
  }) {
    if (_activeToast != null) {
      _activeHandle?.dismiss();
      return;
    }
    show(
      context,
      message: message,
      icon: icon,
      iconColor: iconColor,
      duration: const Duration(seconds: 5),
    );
  }

  static void _removeActive() {
    _activeHandle = null;
    _activeToast?.remove();
    _activeToast = null;
  }
}

class _ToastHandle {
  VoidCallback? _dismissCallback;

  void dismiss() => _dismissCallback?.call();
}

class _ToastOverlay extends StatefulWidget {
  final _ToastHandle handle;
  final double topInset;
  final String message;
  final IconData icon;
  final Color iconColor;
  final Duration duration;
  final VoidCallback onDismissed;

  const _ToastOverlay({
    required this.handle,
    required this.topInset,
    required this.message,
    required this.icon,
    required this.iconColor,
    required this.duration,
    required this.onDismissed,
  });

  @override
  State<_ToastOverlay> createState() => _ToastOverlayState();
}

class _ToastOverlayState extends State<_ToastOverlay> {
  Timer? _timer;
  bool _visible = true;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    widget.handle._dismissCallback = _dismiss;
    _timer = Timer(widget.duration, _dismiss);
  }

  void _dismiss() {
    if (_dismissed) return;
    _dismissed = true;
    if (mounted) setState(() => _visible = false);
    Future<void>.delayed(const Duration(milliseconds: 250), () {
      if (mounted) widget.onDismissed();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.handle._dismissCallback = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: widget.topInset + 12,
      left: 16,
      right: 16,
      child: Center(
        child: AnimatedOpacity(
          opacity: _visible ? 1 : 0,
          duration: const Duration(milliseconds: 250),
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xF2111827),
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
                    Icon(widget.icon, color: widget.iconColor, size: 16),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        widget.message,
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
  }
}
