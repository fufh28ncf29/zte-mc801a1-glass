import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/traffic_history_service.dart';
import '../theme/liquid_glass_theme.dart';

/// Interactive Apple Liquid Glass stacked capsule bar chart for hourly / daily
/// historical traffic consumption (Downlink Cyan + Uplink Violet).
class LiquidTrafficBarChart extends StatelessWidget {
  final List<TrafficBucket> buckets;
  final int? selectedIndex;
  final ValueChanged<int> onSelect;
  final double height;

  const LiquidTrafficBarChart({
    super.key,
    required this.buckets,
    required this.selectedIndex,
    required this.onSelect,
    this.height = 176,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    if (buckets.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text('暂无历史采样数据', style: TextStyle(color: p.textSecondary)),
        ),
      );
    }

    final maxBytes = math.max(
      1,
      buckets.map((b) => b.totalBytes).reduce(math.max),
    );
    final dense = buckets.length > 14;

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(buckets.length, (i) {
          final b = buckets[i];
          final active = selectedIndex == i;
          final totalRatio = (b.totalBytes / maxBytes).clamp(0.04, 1.0);
          final txRatio = b.totalBytes == 0 ? 0.0 : (b.txBytes / b.totalBytes).clamp(0.0, 1.0);
          final showLabel = !dense || i == 0 || i == buckets.length - 1 || i % 5 == 0 || active;

          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(i),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: dense ? 1.5 : 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: LayoutBuilder(
                          builder: (ctx, box) {
                            final barHeight = math.max(8.0, box.maxHeight * totalRatio);
                            final txHeight = barHeight * txRatio;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              width: dense ? 7 : 18,
                              height: barHeight,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    p.accentCyan.withOpacity(active ? 1.0 : 0.72),
                                    p.accentBlue.withOpacity(active ? 0.92 : 0.45),
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white.withOpacity(active ? 0.85 : 0.25),
                                  width: active ? 1.2 : 0.7,
                                ),
                                boxShadow: active
                                    ? [
                                        BoxShadow(
                                          color: p.accentCyan.withOpacity(0.45),
                                          blurRadius: 12,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: Container(
                                  height: txHeight.clamp(0.0, barHeight),
                                  decoration: BoxDecoration(
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(10),
                                    ),
                                    color: p.accentViolet.withOpacity(active ? 0.95 : 0.75),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 15,
                      child: showLabel
                          ? Text(
                              b.label,
                              maxLines: 1,
                              overflow: TextOverflow.visible,
                              style: TextStyle(
                                fontSize: dense ? 9 : 10,
                                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                color: active ? p.textPrimary : p.textTertiary,
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
