import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/liquid_glass_theme.dart';

/// Animated fluid aurora mesh backdrop that gives Apple Liquid Glass its
/// living optical refraction behind every translucent pane.
class LiquidAuroraBackdrop extends StatefulWidget {
  final Widget child;
  const LiquidAuroraBackdrop({super.key, required this.child});

  @override
  State<LiquidAuroraBackdrop> createState() => _LiquidAuroraBackdropState();
}

class _LiquidAuroraBackdropState extends State<LiquidAuroraBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return Stack(
      children: [
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value * 2 * math.pi;
              return CustomPaint(
                painter: _AuroraMeshPainter(palette: p, phase: t),
              );
            },
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _AuroraMeshPainter extends CustomPainter {
  final LiquidGlassPalette palette;
  final double phase;

  _AuroraMeshPainter({required this.palette, required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = palette.baseCanvas,
    );

    final blobs = [
      (
        Offset(
          size.width * (0.2 + 0.14 * math.sin(phase)),
          size.height * (0.14 + 0.08 * math.cos(phase * 0.9)),
        ),
        size.width * 0.78,
        palette.meshStops[0],
      ),
      (
        Offset(
          size.width * (0.85 + 0.12 * math.cos(phase * 0.8)),
          size.height * (0.28 + 0.1 * math.sin(phase * 1.1)),
        ),
        size.width * 0.72,
        palette.meshStops[1],
      ),
      (
        Offset(
          size.width * (0.25 + 0.16 * math.cos(phase * 1.2)),
          size.height * (0.72 + 0.1 * math.sin(phase)),
        ),
        size.width * 0.82,
        palette.meshStops[2],
      ),
      (
        Offset(
          size.width * (0.78 + 0.1 * math.sin(phase * 0.7)),
          size.height * (0.84 + 0.08 * math.cos(phase * 1.3)),
        ),
        size.width * 0.68,
        palette.meshStops[3],
      ),
    ];

    for (final (center, radius, color) in blobs) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withOpacity(palette.isDark ? 0.85 : 0.92),
            color.withOpacity(0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AuroraMeshPainter old) =>
      old.phase != phase || old.palette.isDark != palette.isDark;
}

/// Core Apple Liquid Glass surface container:
/// - Real Gaussian BackdropFilter blur
/// - Directional translucent refractive gradient fill
/// - Luminous specular top-left rim highlight border
/// - Subtle outer depth shadow
class LiquidGlassCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double blurSigma;
  final Color? tint;
  final VoidCallback? onTap;

  const LiquidGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.borderRadius = 26,
    this.blurSigma = 24,
    this.tint,
    this.onTap,
  });

  @override
  State<LiquidGlassCard> createState() => _LiquidGlassCardState();
}

class _LiquidGlassCardState extends State<LiquidGlassCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    final radius = BorderRadius.circular(widget.borderRadius);

    final topFill = widget.tint != null
        ? Color.alphaBlend(
            widget.tint!.withOpacity(p.isDark ? 0.16 : 0.14), p.glassFillTop)
        : p.glassFillTop;
    final bottomFill = widget.tint != null
        ? Color.alphaBlend(
            widget.tint!.withOpacity(p.isDark ? 0.06 : 0.05), p.glassFillBottom)
        : p.glassFillBottom;

    Widget content = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        margin: widget.margin,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: p.glassShadow,
              blurRadius: _hovered ? 34 : 28,
              spreadRadius: _hovered ? -6 : -8,
              offset: Offset(0, _hovered ? 16 : 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(
                sigmaX: widget.blurSigma, sigmaY: widget.blurSigma),
            child: CustomPaint(
              foregroundPainter: _SpecularRimPainter(
                borderRadius: widget.borderRadius,
                topColor: _hovered ? p.glassHighlight : p.glassBorderTop,
                bottomColor: p.glassBorderBottom,
                specularGlow: p.glassHighlight,
              ),
              child: Container(
                padding: widget.padding,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [topFill, bottomFill],
                  ),
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.onTap != null) {
      content = GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap!();
        },
        behavior: HitTestBehavior.opaque,
        child: content,
      );
    }
    return content;
  }
}

/// Paints the signature Apple Liquid Glass specular edge refraction:
/// brighter top-left rim light fading smoothly into softer bottom-right rim.
class _SpecularRimPainter extends CustomPainter {
  final double borderRadius;
  final Color topColor;
  final Color bottomColor;
  final Color specularGlow;

  _SpecularRimPainter({
    required this.borderRadius,
    required this.topColor,
    required this.bottomColor,
    required this.specularGlow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.6),
      Radius.circular(borderRadius),
    );

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.35, 0.7, 1.0],
        colors: [
          specularGlow,
          topColor,
          bottomColor,
          topColor.withOpacity(0.32),
        ],
      ).createShader(rect);

    canvas.drawRRect(rrect, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _SpecularRimPainter old) =>
      old.borderRadius != borderRadius || old.topColor != topColor;
}

/// Liquid Glass tactile pill button with spring scale feedback.
class LiquidGlassButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color? accent;
  final bool filled;
  final bool compact;
  final bool loading;

  const LiquidGlassButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.accent,
    this.filled = false,
    this.compact = false,
    this.loading = false,
  });

  @override
  State<LiquidGlassButton> createState() => _LiquidGlassButtonState();
}

