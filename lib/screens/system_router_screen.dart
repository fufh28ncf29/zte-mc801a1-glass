import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/router_models.dart';
import '../state/router_controller.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/adaptive_glass_layout.dart';
import '../widgets/liquid_glass.dart';

class SystemRouterScreen extends StatelessWidget {
  const SystemRouterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<RouterController>();
    final t = ctrl.telemetry;
    final fw = ctrl.firewall;
    final lan = ctrl.lanConfig;
    final p = LiquidGlassPalette.of(context);
    final metrics = AdaptiveGlassMetrics.of(context);

    return ListView(
      padding: metrics.pagePadding,
      children: [
        Text(
          '路由与系统管理',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
            color: p.textPrimary,
          ),
        ),
        Text(
          '工作模式 · APN/USSD · LAN/DHCP · 防火墙/NAT · VPN · 系统维护',
          style: TextStyle(fontSize: 12, color: p.textSecondary),
        ),
        const SizedBox(height: 14),
        HingeAwareDualPane(
          leftPane: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [

        // 1. OPERATION MODE (OPERATION_MODE)
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSectionHeader(
                title: 'CPE 工作模式 (Operation Mode)',
                icon: CupertinoIcons.arrow_2_squarepath,
                trailing: Text(t.opMode,
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: p.accentBlue)),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in const [
                    ('5G/4G 路由模式', 'PPP'),
                    ('桥接模式 (Bridge)', 'LTE_BRIDGE'),
                    ('有线宽带模式', 'PPPOE'),
                    ('多 WAN 备份', 'MULTIWAN'),
                  ])
                    LiquidGlassChip(
                      label: m.$1,
                      selected: t.opMode == m.$2,
                      onTap: () async {
                        await ctrl.api.setOperationMode(m.$2);
                        await ctrl.refreshAll();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('已切换工作模式为 ${m.$1}')),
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

        // 2. LAN, DHCP, MTU & APN/USSD
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GlassSectionHeader(
                title: '局域网 (LAN / DHCP) 与 APN / USSD',
                icon: CupertinoIcons.desktopcomputer,
              ),
              GlassInfoRow(label: '网关地址 / 子网掩码', value: '${lan.ipAddress} / ${lan.subnetMask}'),
              GlassInfoRow(
                label: 'DHCP 地址池',
                value: lan.dhcpEnabled ? '${lan.dhcpStart} - ${lan.dhcpEnd}' : '已禁用',
              ),
              GlassInfoRow(label: 'MTU / TCP MSS', value: '${lan.mtu} / ${lan.tcpMss}'),
              GlassInfoRow(label: '当前 APN / PDP', value: '${t.wanApn} (${t.pdpType})'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  LiquidGlassButton(
                    label: 'LAN / DHCP 设置',
                    icon: CupertinoIcons.settings,
                    compact: true,
                    onPressed: () => _showLanSheet(context, ctrl),
                  ),
                  LiquidGlassButton(
                    label: '编辑 APN 档案',
                    icon: CupertinoIcons.antenna_radiowaves_left_right,
                    compact: true,
                    accent: p.accentCyan,
                    onPressed: () => _showApnSheet(context, ctrl),
                  ),
                  LiquidGlassButton(
                    label: 'USSD 指令拨号',
                    icon: CupertinoIcons.phone_circle_fill,
                    compact: true,
                    accent: p.accentViolet,
                    onPressed: () => _showUssdSheet(context, ctrl),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. FIREWALL, NAT, DMZ, UPNP & PORT FORWARDING
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GlassSectionHeader(
                title: '防火墙 · NAT · DMZ · 端口转发',
                icon: CupertinoIcons.shield_fill,
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('UPnP 自动端口映射', style: TextStyle(color: p.textPrimary)),
                  CupertinoSwitch(
                    value: fw.upnpEnabled,
                    activeTrackColor: p.accentMint,
                    onChanged: (v) async {
                      await ctrl.api.setUpnp(v);
                      await ctrl.refreshAll();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('全锥型 NAT (FullCone / 游戏优化)',
                      style: TextStyle(color: p.textPrimary)),
                  CupertinoSwitch(
                    value: !fw.natSymmetric,
                    activeTrackColor: p.accentBlue,
                    onChanged: (v) async {
                      await ctrl.api.setNatMode(!v);
                      await ctrl.refreshAll();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GlassInfoRow(
                label: 'DMZ 主机',
                value: fw.dmzEnabled ? fw.dmzIp : '未开启',
              ),
              GlassInfoRow(
                label: '端口转发规则',
                value: '${fw.portForwardRules.length} 条已生效',
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  LiquidGlassButton(
                    label: 'DMZ 设置',
                    compact: true,
                    onPressed: () => _showDmzSheet(context, ctrl),
                  ),
                  LiquidGlassButton(
                    label: '新增端口转发',
                    icon: CupertinoIcons.add,
                    compact: true,
                    accent: p.accentMint,
                    onPressed: () => _showPortForwardSheet(context, ctrl),
                  ),
                  LiquidGlassButton(
                    label: 'VPN 客户端',
                    icon: CupertinoIcons.lock_fill,
                    compact: true,
                    accent: p.accentViolet,
                    onPressed: () => _showVpnSheet(context, ctrl),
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
        // 4. HARDWARE WATCHDOG, THERMAL & LED PROTECTION
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GlassSectionHeader(
                title: '隐藏硬件控制与断网看门狗',
                icon: CupertinoIcons.wrench_fill,
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('主动温控保护 (SET_THERMAL_CONTROL)',
                      style: TextStyle(fontSize: 13.5, color: p.textPrimary)),
                  CupertinoSwitch(
                    value: t.thermalControlEnabled,
                    activeTrackColor: p.accentMint,
                    onChanged: (v) async {
                      await ctrl.api.setThermalControl(v);
                      await ctrl.refreshTelemetryOnly();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('路由器自带 Ping 看门狗',
                            style: TextStyle(fontSize: 13.5, color: p.textPrimary)),
                        Text(
                          '警告：部分 464XLAT 运营商屏蔽 ICMP，开启前请确认可 Ping 通目标 IP，避免重启循环',
                          style: TextStyle(fontSize: 11, color: p.accentAmber),
                        ),
                      ],
                    ),
                  ),
                  CupertinoSwitch(
                    value: t.watchdogEnabled,
                    activeTrackColor: p.accentAmber,
                    onChanged: (v) async {
                      await ctrl.api.setWatchdog(enable: v);
                      await ctrl.refreshTelemetryOnly();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 5. DEVICE IDENTITY & SYSTEM MAINTENANCE
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GlassSectionHeader(
                title: '设备信息与系统维护',
                icon: CupertinoIcons.info_circle_fill,
              ),
              GlassInfoRow(label: '型号', value: t.modelName),
              GlassInfoRow(label: '固件版本', value: t.firmwareVersion),
              GlassInfoRow(label: 'Web 版本', value: t.webVersion),
              GlassInfoRow(label: 'IMEI', value: t.imei),
              GlassInfoRow(label: 'IMSI', value: t.imsi),
              GlassInfoRow(label: 'WLAN MAC', value: t.macAddress),
              GlassInfoRow(label: '上次登录时间', value: t.loginAudit.lastLoginTime),
              GlassInfoRow(label: '上次登录 IP', value: t.loginAudit.lastLoginIp),
              GlassInfoRow(label: '登录状态', value: t.loginAudit.lastLoginState),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  LiquidGlassButton(
                    label: '修改管理员密码',
                    icon: CupertinoIcons.lock_rotation,
                    compact: true,
                    onPressed: () => _showPasswordSheet(context, ctrl),
                  ),
                  LiquidGlassButton(
                    label: '重启设备',
                    icon: CupertinoIcons.restart,
                    compact: true,
                    accent: p.accentAmber,
                    onPressed: () async {
                      await ctrl.api.rebootRouter();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('已触发重启指令')),
                        );
                      }
                    },
                  ),
                  LiquidGlassButton(
                    label: '关机',
                    icon: CupertinoIcons.power,
                    compact: true,
                    accent: p.accentCoral,
                    onPressed: () async {
                      await ctrl.api.shutdownRouter();
                    },
                  ),
                  LiquidGlassButton(
                    label: '恢复出厂',
                    icon: CupertinoIcons.exclamationmark_octagon_fill,
                    compact: true,
                    accent: p.accentCoral,
                    onPressed: () => _confirmFactoryReset(context, ctrl),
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

  void _showLanSheet(BuildContext context, RouterController ctrl) {
    final lan = ctrl.lanConfig;
    final ipCtrl = TextEditingController(text: lan.ipAddress);
    final maskCtrl = TextEditingController(text: lan.subnetMask);
    final startCtrl = TextEditingController(text: lan.dhcpStart);
    final endCtrl = TextEditingController(text: lan.dhcpEnd);
    final mtuCtrl = TextEditingController(text: lan.mtu);
    final mssCtrl = TextEditingController(text: lan.tcpMss);
    bool dhcp = lan.dhcpEnabled;

    showLiquidGlassSheet(
      context: context,
      title: 'LAN / DHCP / MTU 设置',
      child: StatefulBuilder(
        builder: (ctx, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassTextField(controller: ipCtrl, label: '路由器网关 IP'),
            const SizedBox(height: 10),
            GlassTextField(controller: maskCtrl, label: '子网掩码'),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('启用 DHCP 服务器'),
                CupertinoSwitch(value: dhcp, onChanged: (v) => setState(() => dhcp = v)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: GlassTextField(controller: startCtrl, label: 'DHCP 起始 IP')),
                const SizedBox(width: 10),
                Expanded(child: GlassTextField(controller: endCtrl, label: 'DHCP 结束 IP')),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: GlassTextField(controller: mtuCtrl, label: 'MTU')),
                const SizedBox(width: 10),
                Expanded(child: GlassTextField(controller: mssCtrl, label: 'TCP MSS')),
              ],
            ),
            const SizedBox(height: 14),
            LiquidGlassButton(
              label: '保存 LAN 配置',
              filled: true,
              onPressed: () async {
                await ctrl.api.saveLanConfig(LanConfig(
                  ipAddress: ipCtrl.text.trim(),
                  subnetMask: maskCtrl.text.trim(),
                  dhcpEnabled: dhcp,
                  dhcpStart: startCtrl.text.trim(),
                  dhcpEnd: endCtrl.text.trim(),
                  mtu: mtuCtrl.text.trim(),
                  tcpMss: mssCtrl.text.trim(),
                ));
                await ctrl.refreshAll();
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showApnSheet(BuildContext context, RouterController ctrl) {
    final nameCtrl = TextEditingController(text: 'Custom_APN');
    final apnCtrl = TextEditingController(text: ctrl.telemetry.wanApn);
    String pdp = ctrl.telemetry.pdpType.isEmpty ? 'IPv4v6' : ctrl.telemetry.pdpType;
    showLiquidGlassSheet(
      context: context,
      title: '自定义 APN 接入点',
      child: StatefulBuilder(
        builder: (ctx, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassTextField(controller: nameCtrl, label: '配置文件名'),
            const SizedBox(height: 10),
            GlassTextField(controller: apnCtrl, label: 'APN 名称 (如 ctnet / cmnet / 3gnet)'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: ['IPv4v6', 'IP', 'IPv6']
                  .map((v) => LiquidGlassChip(
                        label: v,
                        selected: pdp == v,
                        onTap: () => setState(() => pdp = v),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 14),
            LiquidGlassButton(
              label: '保存并设为默认 APN',
              filled: true,
              onPressed: () async {
                await ctrl.api.saveApnProfile(
                  profileName: nameCtrl.text.trim(),
                  apn: apnCtrl.text.trim(),
                  pdpType: pdp,
                  authMode: 'none',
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

  void _showUssdSheet(BuildContext context, RouterController ctrl) {
    final codeCtrl = TextEditingController(text: '*100#');
    String output = '';
    bool busy = false;
    showLiquidGlassSheet(
      context: context,
      title: 'USSD 运营商指令拨号',
      child: StatefulBuilder(
        builder: (ctx, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassTextField(controller: codeCtrl, label: 'USSD 指令代码'),
            const SizedBox(height: 12),
            LiquidGlassButton(
              label: '发送 USSD 指令',
              filled: true,
              loading: busy,
              onPressed: () async {
                setState(() => busy = true);
                final res = await ctrl.api.sendUssd(codeCtrl.text);
                setState(() {
                  busy = false;
                  output = res;
                });
              },
            ),
            if (output.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(output, style: TextStyle(fontSize: 13, color: LiquidGlassPalette.of(ctx).accentCyan)),
            ],
          ],
        ),
      ),
    );
  }

  void _showDmzSheet(BuildContext context, RouterController ctrl) {
    bool enabled = ctrl.firewall.dmzEnabled;
    final ipCtrl = TextEditingController(text: ctrl.firewall.dmzIp);
    showLiquidGlassSheet(
      context: context,
      title: 'DMZ 主机配置',
      child: StatefulBuilder(
        builder: (ctx, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('开启 DMZ'),
                CupertinoSwitch(value: enabled, onChanged: (v) => setState(() => enabled = v)),
              ],
            ),
            const SizedBox(height: 10),
            GlassTextField(controller: ipCtrl, label: 'DMZ 内网主机 IP', hint: '192.168.100.112'),
            const SizedBox(height: 14),
            LiquidGlassButton(
              label: '保存 DMZ',
              filled: true,
              onPressed: () async {
                await ctrl.api.setDmz(enabled, ipCtrl.text);
                await ctrl.refreshAll();
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showPortForwardSheet(BuildContext context, RouterController ctrl) {
    final ipCtrl = TextEditingController(text: '192.168.100.');
    final p1Ctrl = TextEditingController(text: '8080');
    final p2Ctrl = TextEditingController(text: '8080');
    final noteCtrl = TextEditingController(text: 'HomeServer');
    String proto = 'TCP&UDP';

    showLiquidGlassSheet(
      context: context,
      title: '新增端口转发规则',
      child: StatefulBuilder(
        builder: (ctx, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassTextField(controller: ipCtrl, label: '内网目标 IP'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: GlassTextField(controller: p1Ctrl, label: '起始端口')),
                const SizedBox(width: 10),
                Expanded(child: GlassTextField(controller: p2Ctrl, label: '结束端口')),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: ['TCP&UDP', 'TCP', 'UDP']
                  .map((v) => LiquidGlassChip(
                        label: v,
                        selected: proto == v,
                        onTap: () => setState(() => proto = v),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 10),
            GlassTextField(controller: noteCtrl, label: '备注'),
            const SizedBox(height: 14),
            LiquidGlassButton(
              label: '添加规则',
              filled: true,
              onPressed: () async {
                await ctrl.api.addPortForward(PortForwardRule(
                  index: 0,
                  ipAddress: ipCtrl.text.trim(),
                  portStart: p1Ctrl.text.trim(),
                  portEnd: p2Ctrl.text.trim(),
                  protocol: proto,
                  comment: noteCtrl.text.trim(),
                ));
                await ctrl.refreshAll();
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showVpnSheet(BuildContext context, RouterController ctrl) {
    String vpnType = 'L2TP';
    final serverCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final pwdCtrl = TextEditingController();
    final secretCtrl = TextEditingController();

    showLiquidGlassSheet(
      context: context,
      title: 'VPN 客户端配置 (VPN_CLIENT_SET)',
      child: StatefulBuilder(
        builder: (ctx, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              children: ['L2TP', 'PPTP', 'L2TPV3', 'GRE', 'IPSEC']
                  .map((v) => LiquidGlassChip(
                        label: v,
                        selected: vpnType == v,
                        onTap: () => setState(() => vpnType = v),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 10),
            GlassTextField(controller: serverCtrl, label: '服务器地址'),
            const SizedBox(height: 10),
            GlassTextField(controller: userCtrl, label: '用户名'),
            const SizedBox(height: 10),
            GlassTextField(controller: pwdCtrl, label: '密码', obscureText: true),
            if (vpnType == 'L2TP') ...[
              const SizedBox(height: 10),
              GlassTextField(controller: secretCtrl, label: 'L2TP 预共享密钥'),
            ],
            const SizedBox(height: 14),
            LiquidGlassButton(
              label: '保存 VPN 配置',
              filled: true,
              onPressed: () async {
                await ctrl.api.saveVpnConfig(VpnConfig(
                  vpnType: vpnType,
                  serverIp: serverCtrl.text.trim(),
                  account: userCtrl.text.trim(),
                  password: pwdCtrl.text,
                  l2tpSecret: secretCtrl.text,
                ));
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showPasswordSheet(BuildContext context, RouterController ctrl) {
    final oldCtrl = TextEditingController(text: ctrl.api.profile.password);
    final newCtrl = TextEditingController();
    showLiquidGlassSheet(
      context: context,
      title: '修改路由器管理密码',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassTextField(controller: oldCtrl, label: '当前密码', obscureText: true),
          const SizedBox(height: 10),
          GlassTextField(controller: newCtrl, label: '新密码', obscureText: true),
          const SizedBox(height: 14),
          LiquidGlassButton(
            label: '确认修改',
            filled: true,
            onPressed: () async {
              if (newCtrl.text.isEmpty) return;
              await ctrl.api.changeAdminPassword(oldCtrl.text, newCtrl.text);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  void _confirmFactoryReset(BuildContext context, RouterController ctrl) {
    showLiquidGlassSheet(
      context: context,
      title: '危险操作：恢复出厂设置',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '此操作将清空所有 Wi-Fi、APN、DNS、锁频与密码配置并重启路由器。',
            style: TextStyle(color: LiquidGlassPalette.of(context).accentCoral),
          ),
          const SizedBox(height: 14),
          LiquidGlassButton(
            label: '确认恢复出厂设置',
            filled: true,
            accent: LiquidGlassPalette.of(context).accentCoral,
            onPressed: () async {
              Navigator.of(context).pop();
              await ctrl.api.factoryReset();
            },
          ),
        ],
      ),
    );
  }
}
