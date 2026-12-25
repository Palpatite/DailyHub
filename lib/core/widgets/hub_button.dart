import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/app/theme/hub_motion.dart';
import 'package:material_ui/material_ui.dart';

class HubButton extends StatefulWidget {
  const HubButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.secondary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool secondary;

  @override
  State<HubButton> createState() => _HubButtonState();
}

class _HubButtonState extends State<HubButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final bg = widget.secondary
        ? scheme.primary.withValues(alpha: 0.14)
        : scheme.primary;
    final fg = widget.secondary ? scheme.primary : scheme.onPrimary;

    return Listener(
      onPointerDown: widget.onPressed == null
          ? null
          : (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: HubMotion.fast,
        curve: HubMotion.springy,
        child: FilledButton(
          onPressed: widget.onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            shape: const StadiumBorder(),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 16),
                const SizedBox(width: 6),
              ],
              Text(
                widget.label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
