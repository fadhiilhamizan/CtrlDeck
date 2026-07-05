/// The tactile deck button — spring physics on press, glow states, and
/// haptic click. Every press must feel physical.
library;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../core/protocol/models.dart';
import '../../ui/haptics.dart';
import '../../ui/icons.dart';
import '../../ui/theme.dart';

class DeckButton extends StatefulWidget {
  const DeckButton({
    super.key,
    required this.config,
    required this.onPressed,
    required this.onLongPress,
    this.flash,
  });

  final ButtonConfig config;
  final VoidCallback onPressed;
  final VoidCallback onLongPress;

  /// Transient action feedback: null = idle, true = success, false = error.
  final bool? flash;

  @override
  State<DeckButton> createState() => _DeckButtonState();
}

class _DeckButtonState extends State<DeckButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scale;
  bool _pressed = false;

  // Under-damped spring → a subtle mechanical overshoot on release.
  static const _spring = SpringDescription(mass: 1, stiffness: 500, damping: 13);

  @override
  void initState() {
    super.initState();
    _scale = AnimationController(
      vsync: this,
      lowerBound: 0.80,
      upperBound: 1.12,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  void _down(TapDownDetails _) {
    setState(() => _pressed = true);
    Haptics.tap();
    _scale.animateTo(0.90,
        duration: const Duration(milliseconds: 60), curve: Curves.easeOutCubic);
  }

  void _springBack() {
    setState(() => _pressed = false);
    _scale.animateWith(SpringSimulation(_spring, _scale.value, 1.0, 6));
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.config.style;
    final accent = colorFromHex(style.fg, fallback: CtrlColors.cyan);

    final Color borderColor;
    final Color glowColor;
    if (widget.flash == true) {
      borderColor = CtrlColors.green;
      glowColor = CtrlColors.green;
    } else if (widget.flash == false) {
      borderColor = CtrlColors.red;
      glowColor = CtrlColors.red;
    } else {
      borderColor = accent.withOpacity(_pressed ? 0.9 : (style.glow ? 0.5 : 0.25));
      glowColor = accent;
    }

    final gradient = style.gradient;
    final decoration = BoxDecoration(
      color: gradient == null ? colorFromHex(style.bg) : null,
      gradient: gradient != null && gradient.length >= 2
          ? LinearGradient(
              colors: [colorFromHex(gradient[0]), colorFromHex(gradient[1])],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            )
          : null,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: borderColor, width: 1.4),
      boxShadow: [
        if (style.glow || _pressed || widget.flash != null)
          BoxShadow(
            color: glowColor.withOpacity(_pressed ? 0.45 : 0.18),
            blurRadius: _pressed ? 22 : 12,
            spreadRadius: _pressed ? 1 : 0,
          ),
      ],
    );

    return GestureDetector(
      onTapDown: _down,
      onTapUp: (_) => _springBack(),
      onTapCancel: _springBack,
      onTap: widget.onPressed,
      onLongPress: () {
        _springBack();
        widget.onLongPress();
      },
      child: ScaleTransition(
        scale: _scale,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: decoration,
          padding: const EdgeInsets.all(6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(builtinIcon(widget.config.icon?.ref), color: accent, size: 30),
                if ((widget.config.label ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    widget.config.label!.toUpperCase(),
                    style: TextStyle(
                      color: accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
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

/// An unassigned grid cell — dashed outline, tap to create a button.
class EmptyCell extends StatelessWidget {
  const EmptyCell({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: CtrlColors.line, width: 1),
          color: CtrlColors.bg,
        ),
        child: const Center(
          child: Icon(Icons.add, color: CtrlColors.line, size: 22),
        ),
      ),
    );
  }
}
