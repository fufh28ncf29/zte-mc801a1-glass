import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/traffic_history_service.dart';
import '../state/router_controller.dart';
import '../theme/liquid_glass_theme.dart';
import '../utils/formatters.dart';
import '../widgets/adaptive_glass_layout.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sparkline_chart.dart';
import '../widgets/traffic_bar_chart.dart';

/// Dedicated Real-Time Throughput & Historical Traffic Consumption Analytics screen.
/// Adapts seamlessly across iPhone, iPhone Duo (hinge-safe dual pane), and iPad mini 8.
class TrafficAnalyticsScreen extends StatefulWidget {
  const TrafficAnalyticsScreen({super.key});

  @override
  State<TrafficAnalyticsScreen> createState() => _TrafficAnalyticsScreenState();
}

class _TrafficAnalyticsScreenState extends State<TrafficAnalyticsScreen> {
  int _range = 1; // 0 = 24小时, 1 = 近7天, 2 = 近30天
  int? _selectedBar;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<RouterController>();
    final t = ctrl.telemetry;
    final p = LiquidGlassPalette.of(context);
    final metrics = AdaptiveGlassMetrics.of(context);
    final demo = ctrl.api.profile.demoMode;

    final List<TrafficBucket> buckets = _range == 0
        ? ctrl.trafficHistory.last24Hours(demoMode: demo)
        : (_range == 1
            ? ctrl.trafficHistory.lastNDays(7, demoMode: demo)
            : ctrl.trafficHistory.lastNDays(30, demoMode: demo));

    final int activeIdx = (_selectedBar != null && _selectedBar! < buckets.length)
        ? _selectedBar!
        : (buckets.isEmpty ? 0 : buckets.length - 1);
    final TrafficBucket? focused = buckets.isEmpty ? null : buckets[activeIdx];

    final int rangeRx = buckets.fold(0, (acc, b) => acc + b.rxBytes);
    final int rangeTx = buckets.fold(0, (acc, b) => acc + b.txBytes);
    final int rangeTotal = rangeRx + rangeTx;

    final int monthlyTotal = t.monthlyRxBytes + t.monthlyTxBytes;
    final double limitGb = double.tryParse(t.dataLimitSize.split('_').first) ?? 500;
    final int limitBytes = (limitGb * 1024 * 1024 * 1024).round();
    final double ratio = limitBytes > 0 ? (monthlyTotal / limitBytes).clamp(0.0, 1.0) : 0.0;

    final int dayOfMonth = DateTime.now().day.clamp(1, 31);
    final int projectedMonthBytes = (monthlyTotal / dayOfMonth * 30).round();
    final double avgDl = ctrl.downloadHistory.isEmpty
        ? 0
        : ctrl.downloadHistory.reduce((a, b) => a + b) / ctrl.downloadHistory.length;

