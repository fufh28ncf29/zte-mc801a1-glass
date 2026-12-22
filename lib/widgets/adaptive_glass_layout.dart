import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/liquid_glass_theme.dart';
import 'liquid_glass.dart';

/// Device ergonomics classification targeting iPhone, iPhone Duo (foldable),
/// and iPad mini 8 (portrait / landscape / Stage Manager).
enum GlassFormFactor {
  compactPhone,
  iphoneDuoUnfolded,
  ipadMiniPortrait,
  ipadMiniLandscape,
}

class AdaptiveGlassMetrics {
  final GlassFormFactor formFactor;
  final Size screenSize;
  final Rect? verticalHinge;
  final Rect? horizontalHinge;

  const AdaptiveGlassMetrics({
    required this.formFactor,
    required this.screenSize,
    this.verticalHinge,
    this.horizontalHinge,
  });

  bool get isCompact => formFactor == GlassFormFactor.compactPhone;
  bool get isDuoUnfolded => formFactor == GlassFormFactor.iphoneDuoUnfolded;
  bool get isIpadMini =>
      formFactor == GlassFormFactor.ipadMiniPortrait ||
      formFactor == GlassFormFactor.ipadMiniLandscape;
  bool get useDualPane => formFactor != GlassFormFactor.compactPhone;
  bool get useExpandedSidebar => formFactor == GlassFormFactor.ipadMiniLandscape;
  bool get useCompactRail =>
      formFactor == GlassFormFactor.iphoneDuoUnfolded ||
      formFactor == GlassFormFactor.ipadMiniPortrait;

  /// Horizontal safe gutter between dual panes (respects physical hinge width if present).
  double get paneGutter {
    if (verticalHinge != null && verticalHinge!.width > 8) {
      return verticalHinge!.width + 16;
    }
    return isDuoUnfolded ? 22 : 16;
  }

  EdgeInsets get pagePadding {
    switch (formFactor) {
      case GlassFormFactor.compactPhone:
        return const EdgeInsets.fromLTRB(16, 12, 16, 118);
      case GlassFormFactor.iphoneDuoUnfolded:
        return const EdgeInsets.fromLTRB(14, 14, 18, 28);
      case GlassFormFactor.ipadMiniPortrait:
        return const EdgeInsets.fromLTRB(16, 16, 20, 28);
      case GlassFormFactor.ipadMiniLandscape:
        return const EdgeInsets.fromLTRB(18, 18, 24, 28);
    }
  }

  String get deviceBadge {
    switch (formFactor) {
      case GlassFormFactor.compactPhone:
        return 'iPhone';
      case GlassFormFactor.iphoneDuoUnfolded:
        return 'iPhone Duo';
      case GlassFormFactor.ipadMiniPortrait:
        return 'iPad mini';
      case GlassFormFactor.ipadMiniLandscape:
        return 'iPad mini';
    }
  }

  static AdaptiveGlassMetrics of(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final aspect = size.height == 0 ? 1.0 : size.width / size.height;

    Rect? vHinge;
    Rect? hHinge;
    for (final f in mq.displayFeatures) {
      if (f.type == ui.DisplayFeatureType.hinge ||
          f.type == ui.DisplayFeatureType.fold) {
        if (f.bounds.height >= f.bounds.width) {
          vHinge = f.bounds;
        } else {
          hHinge = f.bounds;
        }
      }
    }

    if (vHinge != null) {
      return AdaptiveGlassMetrics(
        formFactor: GlassFormFactor.iphoneDuoUnfolded,
        screenSize: size,
        verticalHinge: vHinge,
        horizontalHinge: hHinge,
      );
    }

    if (size.width >= 920) {
      return AdaptiveGlassMetrics(
        formFactor: GlassFormFactor.ipadMiniLandscape,
        screenSize: size,
        horizontalHinge: hHinge,
      );
    }

    if (size.width >= 600) {
      // Near-square unfolded dual-screen form factor (iPhone Duo ~7.8" inner display)
      if (aspect >= 0.78 && aspect <= 1.28) {
        return AdaptiveGlassMetrics(
          formFactor: GlassFormFactor.iphoneDuoUnfolded,
          screenSize: size,
          horizontalHinge: hHinge,
        );
      }
      return AdaptiveGlassMetrics(
        formFactor: GlassFormFactor.ipadMiniPortrait,
        screenSize: size,
        horizontalHinge: hHinge,
      );
    }

    return AdaptiveGlassMetrics(
      formFactor: GlassFormFactor.compactPhone,
      screenSize: size,
      horizontalHinge: hHinge,
    );
  }
}

/// Hinge-safe dual-pane container for iPhone Duo unfolded & iPad mini 8.
/// On compact phones it stacks [leftPane] and [rightPane] vertically;
/// on unfolded iPhone Duo / iPad mini 8 it renders two balanced optical panes
/// separated by a hinge-safe gutter so no glass card straddles the fold seam.
class HingeAwareDualPane extends StatelessWidget {
  final Widget leftPane;
  final Widget rightPane;
  final double leftFlex;
  final double rightFlex;
  final double verticalSpacing;

  const HingeAwareDualPane({
    super.key,
    required this.leftPane,
    required this.rightPane,
    this.leftFlex = 1.0,
    this.rightFlex = 1.0,
    this.verticalSpacing = 14,
  });

