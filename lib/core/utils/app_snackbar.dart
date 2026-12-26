import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:streak/app/theme/app_tokens.dart';

enum _Kind { success, error, info, warning }

class AppSnackbar {
  const AppSnackbar._();

  static OverlayEntry? _activeEntry;
  static Timer? _dismissTimer;

  static void dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    final entry = _activeEntry;
    _activeEntry = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
  }

  static void success(
    BuildContext context,
    String message, {
    Duration? duration,
    bool sticky = false,
  }) =>
      _show(
        context,
        message,
        _Kind.success,
        duration: duration,
        sticky: sticky,
      );

  static void action(
    BuildContext context,
    String message, {
    required String label,
    required VoidCallback onPressed,
    Duration? duration,
  }) =>
      _show(
        context,
        message,
        _Kind.info,
        label: label,
        onPressed: onPressed,
        duration: duration,
      );

  static void error(BuildContext context, String message) =>
      _show(context, message, _Kind.error);

  static void info(
    BuildContext context,
    String message, {
    VoidCallback? onTap,
    bool sticky = false,
  }) =>
      _show(context, message, _Kind.info, onTap: onTap, sticky: sticky);

  static void warning(BuildContext context, String message) =>
      _show(context, message, _Kind.warning);

  static void _show(
    BuildContext context,
    String message,
    _Kind kind, {
    String? label,
    VoidCallback? onPressed,
    VoidCallback? onTap,
    Duration? duration,
    bool sticky = false,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null || !overlay.mounted) return;

    dismiss();

    final tokens = context.tokens;
    final (color, icon) = switch (kind) {
      _Kind.success => (tokens.success, LucideIcons.circleCheck),
      _Kind.error => (tokens.danger, LucideIcons.circleX),
      _Kind.info => (tokens.info, LucideIcons.info),
      _Kind.warning => (tokens.warning, LucideIcons.triangleAlert),
    };

    final effectiveDuration = duration ??
        switch (kind) {
          _Kind.success => const Duration(milliseconds: 1500),
          _Kind.info => Duration(milliseconds: label == null ? 1500 : 2500),
          _Kind.warning || _Kind.error => const Duration(milliseconds: 2500),
        };

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) => _TopToastOverlay(
        message: message,
        color: color,
        icon: icon,
        actionLabel: label,
        onAction: onPressed == null
            ? null
            : () {
                dismiss();
                onPressed();
              },
        onTap: onTap == null
            ? null
            : () {
                dismiss();
                onTap();
              },
        sticky: sticky,
        onDismiss: () {
          if (_activeEntry == entry) dismiss();
        },
        onDisposed: () {
          if (_activeEntry == entry) {
            _dismissTimer?.cancel();
            _dismissTimer = null;
            _activeEntry = null;
          }
        },
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);

    if (!sticky) {
      _dismissTimer = Timer(effectiveDuration, () {
        if (_activeEntry == entry) dismiss();
      });
    }
  }
}

class _TopToastOverlay extends StatefulWidget {
  const _TopToastOverlay({
    required this.message,
    required this.color,
    required this.icon,
    required this.sticky,
    required this.onDismiss,
    required this.onDisposed,
    this.actionLabel,
    this.onAction,
    this.onTap,
  });

  final String message;
  final Color color;
  final IconData icon;
  final bool sticky;
  final VoidCallback onDismiss;
  final VoidCallback onDisposed;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onTap;

  @override
  State<_TopToastOverlay> createState() => _TopToastOverlayState();
}

class _TopToastOverlayState extends State<_TopToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.45),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _fade = CurvedAnimation(parent: _anim, curve: Curves.easeOut);
    _anim.forward();
  }

  @override
  void dispose() {
    widget.onDisposed();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: topInset + 10,
      left: 16,
      right: 16,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SlideTransition(
            position: _slide,
            child: FadeTransition(
              opacity: _fade,
              child: Material(
                color: Colors.transparent,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onTap ?? widget.onDismiss,
                  onVerticalDragEnd: (details) {
                    if ((details.primaryVelocity ?? 0) < -80) {
                      widget.onDismiss();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: widget.color,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(widget.icon, color: Colors.white, size: 18),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            widget.message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (widget.actionLabel != null &&
                            widget.onAction != null) ...[
                          const SizedBox(width: 8),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: widget.onAction,
                            child: Text(
                              widget.actionLabel!,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                        if (widget.sticky) ...[
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: widget.onDismiss,
                            child: const Icon(
                              LucideIcons.x,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
