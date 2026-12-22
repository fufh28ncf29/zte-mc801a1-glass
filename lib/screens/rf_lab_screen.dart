import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/router_controller.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/adaptive_glass_layout.dart';
import '../widgets/liquid_glass.dart';

/// Complete j0sp0r/ZTE-MC801-change-DNS + MC801A1 Hidden RF Engineering Lab:
/// - Detailed 5G NR / 4G LTE / CA telemetry & gNodeB/eNodeB decoder
/// - Network Mode switcher (SET_BEARER_PREFERENCE)
/// - Visual 5G NR Band Lock (WAN_PERFORM_NR5G_BAND_LOCK / SA-NSA)
/// - Visual 4G LTE 128-bit BigInt Band Lock (BAND_SELECT)
/// - Safe APN-preserving Custom DNS Override (APN_PROC_EX)
/// - LTE PCI/EARFCN & 5G NR Cell Lock
/// - Built-in Signal Positioning Detector & Watchdog
class RfLabScreen extends StatefulWidget {
  const RfLabScreen({super.key});

  @override
  State<RfLabScreen> createState() => _RfLabScreenState();
}

class _RfLabScreenState extends State<RfLabScreen> {
  static const List<int> _commonLteBands = [
    1, 3, 5, 7, 8, 20, 28, 34, 38, 39, 40, 41, 42, 48,
  ];
  static const List<String> _commonNrBands = [
    '1', '3', '5', '7', '8', '20', '28', '38', '41', '77', '78', '79',
  ];

  final Set<int> _selectedLte = {};
  final Set<String> _selectedNr = {};
  bool _syncedFromRouter = false;
  bool _detectingPosition = false;
  String? _positionResult;

  final _dns1Ctrl = TextEditingController();
  final _dns2Ctrl = TextEditingController();
  final _ltePciCtrl = TextEditingController();
  final _lteEarfcnCtrl = TextEditingController();
  final _nrCellLockCtrl = TextEditingController();

  @override
  void dispose() {
    _dns1Ctrl.dispose();
    _dns2Ctrl.dispose();
    _ltePciCtrl.dispose();
    _lteEarfcnCtrl.dispose();
    _nrCellLockCtrl.dispose();
    super.dispose();
  }

  void _syncInitialSelections(RouterController ctrl) {
    if (_syncedFromRouter) return;
    _syncedFromRouter = true;
    _selectedLte.addAll(ctrl.telemetry.lockedLteBands.where(_commonLteBands.contains));
    _selectedNr.addAll(ctrl.telemetry.lockedNrBands.where(_commonNrBands.contains));
    _dns1Ctrl.text = ctrl.telemetry.primaryDns;
    _dns2Ctrl.text = ctrl.telemetry.secondaryDns;
  }