class _LiquidGlassButtonState extends State<LiquidGlassButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    final accent = widget.accent ?? p.accentBlue;
    final enabled = widget.onPressed != null && !widget.loading;

    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled
          ? (_) {
              setState(() => _pressed = false);
              HapticFeedback.lightImpact();
              widget.onPressed?.call();
            }
          : null,
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Opacity(
          opacity: enabled ? 1.0 : 0.45,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(widget.compact ? 14 : 18),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.compact ? 12 : 16,
                  vertical: widget.compact ? 8 : 12,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.compact ? 14 : 18),
                  gradient: widget.filled
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            accent.withOpacity(0.92),
                            accent.withOpacity(0.68),
                          ],
                        )
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            accent.withOpacity(p.isDark ? 0.24 : 0.16),
                            accent.withOpacity(p.isDark ? 0.10 : 0.08),
                          ],
                        ),
                  border: Border.all(
                    color: widget.filled
                        ? Colors.white.withOpacity(0.42)
                        : accent.withOpacity(0.45),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.loading)
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: widget.filled ? Colors.white : accent,
                        ),
                      )
                    else if (widget.icon != null)
                      Icon(
                        widget.icon,
                        size: widget.compact ? 15 : 17,
                        color: widget.filled ? Colors.white : (p.isDark ? Colors.white : accent),
                      ),
                    if (widget.icon != null || widget.loading)
                      const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        widget.label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: widget.compact ? 12.5 : 14,
                          fontWeight: FontWeight.w600,
                          color: widget.filled ? Colors.white : p.textPrimary,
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

/// Selectable Liquid Glass Chip (used for Band Lock, Network Mode, DNS presets).
class LiquidGlassChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color? accent;
  final VoidCallback onTap;

  const LiquidGlassChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    final activeColor = accent ?? p.accentBlue;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    activeColor.withOpacity(0.95),
                    activeColor.withOpacity(0.68),
                  ],
                )
              : LinearGradient(
                  colors: [p.glassFillTop, p.glassFillBottom],
                ),
          border: Border.all(
            color: selected
                ? Colors.white.withOpacity(0.55)
                : p.glassBorderTop.withOpacity(0.5),
            width: 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: activeColor.withOpacity(0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  )
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Colors.white : p.textPrimary,
          ),
        ),
      ),
    );
  }
}

/// Floating Apple Liquid Glass Pill Tab Bar (iOS 26 style).
class LiquidGlassFloatingNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;
  final List<LiquidNavItem> items;
  final int smsBadge;
  final int smsBadgeIndex;

  const LiquidGlassFloatingNav({
    super.key,
    required this.currentIndex,
    required this.onChanged,
    required this.items,
    this.smsBadge = 0,
    this.smsBadgeIndex = 3,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: LiquidGlassCard(
          borderRadius: 34,
          blurSigma: 30,
          padding: const EdgeInsets.all(6),
          child: Row(
            children: List.generate(items.length, (i) {
              final active = i == currentIndex;
              final item = items[i];
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(i);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: active
                          ? LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                p.accentBlue.withOpacity(p.isDark ? 0.42 : 0.24),
                                p.accentCyan.withOpacity(p.isDark ? 0.20 : 0.14),
                              ],
                            )
                          : null,
                      border: active
                          ? Border.all(
                              color: Colors.white.withOpacity(p.isDark ? 0.35 : 0.75),
                              width: 1,
                            )
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(
                              active ? item.activeIcon : item.icon,
                              size: 21,
                              color: active ? p.accentBlue : p.textSecondary,
                            ),
                            if (i == smsBadgeIndex && smsBadge > 0)
                              Positioned(
                                right: -8,
                                top: -5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: p.accentCoral,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    smsBadge > 99 ? '99+' : '$smsBadge',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                            color: active ? p.textPrimary : p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class LiquidNavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  const LiquidNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

/// Clean translucent key-value info row inside a Liquid Glass card.
class GlassInfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final Widget? trailing;

  const GlassInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: p.textSecondary),
            ),
          ),
          Expanded(
            flex: 6,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    value.isEmpty ? '—' : value,
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: valueColor ?? p.textPrimary,
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 6),
                  trailing!,
                ]
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Glass text field styled to match iOS 26 translucent inputs.
class GlassTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool obscureText;
  final TextInputType? keyboardType;
  final int maxLines;

  const GlassTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.obscureText = false,
    this.keyboardType,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          maxLines: maxLines,
          style: TextStyle(fontSize: 14, color: p.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: p.textTertiary),
            filled: true,
            fillColor: p.inputFill,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: p.glassBorderTop.withOpacity(0.45)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: p.glassBorderTop.withOpacity(0.35)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: p.accentBlue, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

/// Section header with icon and optional trailing widget.
class GlassSectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget? trailing;

  const GlassSectionHeader({
    super.key,
    required this.title,
    required this.icon,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: LinearGradient(
                colors: [
                  p.accentBlue.withOpacity(0.35),
                  p.accentCyan.withOpacity(0.18),
                ],
              ),
              border: Border.all(color: Colors.white.withOpacity(0.35)),
            ),
            child: Icon(icon, size: 15, color: p.accentBlue),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: p.textPrimary,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Shows a Liquid Glass modal bottom sheet with blurred glass surface.
Future<T?> showLiquidGlassSheet<T>({
  required BuildContext context,
  required String title,
  required Widget child,
}) {
  final p = LiquidGlassPalette.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        bottom: MediaQuery.of(ctx).viewInsets.bottom + 12,
      ),
      child: LiquidGlassCard(
        borderRadius: 30,
        blurSigma: 32,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4.5,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: p.textTertiary.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minSize: 28,
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Icon(CupertinoIcons.xmark_circle_fill,
                        color: p.textTertiary, size: 24),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ),
      ),
    ),
  );
}
