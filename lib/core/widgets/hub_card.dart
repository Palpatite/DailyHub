import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/app/theme/hub_motion.dart';
import 'package:material_ui/material_ui.dart';

class HubCard extends StatefulWidget {
  const HubCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = HubMotion.cardRadius,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  State<HubCard> createState() => _HubCardState();
}

class _HubCardState extends State<HubCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final container = AnimatedContainer(
      duration: HubMotion.fast,
      curve: HubMotion.emphasized,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(color: context.tokens.cardBorder, width: 1),
      ),
      child: widget.child,
    );

    if (widget.onTap == null) return container;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: HubMotion.fast,
        curve: HubMotion.springy,
        child: container,
      ),
    );
  }
}
