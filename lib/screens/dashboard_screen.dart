import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/router_models.dart';
import '../state/router_controller.dart';
import '../theme/liquid_glass_theme.dart';
import '../utils/formatters.dart';
import '../widgets/adaptive_glass_layout.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sparkline_chart.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<RouterController>();
    final t = ctrl.telemetry;
    final p = LiquidGlassPalette.of(context);
    final rsrpRate = Formatters.rateRsrp(t.activeRsrp, p);
    final sinrRate = Formatters.rateSinr(t.activeSinr, p);

    final monthlyBytes = t.monthlyRxBytes + t.monthlyTxBytes;
    final limitGb = double.tryParse(t.dataLimitSize.split('_').first) ?? 500;
    final limitBytes = (limitGb * 1024 * 1024 * 1024).round();
    final usageRatio = limitBytes > 0 ? (monthlyBytes / limitBytes).clamp(0.0, 1.0) : 0.0;
    final metrics = AdaptiveGlassMetrics.of(context);

    final heroLeftPane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. HERO 5G CONNECTION & THROUGHPUT GLASS CARD
        LiquidGlassCard(
          tint: t.isConnected ? p.accentBlue : p.accentCoral,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: LinearGradient(
                        colors: [
                          p.accentBlue.withOpacity(0.9),
                          p.accentCyan.withOpacity(0.75),
                        ],
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(CupertinoIcons.antenna_radiowaves_left_right,
                            color: Colors.white, size: 14),
                        const SizedBox(width: 5),
                        Text(
                          t.networkType.isEmpty ? '5G' : t.networkType,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.provider.isEmpty ? '蜂窝网络' : t.provider,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          '${Formatters.describeNetworkType(t.networkType)} · ${t.nr5gBand.isNotEmpty ? t.nr5gBand : t.wanActiveBand}',
                          style: TextStyle(fontSize: 12, color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  CupertinoSwitch(
                    value: t.isConnected,
                    activeTrackColor: p.accentMint,
                    onChanged: (v) async {
                      await ctrl.api.setMobileData(v);
                      await ctrl.refreshTelemetryOnly();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _SpeedMetricTile(
                      label: '实时下行',
                      value: Formatters.formatSpeed(t.rxBps),
                      icon: CupertinoIcons.arrow_down_circle_fill,
                      color: p.accentCyan,
                    ),
                  ),
                  Container(width: 1, height: 38, color: p.divider),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 14),
                      child: _SpeedMetricTile(
                        label: '实时上行',
                        value: Formatters.formatSpeed(t.txBps),
                        icon: CupertinoIcons.arrow_up_circle_fill,
                        color: p.accentViolet,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ThroughputSparkline(
                downloadSamples: ctrl.downloadHistory,
                uploadSamples: ctrl.uploadHistory,
                downloadColor: p.accentCyan,
                uploadColor: p.accentViolet,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. j0sp0r SIMPLE OVERVIEW 2x2 GLASS METRICS
        Row(
          children: [
            Expanded(
              child: _MiniGlassStat(
                title: '信号强度 (RSRP)',
                value: t.activeRsrp != null ? '${t.activeRsrp!.toInt()} dBm' : '—',
                badge: rsrpRate.label,
                badgeColor: rsrpRate.color,
                icon: CupertinoIcons.waveform_path_ecg,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MiniGlassStat(
                title: '信号质量 (SINR)',
                value: t.activeSinr != null ? '${t.activeSinr!.toStringAsFixed(1)} dB' : '—',
                badge: sinrRate.label,
                badgeColor: sinrRate.color,
                icon: CupertinoIcons.sparkles,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MiniGlassStat(
                title: '载波聚合 / 频段',
                value: '${t.activeCarrierCount} 载波并发',
                badge: t.nr5gBand.isNotEmpty
                    ? t.nr5gBand
                    : (t.ltePcellBand.isEmpty ? 'LTE' : t.ltePcellBand),
                badgeColor: p.accentBlue,
                icon: CupertinoIcons.layers_alt_fill,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MiniGlassStat(
                title: 'DNS 模式',
                value: t.dnsMode == 'manual'
                    ? (t.primaryDns.isEmpty ? '手动' : t.primaryDns)
                    : '运营商自动',
                badge: t.dnsMode == 'manual' ? 'CUSTOM' : 'AUTO',
                badgeColor: t.dnsMode == 'manual' ? p.accentMint : p.textSecondary,
                icon: CupertinoIcons.globe,
              ),
            ),
          ],
        ),
      ],
    );

    final detailsRightPane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 3. MONTHLY TRAFFIC & SESSION GLASS CARD
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSectionHeader(
                title: '流量统计与套餐限额',
                icon: CupertinoIcons.chart_bar_alt_fill,
                trailing: LiquidGlassButton(
                  label: '设置限额',
                  compact: true,
                  onPressed: () => _showTrafficLimitSheet(context, ctrl),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '本月已用 ${Formatters.formatBytes(monthlyBytes)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  Text(
                    t.dataLimitEnabled
                        ? '${(usageRatio * 100).toStringAsFixed(1)}% / ${limitGb.toInt()} GB'
                        : '未设上限',
                    style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 10,
                  color: p.divider,
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: usageRatio,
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
                label: '本次会话流量',
                value:
                    '↓ ${Formatters.formatBytes(t.sessionRxBytes)}  ↑ ${Formatters.formatBytes(t.sessionTxBytes)}',
              ),
              GlassInfoRow(
                label: '在线时长 / 在线终端',
                value:
                    '${Formatters.formatDuration(t.sessionSeconds)} · ${ctrl.devices.where((d) => d.isOnline).length > 0 ? ctrl.devices.where((d) => d.isOnline).length : t.connectedDevicesCount} 台在线',
              ),
              GlassInfoRow(label: 'WAN IPv4', value: t.wanIp),
              GlassInfoRow(label: 'WAN IPv6', value: t.wanIpv6),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3.5 LAST LOGIN AUDIT & LOGIN IP GLASS CARD
        LiquidGlassCard(
          tint: p.accentViolet,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSectionHeader(
                title: '上次登录信息与登录 IP',
                icon: CupertinoIcons.person_crop_circle_badge_checkmark,
                trailing: Text(
                  ctrl.activeProfile.vendor.shortTag,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.accentViolet,
                  ),
                ),
              ),
              GlassInfoRow(
                label: '上次登录时间',
                value: t.loginAudit.lastLoginTime.isEmpty ? '暂无记录' : t.loginAudit.lastLoginTime,
              ),
              GlassInfoRow(
                label: '上次登录 IP',
                value: t.loginAudit.lastLoginIp.isEmpty ? '—' : t.loginAudit.lastLoginIp,
                valueColor: p.accentCyan,
              ),
              GlassInfoRow(
                label: '登录状态 / 当前本机 IP',
                value:
                    '${t.loginAudit.lastLoginState.isEmpty ? '正常' : t.loginAudit.lastLoginState} · ${t.loginAudit.currentClientIp.isEmpty ? '—' : t.loginAudit.currentClientIp}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. THERMAL SENSORS & QUICK HARDWARE CONTROLS
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GlassSectionHeader(
                title: '硬件温控与快捷控制',
                icon: CupertinoIcons.thermometer,
              ),
              Row(
                children: [
                  Expanded(
                    child: _TempChip(
                      label: '4G 基带',
                      temp: t.tempMdm.isEmpty ? '—' : '${t.tempMdm}°C',
                      color: p.accentCyan,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TempChip(
                      label: '5G 模组',
                      temp: t.temp5g.isEmpty ? '—' : '${t.temp5g}°C',
                      color: p.accentAmber,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TempChip(
                      label: 'Wi-Fi 6',
                      temp: t.tempWifi.isEmpty ? '—' : '${t.tempWifi}°C',
                      color: p.accentMint,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

          // ONE-TAP MULTI-CPE QUICK SWITCHER BAR (Huawei H153-381 <-> ZTE MC801A1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ...ctrl.profiles.map(
                  (prof) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: LiquidGlassChip(
                      label: '${prof.vendor == CpeVendor.huaweiH153 ? '华为' : '中兴'} · ${prof.host}',
                      selected: prof.id == ctrl.activeProfileId,
                      accent: prof.vendor == CpeVendor.huaweiH153 ? p.accentCyan : p.accentBlue,
                      onTap: () async {
                        if (prof.id == ctrl.activeProfileId) return;
                        final res = await ctrl.switchProfile(prof.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('${prof.name}: ${res.message}')),
                          );
                        }
                      },
                    ),
                  ),
                ),
                LiquidGlassChip(
                  label: '+ 管理/切换设备',
                  selected: false,
                  onTap: () => _showConnectionSheet(context, ctrl),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  LiquidGlassButton(
                    label: t.nightModeLedEnabled ? '夜间熄灯: 开' : '夜间熄灯: 关',
                    icon: CupertinoIcons.moon_fill,
                    compact: true,
                    filled: t.nightModeLedEnabled,
                    accent: p.accentViolet,
                    onPressed: () async {
                      await ctrl.api.setNightModeLed(!t.nightModeLedEnabled);
                      await ctrl.refreshTelemetryOnly();
                    },
                  ),
                  LiquidGlassButton(
                    label: t.antExternalEnabled ? '外置天线: 开' : '内置天线',
                    icon: CupertinoIcons.dot_radiowaves_left_right,
                    compact: true,
                    filled: t.antExternalEnabled,
                    accent: p.accentCyan,
                    onPressed: () async {
                      await ctrl.api.setExternalAntenna(!t.antExternalEnabled);
                      await ctrl.refreshTelemetryOnly();
                    },
                  ),
                  LiquidGlassButton(
                    label: '重启路由器',
                    icon: CupertinoIcons.restart,
                    compact: true,
                    accent: p.accentCoral,
                    onPressed: () => _confirmReboot(context, ctrl),
                  ),
                ],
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
          // Top Floating Glass Brand Bar
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            t.modelName.isEmpty ? ctrl.activeProfile.name : t.modelName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.7,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            gradient: LinearGradient(
                              colors: [
                                (ctrl.api.profile.demoMode ? p.accentViolet : p.accentMint)
                                    .withOpacity(0.85),
                                p.accentBlue.withOpacity(0.75),
                              ],
                            ),
                          ),
                          child: Text(
                            ctrl.api.profile.demoMode ? 'DEMO' : 'LIVE',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${ctrl.api.profile.host} · ${ctrl.activeProfile.vendor.shortTag} · ${t.firmwareVersion.isEmpty ? '已就绪' : t.firmwareVersion}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              if (metrics.isCompact) ...[
                _GlassCircleAction(
                  icon: ctrl.themeMode == ThemeMode.dark
                      ? CupertinoIcons.sun_max_fill
                      : CupertinoIcons.moon_stars_fill,
                  onTap: ctrl.toggleTheme,
                ),
                const SizedBox(width: 8),
              ],
              _GlassCircleAction(
                icon: CupertinoIcons.slider_horizontal_3,
                onTap: () => _showConnectionSheet(context, ctrl),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // ONE-TAP MULTI-CPE QUICK SWITCHER BAR (Huawei H153-381 <-> ZTE MC801A1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ...ctrl.profiles.map(
                  (prof) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: LiquidGlassChip(
                      label: '${prof.vendor == CpeVendor.huaweiH153 ? '华为' : '中兴'} · ${prof.host}',
                      selected: prof.id == ctrl.activeProfileId,
                      accent: prof.vendor == CpeVendor.huaweiH153 ? p.accentCyan : p.accentBlue,
                      onTap: () async {
                        if (prof.id == ctrl.activeProfileId) return;
                        final res = await ctrl.switchProfile(prof.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('${prof.name}: ${res.message}')),
                          );
                        }
                      },
                    ),
                  ),
                ),
                LiquidGlassChip(
                  label: '+ 管理/切换设备',
                  selected: false,
                  onTap: () => _showConnectionSheet(context, ctrl),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (ctrl.lastError != null)
            LiquidGlassCard(
              tint: p.accentCoral,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(CupertinoIcons.exclamationmark_triangle_fill,
                      color: p.accentCoral, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      ctrl.lastError!,
                      style: TextStyle(fontSize: 12.5, color: p.textPrimary),
                    ),
                  ),
                  LiquidGlassButton(
                    label: '演示',
                    compact: true,
                    accent: p.accentViolet,
                    onPressed: () => ctrl.saveProfileAndConnect(
                      ctrl.api.profile.copyWith(demoMode: true),
                    ),
                  ),
                ],
              ),
            ),

          HingeAwareDualPane(
            leftPane: heroLeftPane,
            rightPane: detailsRightPane,
          ),
        ],
      ),
    );
  }

  void _showConnectionSheet(BuildContext context, RouterController ctrl) {
    RouterProfile editing = ctrl.activeProfile;
    final nameCtrl = TextEditingController(text: editing.name);
    final hostCtrl = TextEditingController(text: editing.host);
    final userCtrl = TextEditingController(text: editing.username);
    final pwdCtrl = TextEditingController(text: editing.password);
    CpeVendor vendor = editing.vendor;
    bool demo = editing.demoMode;

    showLiquidGlassSheet(
      context: context,
      title: '多设备 CPE 管理与切换',
      child: StatefulBuilder(
        builder: (ctx, setState) {
          final p = LiquidGlassPalette.of(ctx);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('已保存的 CPE 设备（点击快速切换）',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.textSecondary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ...ctrl.profiles.map((prof) => LiquidGlassChip(
                        label: '${prof.name} (${prof.host})',
                        selected: prof.id == editing.id,
                        onTap: () => setState(() {
                          editing = prof;
                          nameCtrl.text = prof.name;
                          hostCtrl.text = prof.host;
                          userCtrl.text = prof.username;
                          pwdCtrl.text = prof.password;
                          vendor = prof.vendor;
                          demo = prof.demoMode;
                        }),
                      )),
                  LiquidGlassChip(
                    label: '+ 新建 CPE',
                    selected: false,
                    accent: p.accentMint,
                    onTap: () => setState(() {
                      editing = RouterProfile(
                        id: 'cpe-${DateTime.now().millisecondsSinceEpoch}',
                        name: '新 5G CPE 设备',
                        vendor: CpeVendor.huaweiH153,
                        host: '192.168.8.1',
                        password: '',
                      );
                      nameCtrl.text = editing.name;
                      hostCtrl.text = editing.host;
                      userCtrl.text = editing.username;
                      pwdCtrl.text = editing.password;
                      vendor = editing.vendor;
                      demo = false;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text('设备厂商协议',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  LiquidGlassChip(
                    label: '华为 H153-381 (HiLink)',
                    selected: vendor == CpeVendor.huaweiH153,
                    accent: p.accentCyan,
                    onTap: () => setState(() {
                      vendor = CpeVendor.huaweiH153;
                      if (hostCtrl.text == '192.168.100.1') hostCtrl.text = '192.168.8.1';
                    }),
                  ),
                  LiquidGlassChip(
                    label: '中兴 MC801A1 (goform)',
                    selected: vendor == CpeVendor.zteMc801a1,
                    accent: p.accentBlue,
                    onTap: () => setState(() {
                      vendor = CpeVendor.zteMc801a1;
                      if (hostCtrl.text == '192.168.8.1') hostCtrl.text = '192.168.100.1';
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GlassTextField(controller: nameCtrl, label: '设备备注名'),
              const SizedBox(height: 10),
              GlassTextField(
                controller: hostCtrl,
                label: '管理后台 IP 地址',
                hint: vendor.defaultHost,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: GlassTextField(
                      controller: userCtrl,
                      label: '账号 (默认 admin)',
                      hint: 'admin',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GlassTextField(
                      controller: pwdCtrl,
                      label: '管理员密码',
                      obscureText: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('离线演示模式 (仿真当前厂商数据)',
                      style: TextStyle(fontSize: 13, color: p.textPrimary)),
                  CupertinoSwitch(
                    value: demo,
                    activeTrackColor: p.accentViolet,
                    onChanged: (v) => setState(() => demo = v),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (ctrl.profiles.length > 1) ...[
                    LiquidGlassButton(
                      label: '删除',
                      accent: p.accentCoral,
                      onPressed: () async {
                        await ctrl.deleteProfile(editing.id);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: LiquidGlassButton(
                      label: '保存并立即连接',
                      icon: CupertinoIcons.link,
                      filled: true,
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        final res = await ctrl.saveProfileAndConnect(
                          RouterProfile(
                            id: editing.id,
                            name: nameCtrl.text.trim().isEmpty
                                ? vendor.displayName
                                : nameCtrl.text.trim(),
                            vendor: vendor,
                            host: hostCtrl.text.trim(),
                            username: userCtrl.text.trim().isEmpty
                                ? 'admin'
                                : userCtrl.text.trim(),
                            password: pwdCtrl.text,
                            demoMode: demo,
                          ),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(res.message)),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  void _showTrafficLimitSheet(BuildContext context, RouterController ctrl) {
    final limitCtrl = TextEditingController(
        text: ctrl.telemetry.dataLimitSize.split('_').first);
    final alertCtrl = TextEditingController(text: ctrl.telemetry.dataAlertPercent);
    final dayCtrl = TextEditingController(text: ctrl.telemetry.trafficClearDate);
    bool enabled = ctrl.telemetry.dataLimitEnabled;

    showLiquidGlassSheet(
      context: context,
      title: '流量套餐限额设置',
      child: StatefulBuilder(
        builder: (ctx, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('启用月度流量提醒'),
                CupertinoSwitch(
                  value: enabled,
                  onChanged: (v) => setState(() => enabled = v),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GlassTextField(controller: limitCtrl, label: '月度总流量 (GB)', keyboardType: TextInputType.number),
            const SizedBox(height: 10),
            GlassTextField(controller: alertCtrl, label: '告警阈值 (%)', keyboardType: TextInputType.number),
            const SizedBox(height: 10),
            GlassTextField(controller: dayCtrl, label: '每月清零日 (1-31)', keyboardType: TextInputType.number),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: LiquidGlassButton(
                    label: '清零统计',
                    accent: LiquidGlassPalette.of(ctx).accentCoral,
                    onPressed: () async {
                      await ctrl.api.resetTrafficCounter();
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: LiquidGlassButton(
                    label: '保存设置',
                    filled: true,
                    onPressed: () async {
                      await ctrl.api.setTrafficLimit(
                        enabled: enabled,
                        limitGb: limitCtrl.text.trim(),
                        alertPercent: alertCtrl.text.trim(),
                        clearDate: dayCtrl.text.trim(),
                      );
                      await ctrl.refreshTelemetryOnly();
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _confirmReboot(BuildContext context, RouterController ctrl) {
    showLiquidGlassSheet(
      context: context,
      title: '确认重启 MC801A1？',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '重启过程大约需要 60 秒，期间所有设备的 5G/Wi-Fi 网络将暂时中断。',
            style: TextStyle(color: LiquidGlassPalette.of(context).textSecondary),
          ),
          const SizedBox(height: 16),
          LiquidGlassButton(
            label: '立即重启路由器',
            icon: CupertinoIcons.restart,
            filled: true,
            accent: LiquidGlassPalette.of(context).accentCoral,
            onPressed: () async {
              Navigator.of(context).pop();
              await ctrl.api.rebootRouter();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('已发送 REBOOT_DEVICE 指令，路由器正在重启…')),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

class _GlassCircleAction extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _GlassCircleAction({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return LiquidGlassCard(
      borderRadius: 20,
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      child: Icon(icon, size: 19, color: p.textPrimary),
    );
  }
}

class _SpeedMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _SpeedMetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(label, style: TextStyle(fontSize: 12, color: p.textSecondary)),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: p.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _MiniGlassStat extends StatelessWidget {
  final String title;
  final String value;
  final String badge;
  final Color badgeColor;
  final IconData icon;

  const _MiniGlassStat({
    required this.title,
    required this.value,
    required this.badge,
    required this.badgeColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return LiquidGlassCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: badgeColor),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: badgeColor.withOpacity(0.4)),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: p.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _TempChip extends StatelessWidget {
  final String label;
  final String temp;
  final Color color;

  const _TempChip({required this.label, required this.temp, required this.color});

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: color.withOpacity(p.isDark ? 0.14 : 0.10),
        border: Border.all(color: color.withOpacity(0.32)),
      ),
      child: Column(
        children: [
          Text(
            temp,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 11, color: p.textSecondary)),
        ],
      ),
    );
  }
}