  String _previewLteHex() {
    if (_selectedLte.isEmpty) return '0xA3E2AB0908DF (AUTO)';
    BigInt mask = BigInt.zero;
    for (final b in _selectedLte) {
      mask |= BigInt.one << (b - 1);
    }
    return '0x${mask.toRadixString(16)}';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<RouterController>();
    _syncInitialSelections(ctrl);
    final t = ctrl.telemetry;
    final p = LiquidGlassPalette.of(context);
    final cell = t.decodedCell;
    final metrics = AdaptiveGlassMetrics.of(context);

    return ListView(
      padding: metrics.pagePadding,
      children: [
        Text(
          '射频与高级实验室',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
            color: p.textPrimary,
          ),
        ),
        Text(
          '集成 j0sp0r/ZTE-MC801-change-DNS · 锁频 · 锁小区 · 自定义 DNS',
          style: TextStyle(fontSize: 12, color: p.textSecondary),
        ),
        const SizedBox(height: 14),
        HingeAwareDualPane(
          leftPane: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [

        // 1. LIVE 5G & 4G RADIO TELEMETRY
        LiquidGlassCard(
          tint: p.accentCyan,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GlassSectionHeader(
                title: '5G NR / 4G LTE 实时基站遥测',
                icon: CupertinoIcons.antenna_radiowaves_left_right,
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: p.accentBlue.withOpacity(p.isDark ? 0.14 : 0.08),
                  border: Border.all(color: p.accentBlue.withOpacity(0.32)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '5G NR (${t.nr5gBand.isEmpty ? 'N/A' : t.nr5gBand})',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: p.accentCyan,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'PCI ${t.nr5gPci.isEmpty ? '—' : t.nr5gPci} · ARFCN ${t.nr5gChannel.isEmpty ? '—' : t.nr5gChannel}',
                          style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    GlassInfoRow(
                      label: '5G RSRP / SINR',
                      value: '${t.nr5gRsrp.isEmpty ? 'N/A' : '${t.nr5gRsrp} dBm'}  /  ${t.nr5gSinr.isEmpty ? 'N/A' : '${t.nr5gSinr} dB'}',
                    ),
                    GlassInfoRow(
                      label: '${cell.nodeType} / 扇区 (Sector)',
                      value: '${cell.nodeId}  ·  Sector ${cell.sector}',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: p.inputFill,
                  border: Border.all(color: p.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'LTE 主载波 (${t.ltePcellBand.isEmpty ? t.wanActiveBand : t.ltePcellBand} · ${t.ltePcellBw})',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'PCI ${t.ltePci.isEmpty ? '—' : t.ltePci} · ${t.wanActiveChannel}',
                          style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    GlassInfoRow(
                      label: 'RSRP / RSRQ',
                      value: '${t.lteRsrp} dBm  /  ${t.lteRsrq} dB',
                    ),
                    GlassInfoRow(
                      label: 'SINR / RSSI',
                      value: '${t.lteSnr} dB  /  ${t.lteRssi} dBm',
                    ),
                    if (t.caScells.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: t.caScells
                            .map((c) => Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 9, vertical: 4),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    color: p.accentMint.withOpacity(0.16),
                                    border: Border.all(
                                        color: p.accentMint.withOpacity(0.4)),
                                  ),
                                  child: Text(
                                    'CA B${c.band} · ${c.bandwidth}MHz (PCI ${c.pci})',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: p.accentMint,
                                    ),
                                  ),
                                ))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. NETWORK MODE SWITCHER (SET_BEARER_PREFERENCE)
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSectionHeader(
                title: '网络制式切换 (Network Mode)',
                icon: CupertinoIcons.globe,
                trailing: Text(
                  t.netSelect.isEmpty ? '—' : t.netSelect,
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: p.accentCyan),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in const [
                    ('5G/4G 自动', 'WL_AND_5G'),
                    ('5G SA 独立', 'Only_5G'),
                    ('5G NSA 混合', 'LTE_AND_5G'),
                    ('仅 4G LTE', 'Only_LTE'),
                    ('4G/3G', 'WCDMA_AND_LTE'),
                    ('仅 3G', 'Only_WCDMA'),
                  ])
                    LiquidGlassChip(
                      label: item.$1,
                      selected: t.netSelect == item.$2,
                      onTap: () async {
                        final ok = await ctrl.api.setNetworkMode(item.$2);
                        await ctrl.refreshTelemetryOnly();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(ok
                                  ? '已切换网络模式为 ${item.$1}（生效约需 15-60 秒）'
                                  : '切换网络模式失败'),
                            ),
                          );
                        }
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. j0sp0r SAFE CUSTOM DNS OVERRIDE (APN_PROC_EX)
        LiquidGlassCard(
          tint: p.accentMint,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSectionHeader(
                title: '自定义 DNS 劫持解除 (j0sp0r 安全模式)',
                icon: CupertinoIcons.shield_lefthalf_fill,
                trailing: Text(
                  t.dnsMode == 'manual' ? '手动 DNS' : '自动 DNS',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: t.dnsMode == 'manual' ? p.accentMint : p.textSecondary,
                  ),
                ),
              ),
              Text(
                '写入前自动读取并完整保留当前 APN (${t.wanApn}) 与 PDP (${t.pdpType}) 参数，防止 IPv4v6 降级或断网，完美适配 AdGuard Home / Pi-hole。',
                style: TextStyle(fontSize: 12, color: p.textSecondary),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in const [
                    ('运营商自动', '', ''),
                    ('AliDNS', '223.5.5.5', '223.6.6.6'),
                    ('Cloudflare', '1.1.1.1', '1.0.0.1'),
                    ('Google', '8.8.8.8', '8.8.4.4'),
                    ('AdGuard', '94.140.14.14', '94.140.15.15'),
                    ('DNSPod', '119.29.29.29', '182.254.116.116'),
                  ])
                    LiquidGlassChip(
                      label: preset.$1,
                      accent: p.accentMint,
                      selected: preset.$2.isEmpty
                          ? t.dnsMode != 'manual'
                          : _dns1Ctrl.text.trim() == preset.$2,
                      onTap: () {
                        setState(() {
                          _dns1Ctrl.text = preset.$2;
                          _dns2Ctrl.text = preset.$3;
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GlassTextField(
                      controller: _dns1Ctrl,
                      label: '首选 DNS (留空即 Auto)',
                      hint: '例如 192.168.100.2 / 223.5.5.5',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GlassTextField(
                      controller: _dns2Ctrl,
                      label: '备用 DNS',
                      hint: '例如 1.1.1.1',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: LiquidGlassButton(
                      label: '恢复自动 DNS',
                      icon: CupertinoIcons.refresh,
                      onPressed: () async {
                        setState(() {
                          _dns1Ctrl.clear();
                          _dns2Ctrl.clear();
                        });
                        await ctrl.api.setCustomDns(manual: false);
                        await ctrl.refreshTelemetryOnly();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已恢复运营商自动 DNS')),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LiquidGlassButton(
                      label: '安全应用 DNS',
                      icon: CupertinoIcons.checkmark_seal_fill,
                      filled: true,
                      accent: p.accentMint,
                      onPressed: () async {
                        final ok = await ctrl.api.setCustomDns(
                          manual: _dns1Ctrl.text.trim().isNotEmpty,
                          primaryDns: _dns1Ctrl.text.trim(),
                          secondaryDns: _dns2Ctrl.text.trim(),
                        );
                        await ctrl.refreshTelemetryOnly();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(ok
                                  ? 'DNS 已保存至 APN_PROC_EX 并设为默认（生效需 15-60 秒）'
                                  : 'DNS 应用失败'),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
            ],
          ),
          rightPane: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
        // 4. 5G NR BAND LOCK
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSectionHeader(
                title: '5G NR 锁频段 (Band Lock)',
                icon: CupertinoIcons.lock_shield_fill,
                trailing: Text(
                  t.lockedNrBands.isEmpty ? 'AUTO' : t.lockedNrBands.map((b) => 'n$b').join('+'),
                  style: TextStyle(fontSize: 11.5, color: p.accentCyan),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _commonNrBands.map((band) {
                  final sel = _selectedNr.contains(band);
                  return LiquidGlassChip(
                    label: 'n$band',
                    selected: sel,
                    accent: p.accentCyan,
                    onTap: () => setState(() {
                      if (sel) {
                        _selectedNr.remove(band);
                      } else {
                        _selectedNr.add(band);
                      }
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: LiquidGlassButton(
                      label: 'AUTO 全频段',
                      onPressed: () async {
                        setState(() => _selectedNr.clear());
                        await ctrl.api.setNr5gBandLock([]);
                        await ctrl.refreshTelemetryOnly();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已重置 5G 为全频段 AUTO')),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LiquidGlassButton(
                      label: '锁定所选 5G 频段',
                      filled: true,
                      accent: p.accentCyan,
                      onPressed: () async {
                        await ctrl.api.setNr5gBandLock(_selectedNr.toList());
                        await ctrl.refreshTelemetryOnly();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                  '已发送 5G 锁频: ${_selectedNr.isEmpty ? 'AUTO' : _selectedNr.join('+')}'),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 5. 4G LTE BAND LOCK (128-bit BigInt Bitmask)
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSectionHeader(
                title: '4G LTE 锁频段 (Bitmask)',
                icon: CupertinoIcons.slider_horizontal_below_rectangle,
                trailing: Text(
                  _previewLteHex(),
                  style: TextStyle(fontSize: 10.5, color: p.accentViolet),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _commonLteBands.map((band) {
                  final sel = _selectedLte.contains(band);
                  return LiquidGlassChip(
                    label: 'B$band',
                    selected: sel,
                    accent: p.accentViolet,
                    onTap: () => setState(() {
                      if (sel) {
                        _selectedLte.remove(band);
                      } else {
                        _selectedLte.add(band);
                      }
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: LiquidGlassButton(
                      label: 'AUTO 重置',
                      onPressed: () async {
                        setState(() => _selectedLte.clear());
                        await ctrl.api.setLteBandLock([]);
                        await ctrl.refreshTelemetryOnly();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LiquidGlassButton(
                      label: '应用 LTE 掩码',
                      filled: true,
                      accent: p.accentViolet,
                      onPressed: () async {
                        await ctrl.api.setLteBandLock(_selectedLte.toList());
                        await ctrl.refreshTelemetryOnly();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('已应用 LTE 锁频掩码 ${_previewLteHex()}')),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 6. CELL LOCK (PCI / EARFCN / 5G NR) & POSITIONING ASSISTANT
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GlassSectionHeader(
                title: '锁小区 (Cell Lock) 与摆位检测',
                icon: CupertinoIcons.location_north_line_fill,
              ),
              Row(
                children: [
                  Expanded(
                    child: GlassTextField(
                      controller: _ltePciCtrl,
                      label: 'LTE PCI',
                      hint: t.ltePci.isEmpty ? '例如 248' : t.ltePci,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GlassTextField(
                      controller: _lteEarfcnCtrl,
                      label: 'LTE EARFCN',
                      hint: t.wanActiveChannel.isEmpty ? '例如 1825' : t.wanActiveChannel,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: LiquidGlassButton(
                      label: '解锁 LTE 小区',
                      compact: true,
                      onPressed: () async {
                        await ctrl.api.setLteCellLock(pci: '', earfcn: '');
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已解除 LTE 小区锁定')),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LiquidGlassButton(
                      label: '锁定 LTE 小区',
                      compact: true,
                      filled: true,
                      onPressed: () async {
                        await ctrl.api.setLteCellLock(
                          pci: _ltePciCtrl.text,
                          earfcn: _lteEarfcnCtrl.text,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已发送 LTE_LOCK_CELL_SET')),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GlassTextField(
                controller: _nrCellLockCtrl,
                label: '5G NR 锁小区 (PCI,ARFCN,SCS,Band，留空解锁)',
                hint: '例如 512,633984,30,78',
              ),
              const SizedBox(height: 10),
              LiquidGlassButton(
                label: '应用 5G NR 锁小区 (NR5G_LOCK_CELL_SET)',
                compact: true,
                accent: p.accentCyan,
                onPressed: () async {
                  await ctrl.api.setNr5gCellLock(_nrCellLockCtrl.text);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('已应用 5G 小区锁定指令')),
                    );
                  }
                },
              ),
              const Divider(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _positionResult ?? '内置信号最佳摆位辅助检测 (SIGNAL_QUALITY_DETECT)',
                      style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  LiquidGlassButton(
                    label: '开始检测',
                    compact: true,
                    loading: _detectingPosition,
                    accent: p.accentMint,
                    onPressed: () async {
                      setState(() => _detectingPosition = true);
                      final res = await ctrl.api.runSignalPositionDetect();
                      setState(() {
                        _detectingPosition = false;
                        _positionResult = '摆位评估: ${res.quality} (${res.progress}%)';
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
            ],
          ),
        ),
      ],
    );
  }
}
