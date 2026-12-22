import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/router_models.dart';
import '../state/router_controller.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/adaptive_glass_layout.dart';
import '../widgets/liquid_glass.dart';

class WifiDevicesScreen extends StatelessWidget {
  const WifiDevicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<RouterController>();
    final p = LiquidGlassPalette.of(context);
    final metrics = AdaptiveGlassMetrics.of(context);

    return ListView(
      padding: metrics.pagePadding,
      children: [
        Text(
          'Wi-Fi 6 与终端管理',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
            color: p.textPrimary,
          ),
        ),
        Text(
          '双频 802.11ax · 访客网络 · WPS · 终端限速与黑名单',
          style: TextStyle(fontSize: 12, color: p.textSecondary),
        ),
        const SizedBox(height: 14),
        HingeAwareDualPane(
          leftPane: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [

        // 1. MASTER WI-FI SWITCH & BAND STEERING
        LiquidGlassCard(
          tint: ctrl.telemetry.wifiEnabled ? p.accentBlue : null,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Wi-Fi 6 无线主开关',
                            style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary)),
                        Text('switchWiFiModule · 支持 2.4GHz + 5GHz 双芯片并发',
                            style: TextStyle(fontSize: 11.5, color: p.textSecondary)),
                      ],
                    ),
                  ),
                  CupertinoSwitch(
                    value: ctrl.telemetry.wifiEnabled,
                    activeTrackColor: p.accentMint,
                    onChanged: (v) async {
                      await ctrl.api.setWifiMasterSwitch(v, bandSteering: ctrl.bandSteering);
                      await ctrl.refreshAll();
                    },
                  ),
                ],
              ),
              const Divider(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text('双频合一 (Band Steering)',
                        style: TextStyle(fontSize: 13.5, color: p.textPrimary)),
                  ),
                  CupertinoSwitch(
                    value: ctrl.bandSteering,
                    activeTrackColor: p.accentBlue,
                    onChanged: (v) async {
                      await ctrl.api.setWifiMasterSwitch(
                        ctrl.telemetry.wifiEnabled,
                        bandSteering: v,
                      );
                      await ctrl.refreshAll();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: LiquidGlassButton(
                      label: '启动 WPS 配对',
                      icon: CupertinoIcons.wifi,
                      compact: true,
                      onPressed: () async {
                        await ctrl.api.startWps();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('WPS PBC 已启动（有效时间 120 秒）')),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LiquidGlassButton(
                      label: '访客 Wi-Fi 配置',
                      icon: CupertinoIcons.person_2_fill,
                      compact: true,
                      accent: p.accentViolet,
                      onPressed: () => _showWifiEditor(context, ctrl, ctrl.wifiGuest, '访客 Wi-Fi'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. 5GHz & 2.4GHz SSID CARDS
        _WifiBandCard(
          title: '5 GHz 高速频段 (Wi-Fi 6 AX)',
          badge: 'CH ${ctrl.wifi5.channel} · ${ctrl.wifi5.bandwidth}MHz',
          config: ctrl.wifi5,
          accent: p.accentCyan,
          onEdit: () => _showWifiEditor(context, ctrl, ctrl.wifi5, '编辑 5 GHz Wi-Fi'),
          onQr: () => _showWifiQrSheet(context, ctrl.wifi5),
        ),
        const SizedBox(height: 12),
        _WifiBandCard(
          title: '2.4 GHz 广覆盖频段',
          badge: 'CH ${ctrl.wifi24.channel} · ${ctrl.wifi24.bandwidth}MHz',
          config: ctrl.wifi24,
          accent: p.accentBlue,
          onEdit: () => _showWifiEditor(context, ctrl, ctrl.wifi24, '编辑 2.4 GHz Wi-Fi'),
          onQr: () => _showWifiQrSheet(context, ctrl.wifi24),
        ),
            ],
          ),
          rightPane: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
        // 3. CONNECTED DEVICES (WI-FI + LAN + DHCP LEASE INFO)
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSectionHeader(
                title:
                    '已连接与 DHCP 终端 (${ctrl.devices.where((d) => d.isOnline).length} 在线 / 共 ${ctrl.devices.length})',
                icon: CupertinoIcons.device_laptop,
                trailing: Text(
                  'DHCP / LAN',
                  style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                ),
              ),
              if (ctrl.devices.isEmpty)
                Text('当前没有检测到在线终端', style: TextStyle(color: p.textSecondary))
              else
                ...ctrl.devices.map((d) => _DeviceRow(
                      device: d,
                      ctrl: ctrl,
                      isBound: ctrl.staticDhcpLeases
                          .any((l) => l.mac.toUpperCase() == d.mac.toUpperCase()),
                      onBindIp: () => _showBindDhcpSheet(
                        context,
                        ctrl,
                        initialMac: d.mac,
                        initialIp: d.ip,
                        initialName: d.hostname,
                      ),
                    )),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. DHCP STATIC IP RESERVATIONS MANAGEMENT
        LiquidGlassCard(
          tint: p.accentMint,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSectionHeader(
                title: 'DHCP 静态 IP 绑定管理 (${ctrl.staticDhcpLeases.length})',
                icon: CupertinoIcons.pin_fill,
                trailing: LiquidGlassButton(
                  label: '新增绑定',
                  icon: CupertinoIcons.add,
                  compact: true,
                  accent: p.accentMint,
                  onPressed: () => _showBindDhcpSheet(context, ctrl),
                ),
              ),
              Text(
                '地址池范围: ${ctrl.lanConfig.dhcpStart} - ${ctrl.lanConfig.dhcpEnd} · 将设备 MAC 固定分配指定局域网 IP',
                style: TextStyle(fontSize: 11.5, color: p.textSecondary),
              ),
              const SizedBox(height: 10),
              if (ctrl.staticDhcpLeases.isEmpty)
                Text('尚未配置静态 DHCP IP 绑定，可点击上方设备旁的“固定 IP”快速绑定。',
                    style: TextStyle(fontSize: 12.5, color: p.textSecondary))
              else
                ...ctrl.staticDhcpLeases.map(
                  (lease) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.pin_fill, size: 15, color: p.accentMint),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${lease.ip}  ·  ${lease.hostname}',
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary)),
                              Text(lease.mac,
                                  style: TextStyle(fontSize: 11, color: p.textSecondary)),
                            ],
                          ),
                        ),
                        CupertinoButton(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minSize: 28,
                          onPressed: () async {
                            await ctrl.api.deleteStaticDhcpLease(lease);
                            await ctrl.refreshAll();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('已移除 ${lease.ip} 的静态 IP 绑定')),
                              );
                            }
                          },
                          child: Icon(CupertinoIcons.trash, size: 17, color: p.accentCoral),
                        ),
                      ],
                    ),
                  ),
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

  void _showWifiEditor(
    BuildContext context,
    RouterController ctrl,
    WifiAccessPointConfig cfg,
    String title,
  ) {
    final ssidCtrl = TextEditingController(text: cfg.ssid);
    final pwdCtrl = TextEditingController();
    String authMode = cfg.authMode;
    bool hidden = cfg.broadcastHidden;
    bool isolate = cfg.apIsolate;
    bool enabled = cfg.enabled;

    showLiquidGlassSheet(
      context: context,
      title: title,
      child: StatefulBuilder(
        builder: (ctx, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('启用此无线接入点'),
                CupertinoSwitch(
                  value: enabled,
                  onChanged: (v) => setState(() => enabled = v),
                ),
              ],
            ),
            const SizedBox(height: 10),
            GlassTextField(controller: ssidCtrl, label: 'Wi-Fi 名称 (SSID)'),
            const SizedBox(height: 10),
            GlassTextField(
              controller: pwdCtrl,
              label: '新 Wi-Fi 密码（留空不修改）',
              obscureText: true,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in const [
                  ('WPA2/WPA3', 'WPA2PSKWPA3PSK'),
                  ('WPA/WPA2', 'WPAPSKWPA2PSK'),
                  ('WPA2-PSK', 'WPA2PSK'),
                  ('不加密', 'OPEN'),
                ])
                  LiquidGlassChip(
                    label: m.$1,
                    selected: authMode == m.$2,
                    onTap: () => setState(() => authMode = m.$2),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('隐藏 SSID 广播'),
                CupertinoSwitch(value: hidden, onChanged: (v) => setState(() => hidden = v)),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('AP 客户端隔离'),
                CupertinoSwitch(value: isolate, onChanged: (v) => setState(() => isolate = v)),
              ],
            ),
            const SizedBox(height: 14),
            LiquidGlassButton(
              label: '应用 Wi-Fi 配置',
              filled: true,
              onPressed: () async {
                await ctrl.api.saveWifiAp(
                  WifiAccessPointConfig(
                    chipIndex: cfg.chipIndex,
                    apIndex: cfg.apIndex,
                    enabled: enabled,
                    ssid: ssidCtrl.text.trim(),
                    password: pwdCtrl.text,
                    authMode: authMode,
                    broadcastHidden: hidden,
                    apIsolate: isolate,
                    maxStations: cfg.maxStations,
                  ),
                );
                await ctrl.refreshAll();
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showBindDhcpSheet(
    BuildContext context,
    RouterController ctrl, {
    String initialMac = '',
    String initialIp = '',
    String initialName = '',
  }) {
    final macCtrl = TextEditingController(text: initialMac);
    final ipCtrl = TextEditingController(text: initialIp);
    final nameCtrl = TextEditingController(text: initialName);

    showLiquidGlassSheet(
      context: context,
      title: 'DHCP 固定 IP 分配 (MAC 绑定)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassTextField(controller: nameCtrl, label: '设备名称', hint: '例如 HomeLab-NAS'),
          const SizedBox(height: 10),
          GlassTextField(controller: macCtrl, label: '设备 MAC 地址', hint: 'AA:BB:CC:DD:EE:FF'),
          const SizedBox(height: 10),
          GlassTextField(
            controller: ipCtrl,
            label: '分配固定 IP 地址',
            hint: '${ctrl.lanConfig.dhcpStart} - ${ctrl.lanConfig.dhcpEnd}',
          ),
          const SizedBox(height: 14),
          LiquidGlassButton(
            label: '保存静态 DHCP 绑定',
            icon: CupertinoIcons.pin_fill,
            filled: true,
            accent: LiquidGlassPalette.of(context).accentMint,
            onPressed: () async {
              if (macCtrl.text.trim().isEmpty || ipCtrl.text.trim().isEmpty) return;
              final ok = await ctrl.api.saveStaticDhcpLease(
                mac: macCtrl.text.trim(),
                ip: ipCtrl.text.trim(),
                hostname: nameCtrl.text.trim(),
              );
              await ctrl.refreshAll();
              if (context.mounted) {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(ok ? '已固定分配 IP ${ipCtrl.text.trim()}' : '绑定失败，请检查 IP 是否在网段内')),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  void _showWifiQrSheet(BuildContext context, WifiAccessPointConfig cfg) {
    final payload = 'WIFI:T:WPA;S:${cfg.ssid};P:${cfg.password};;';
    showLiquidGlassSheet(
      context: context,
      title: '扫码连接 ${cfg.ssid}',
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: QrImageView(
              data: payload,
              size: 200,
              backgroundColor: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '使用 iPhone / Android 相机扫描二维码即可快速加入网络',
            style: TextStyle(
              fontSize: 12.5,
              color: LiquidGlassPalette.of(context).textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _WifiBandCard extends StatelessWidget {
  final String title;
  final String badge;
  final WifiAccessPointConfig config;
  final Color accent;
  final VoidCallback onEdit;
  final VoidCallback onQr;

  const _WifiBandCard({
    required this.title,
    required this.badge,
    required this.config,
    required this.accent,
    required this.onEdit,
    required this.onQr,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return LiquidGlassCard(
      tint: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.wifi, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: p.textPrimary)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: accent.withOpacity(0.18),
                ),
                child: Text(badge,
                    style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w700, color: accent)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GlassInfoRow(label: 'SSID 名称', value: config.ssid),
          GlassInfoRow(label: '加密协议', value: config.authMode),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: LiquidGlassButton(
                  label: '修改配置',
                  icon: CupertinoIcons.pencil,
                  compact: true,
                  onPressed: onEdit,
                ),
              ),
              const SizedBox(width: 8),
              LiquidGlassButton(
                label: '分享二维码',
                icon: CupertinoIcons.qrcode,
                compact: true,
                accent: accent,
                onPressed: onQr,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  final ConnectedDevice device;
  final RouterController ctrl;
  final bool isBound;
  final VoidCallback onBindIp;

  const _DeviceRow({
    required this.device,
    required this.ctrl,
    required this.isBound,
    required this.onBindIp,
  });

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    final leaseHours = device.leaseTimeSeconds > 0
        ? ' · 租期 ${(device.leaseTimeSeconds / 3600).toStringAsFixed(0)}h'
        : '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Stack(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  color: (device.isOnline ? p.accentBlue : p.textTertiary)
                      .withOpacity(0.16),
                ),
                child: Icon(
                  device.interfaceType.contains('LAN')
                      ? CupertinoIcons.desktopcomputer
                      : CupertinoIcons.device_phone_portrait,
                  size: 18,
                  color: device.isOnline ? p.accentBlue : p.textTertiary,
                ),
              ),
              Positioned(
                right: 1,
                bottom: 1,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: device.isOnline ? p.accentMint : p.textTertiary,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.baseCanvas, width: 1.5),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        device.hostname,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            color: p.textPrimary),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        color: (isBound || device.addressSource == 'Static'
                                ? p.accentMint
                                : p.accentCyan)
                            .withOpacity(0.18),
                      ),
                      child: Text(
                        isBound || device.addressSource == 'Static' ? '静态 IP' : 'DHCP',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: isBound || device.addressSource == 'Static'
                              ? p.accentMint
                              : p.accentCyan,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  '${device.ip} · ${device.mac}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: p.textSecondary),
                ),
                Text(
                  '${device.interfaceType}${device.brand.isNotEmpty ? ' · ${device.brand}' : ''}$leaseHours',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: p.textTertiary),
                ),
              ],
            ),
          ),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            minSize: 28,
            onPressed: onBindIp,
            child: Icon(
              isBound ? CupertinoIcons.pin_fill : CupertinoIcons.pin,
              size: 17,
              color: isBound ? p.accentMint : p.accentCyan,
            ),
          ),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            minSize: 28,
            onPressed: () {
              final nameCtrl = TextEditingController(text: device.hostname);
              showLiquidGlassSheet(
                context: context,
                title: '重命名终端',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GlassTextField(controller: nameCtrl, label: '设备备注名'),
                    const SizedBox(height: 12),
                    LiquidGlassButton(
                      label: '保存名称',
                      filled: true,
                      onPressed: () async {
                        await ctrl.api.renameDevice(
                            mac: device.mac, hostname: nameCtrl.text);
                        await ctrl.refreshAll();
                        if (context.mounted) Navigator.of(context).pop();
                      },
                    ),
                  ],
                ),
              );
            },
            child: Icon(CupertinoIcons.pencil, size: 17, color: p.textSecondary),
          ),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minSize: 28,
            onPressed: () async {
              await ctrl.api.blockDeviceMac(device.mac, device.hostname);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('已将 ${device.hostname} 加入 MAC 黑名单')),
                );
              }
            },
            child: Icon(CupertinoIcons.nosign, size: 17, color: p.accentCoral),
          ),
        ],
      ),
    );
  }
}