    final realtimePane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. REAL-TIME THROUGHPUT & PEAK WAVEFORM
        LiquidGlassCard(
          tint: p.accentCyan,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSectionHeader(
                title: '实时流量速率监控',
                icon: CupertinoIcons.waveform_path_ecg,
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: p.accentMint.withOpacity(0.18),
                  ),
                  child: Text(
                    '3s 实时采样',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: p.accentMint,
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _BigTrafficStat(
                      label: '实时下行',
                      value: Formatters.formatSpeed(t.rxBps),
                      sub: '峰值 ${ctrl.peakDownloadMbps.toStringAsFixed(1)} Mbps',
                      color: p.accentCyan,
                    ),
                  ),
                  Container(width: 1, height: 48, color: p.divider),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 14),
                      child: _BigTrafficStat(
                        label: '实时上行',
                        value: Formatters.formatSpeed(t.txBps),
                        sub: '峰值 ${ctrl.peakUploadMbps.toStringAsFixed(1)} Mbps',
                        color: p.accentViolet,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ThroughputSparkline(
                downloadSamples: ctrl.downloadHistory,
                uploadSamples: ctrl.uploadHistory,
                downloadColor: p.accentCyan,
                uploadColor: p.accentViolet,
                height: 102,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _SmallPillMetric(
                      label: '近期平均下行',
                      value: '${avgDl.toStringAsFixed(1)} Mbps',
                      color: p.accentBlue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SmallPillMetric(
                      label: '本次会话总量',
                      value: Formatters.formatBytes(t.sessionRxBytes + t.sessionTxBytes),
                      color: p.accentMint,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SmallPillMetric(
                      label: '已在线时长',
                      value: Formatters.formatDuration(t.sessionSeconds),
                      color: p.accentViolet,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. MONTHLY CYCLE QUOTA & FORECAST
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSectionHeader(
                title: '本月消耗与月底预测',
                icon: CupertinoIcons.calendar_today,
                trailing: LiquidGlassButton(
                  label: '校准流量',
                  compact: true,
                  onPressed: () => _showCalibrateSheet(context, ctrl),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    Formatters.formatBytes(monthlyTotal),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: p.textPrimary,
                    ),
                  ),
                  Text(
                    '上限 ${limitGb.toInt()} GB (${(ratio * 100).toStringAsFixed(1)}%)',
                    style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 11,
                  color: p.divider,
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: ratio,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: LinearGradient(
                          colors: [p.accentBlue, p.accentCyan, p.accentMint],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              GlassInfoRow(
                label: '本月下行 / 上行',
                value:
                    '↓ ${Formatters.formatBytes(t.monthlyRxBytes)}  ↑ ${Formatters.formatBytes(t.monthlyTxBytes)}',
              ),
              GlassInfoRow(
                label: '日均消耗速率',
                value: '${Formatters.formatBytes((monthlyTotal / dayOfMonth).round())} / 天',
              ),
              GlassInfoRow(
                label: '预计月底总消耗',
                value: Formatters.formatBytes(projectedMonthBytes),
                valueColor: projectedMonthBytes > limitBytes ? p.accentAmber : p.accentMint,
              ),
            ],
          ),
        ),
      ],
    );

    final historyPane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 3. HISTORICAL CONSUMPTION INTERACTIVE BAR CHART
        LiquidGlassCard(
          tint: p.accentViolet,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GlassSectionHeader(
                title: '历史消耗流量统计',
                icon: CupertinoIcons.chart_bar_fill,
              ),
              LiquidGlassCard(
                borderRadius: 16,
                blurSigma: 12,
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    _RangeChip(
                      label: '今日 24h',
                      active: _range == 0,
                      onTap: () => setState(() {
                        _range = 0;
                        _selectedBar = null;
                      }),
                    ),
                    _RangeChip(
                      label: '近 7 天',
                      active: _range == 1,
                      onTap: () => setState(() {
                        _range = 1;
                        _selectedBar = null;
                      }),
                    ),
                    _RangeChip(
                      label: '近 30 天',
                      active: _range == 2,
                      onTap: () => setState(() {
                        _range = 2;
                        _selectedBar = null;
                      }),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (focused != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: p.inputFill,
                    border: Border.all(color: p.glassBorderTop.withOpacity(0.35)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '选中时段: ${focused.label} (${focused.key})',
                              style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '总计 ${Formatters.formatBytes(focused.totalBytes)}',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '↓ ${Formatters.formatBytes(focused.rxBytes)}',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: p.accentCyan),
                          ),
                          Text(
                            '↑ ${Formatters.formatBytes(focused.txBytes)}',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: p.accentViolet),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              LiquidTrafficBarChart(
                buckets: buckets,
                selectedIndex: activeIdx,
                onSelect: (idx) => setState(() => _selectedBar = idx),
                height: 184,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _LegendDot(color: p.accentCyan, label: '下行 (RX)'),
                  const SizedBox(width: 14),
                  _LegendDot(color: p.accentViolet, label: '上行 (TX)'),
                  const Spacer(),
                  Text(
                    '区间合计 ${Formatters.formatBytes(rangeTotal)}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. HISTORICAL PERIOD BREAKDOWN LIST
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSectionHeader(
                title: '最近消耗明细',
                icon: CupertinoIcons.list_bullet_below_rectangle,
                trailing: LiquidGlassButton(
                  label: '清空本地记录',
                  compact: true,
                  accent: p.accentCoral,
                  onPressed: () async {
                    await ctrl.trafficHistory.clearHistory();
                    await ctrl.refreshTelemetryOnly();
                  },
                ),
              ),
              ...buckets.reversed.take(7).map(
                    (b) => GlassInfoRow(
                      label: '${b.label} (${b.key})',
                      value:
                          '${Formatters.formatBytes(b.totalBytes)}  (↓${Formatters.formatBytes(b.rxBytes)})',
                    ),
                  ),
            ],
          ),
        ),
      ],
    );

    return RefreshIndicator(
      onRefresh: ctrl.refreshAll,
      color: p.accentBlue,
      child: ListView(
        padding: metrics.pagePadding,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '实时与历史流量统计',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      '实时速率波形 · 分时/按日/按月历史消耗 · 月底配额预测',
                      style: TextStyle(fontSize: 12, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          HingeAwareDualPane(
            leftPane: realtimePane,
            rightPane: historyPane,
          ),
        ],
      ),
    );
  }

  void _showCalibrateSheet(BuildContext context, RouterController ctrl) {
    final currentGb =
        ((ctrl.telemetry.monthlyRxBytes + ctrl.telemetry.monthlyTxBytes) /
                (1024 * 1024 * 1024))
            .toStringAsFixed(2);
    final usedCtrl = TextEditingController(text: currentGb);

    showLiquidGlassSheet(
      context: context,
      title: '手工校准已用流量 (FLOW_CALIBRATION_MANUAL)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassTextField(
            controller: usedCtrl,
            label: '运营商账单当前已用流量 (GB)',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: LiquidGlassButton(
                  label: '清零计数器',
                  accent: LiquidGlassPalette.of(context).accentCoral,
                  onPressed: () async {
                    await ctrl.api.resetTrafficCounter();
                    await ctrl.refreshTelemetryOnly();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: LiquidGlassButton(
                  label: '应用校准',
                  filled: true,
                  onPressed: () async {
                    final v = double.tryParse(usedCtrl.text.trim());
                    if (v != null && v >= 0) {
                      await ctrl.api.calibrateMonthlyTraffic(v);
                      await ctrl.refreshTelemetryOnly();
                    }
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BigTrafficStat extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final Color color;

  const _BigTrafficStat({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: p.textSecondary)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(sub, style: TextStyle(fontSize: 11, color: p.textTertiary)),
      ],
    );
  }
}

class _SmallPillMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SmallPillMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: color.withOpacity(p.isDark ? 0.14 : 0.10),
        border: Border.all(color: color.withOpacity(0.32)),
      ),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, color: p.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _RangeChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _RangeChip({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            gradient: active
                ? LinearGradient(colors: [p.accentBlue, p.accentCyan])
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? Colors.white : p.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 11.5, color: p.textSecondary)),
      ],
    );
  }
}