  @override
  Widget build(BuildContext context) {
    final m = AdaptiveGlassMetrics.of(context);
    if (!m.useDualPane) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          leftPane,
          SizedBox(height: verticalSpacing),
          rightPane,
        ],
      );
    }

    final int lf = (leftFlex * 10).round();
    final int rf = (rightFlex * 10).round();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: lf, child: leftPane),
        SizedBox(width: m.paneGutter),
        Expanded(flex: rf, child: rightPane),
      ],
    );
  }
}

/// Floating Apple Liquid Glass Navigation Rail (compact for iPhone Duo / iPad mini 8 portrait)
/// and Expanded iPadOS 26 Sidebar (for iPad mini 8 landscape).
class LiquidGlassSideNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;
  final List<LiquidNavItem> items;
  final int smsBadge;
  final bool expanded;
  final String routerHost;
  final String networkBadge;
  final bool isDemoMode;
  final bool isDark;
  final VoidCallback onToggleTheme;

  const LiquidGlassSideNav({
    super.key,
    required this.currentIndex,
    required this.onChanged,
    required this.items,
    required this.expanded,
    required this.routerHost,
    required this.networkBadge,
    required this.isDemoMode,
    required this.isDark,
    required this.onToggleTheme,
    this.smsBadge = 0,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return SafeArea(
      right: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 12, expanded ? 8 : 6, 12),
        child: SizedBox(
          width: expanded ? 228 : 74,
          child: LiquidGlassCard(
            borderRadius: 32,
            blurSigma: 30,
            padding: EdgeInsets.symmetric(
              horizontal: expanded ? 12 : 8,
              vertical: 14,
            ),
            child: Column(
              children: [
                if (expanded) ...[
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          gradient: LinearGradient(
                            colors: [p.accentBlue, p.accentCyan],
                          ),
                        ),
                        child: const Icon(
                          CupertinoIcons.antenna_radiowaves_left_right,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ZTE Glass',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              '$routerHost · $networkBadge',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 10.5, color: p.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ] else ...[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      gradient: LinearGradient(
                        colors: [p.accentBlue, p.accentCyan],
                      ),
                    ),
                    child: const Icon(
                      CupertinoIcons.antenna_radiowaves_left_right,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: List.generate(items.length, (i) {
                        final item = items[i];
                        final active = i == currentIndex;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: _SideNavTile(
                            item: item,
                            active: active,
                            expanded: expanded,
                            badge: i == 3 ? smsBadge : 0,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              onChanged(i);
                            },
                          ),
                        );
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Divider(height: 1, color: p.divider),
                const SizedBox(height: 10),
                if (expanded)
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: (isDemoMode ? p.accentViolet : p.accentMint)
                              .withOpacity(0.20),
                        ),
                        child: Text(
                          isDemoMode ? 'DEMO' : 'LIVE',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: isDemoMode ? p.accentViolet : p.accentMint,
                          ),
                        ),
                      ),
                      const Spacer(),
                      CupertinoButton(
                        padding: const EdgeInsets.all(6),
                        minSize: 32,
                        onPressed: onToggleTheme,
                        child: Icon(
                          isDark
                              ? CupertinoIcons.sun_max_fill
                              : CupertinoIcons.moon_stars_fill,
                          size: 18,
                          color: p.textPrimary,
                        ),
                      ),
                    ],
                  )
                else
                  CupertinoButton(
                    padding: const EdgeInsets.all(8),
                    minSize: 36,
                    onPressed: onToggleTheme,
                    child: Icon(
                      isDark
                          ? CupertinoIcons.sun_max_fill
                          : CupertinoIcons.moon_stars_fill,
                      size: 19,
                      color: p.textPrimary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SideNavTile extends StatefulWidget {
  final LiquidNavItem item;
  final bool active;
  final bool expanded;
  final int badge;
  final VoidCallback onTap;

  const _SideNavTile({
    required this.item,
    required this.active,
    required this.expanded,
    required this.badge,
    required this.onTap,
  });

  @override
  State<_SideNavTile> createState() => _SideNavTileState();
}

class _SideNavTileState extends State<_SideNavTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(
            horizontal: widget.expanded ? 12 : 4,
            vertical: widget.expanded ? 11 : 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: widget.active
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      p.accentBlue.withOpacity(p.isDark ? 0.42 : 0.24),
                      p.accentCyan.withOpacity(p.isDark ? 0.20 : 0.14),
                    ],
                  )
                : (_hovered
                    ? LinearGradient(
                        colors: [
                          p.glassFillTop.withOpacity(0.55),
                          p.glassFillBottom.withOpacity(0.35),
                        ],
                      )
                    : null),
            border: widget.active
                ? Border.all(
                    color: Colors.white.withOpacity(p.isDark ? 0.36 : 0.78),
                    width: 1,
                  )
                : null,
          ),
          child: widget.expanded
              ? Row(
                  children: [
                    Icon(
                      widget.active ? widget.item.activeIcon : widget.item.icon,
                      size: 19,
                      color: widget.active ? p.accentBlue : p.textSecondary,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        widget.item.label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: widget.active ? FontWeight.w700 : FontWeight.w500,
                          color: widget.active ? p.textPrimary : p.textSecondary,
                        ),
                      ),
                    ),
                    if (widget.badge > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: p.accentCoral,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          widget.badge > 99 ? '99+' : '${widget.badge}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          widget.active ? widget.item.activeIcon : widget.item.icon,
                          size: 20,
                          color: widget.active ? p.accentBlue : p.textSecondary,
                        ),
                        if (widget.badge > 0)
                          Positioned(
                            right: -7,
                            top: -5,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: p.accentCoral,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${widget.badge}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: widget.active ? FontWeight.w700 : FontWeight.w500,
                        color: widget.active ? p.textPrimary : p.textSecondary,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
