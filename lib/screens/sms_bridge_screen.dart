import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/router_models.dart';
import '../state/router_controller.dart';
import '../theme/liquid_glass_theme.dart';
import '../utils/formatters.dart';
import '../widgets/adaptive_glass_layout.dart';
import '../widgets/liquid_glass.dart';

class SmsBridgeScreen extends StatefulWidget {
  const SmsBridgeScreen({super.key});

  @override
  State<SmsBridgeScreen> createState() => _SmsBridgeScreenState();
}

class _SmsBridgeScreenState extends State<SmsBridgeScreen> {
  int _segment = 0; // 0: SMS, 1: Bridge, 2: Phonebook
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  String? _extractOtp(String text) {
    final m = RegExp(r'(?:验证码|code|OTP|校验码)[^\d]{0,12}(\d{4,8})', caseSensitive: false)
        .firstMatch(text);
    return m?.group(1);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<RouterController>();
    final p = LiquidGlassPalette.of(context);
    final metrics = AdaptiveGlassMetrics.of(context);

    return ListView(
      padding: metrics.pagePadding,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '短信与转发中心',
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.7,
                      color: p.textPrimary,
                    ),
                  ),
                  Text(
                    '完整 MC801A1 短信收发 · 原生替代 zte-sms-bridge',
                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                  ),
                ],
              ),
            ),
            LiquidGlassButton(
              label: _segment == 1 ? '加通道' : (_segment == 2 ? '加联系人' : '发短信'),
              icon: CupertinoIcons.add,
              compact: true,
              filled: true,
              onPressed: () {
                if (_segment == 0) {
                  _showComposeSmsSheet(context, ctrl);
                } else if (_segment == 1) {
                  _showAddChannelSheet(context, ctrl);
                } else {
                  _showAddContactSheet(context, ctrl);
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (metrics.useDualPane)
          HingeAwareDualPane(
            leftPane: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassSectionHeader(
                  title: '收件箱与已发 (${ctrl.smsMessages.length})',
                  icon: CupertinoIcons.chat_bubble_2_fill,
                  trailing: LiquidGlassButton(
                    label: '通讯录 (${ctrl.contacts.length})',
                    compact: true,
                    onPressed: () => setState(() => _segment = _segment == 2 ? 0 : 2),
                  ),
                ),
                ...(_segment == 2
                    ? _buildContactsView(context, ctrl, p)
                    : _buildSmsList(context, ctrl, p)),
              ],
            ),
            rightPane: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _buildBridgeView(context, ctrl, p),
            ),
          )
        else ...[
          // Liquid Glass Segmented Switcher (compact iPhone)
          LiquidGlassCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(5),
            child: Row(
              children: [
                _SegmentTab(
                  label: '短信 (${ctrl.smsMessages.length})',
                  active: _segment == 0,
                  onTap: () => setState(() => _segment = 0),
                ),
                _SegmentTab(
                  label: 'Webhook 桥接',
                  active: _segment == 1,
                  onTap: () => setState(() => _segment = 1),
                ),
                _SegmentTab(
                  label: '通讯录 (${ctrl.contacts.length})',
                  active: _segment == 2,
                  onTap: () => setState(() => _segment = 2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (_segment == 0) ..._buildSmsList(context, ctrl, p),
          if (_segment == 1) ..._buildBridgeView(context, ctrl, p),
          if (_segment == 2) ..._buildContactsView(context, ctrl, p),
        ],
      ],
    );
  }

  List<Widget> _buildSmsList(
      BuildContext context, RouterController ctrl, LiquidGlassPalette p) {
    final storage = ctrl.telemetry.smsStorage;
    final storageBar = LiquidGlassCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'CPE 短信存储管理 (${storage.localUsed} / ${storage.localMax} 条)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
              ),
              Text(
                '未读 ${storage.unreadCount}',
                style: TextStyle(fontSize: 11.5, color: p.accentCyan, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 7,
              color: p.divider,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: storage.localUsageRatio,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [p.accentBlue, p.accentCyan]),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              LiquidGlassChip(
                label: '设备存储 (${storage.localUsed})',
                selected: ctrl.smsMemStore == 1,
                onTap: () => ctrl.setSmsMemStore(1),
              ),
              LiquidGlassChip(
                label: 'SIM 卡存储 (${storage.simUsed})',
                selected: ctrl.smsMemStore == 0,
                onTap: () => ctrl.setSmsMemStore(0),
              ),
              LiquidGlassButton(
                label: _selectionMode ? '取消多选' : '批量删除',
                compact: true,
                onPressed: () => setState(() {
                  _selectionMode = !_selectionMode;
                  _selectedIds.clear();
                }),
              ),
              if (_selectionMode && _selectedIds.isNotEmpty)
                LiquidGlassButton(
                  label: '删除所选 (${_selectedIds.length})',
                  compact: true,
                  filled: true,
                  accent: p.accentCoral,
                  onPressed: () async {
                    final ids = _selectedIds.toList();
                    await ctrl.api.deleteSms(ids);
                    setState(() {
                      _selectedIds.clear();
                      _selectionMode = false;
                    });
                    await ctrl.refreshAll();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('已删除 ${ids.length} 条 CPE 储存短信')),
                      );
                    }
                  },
                ),
              LiquidGlassButton(
                label: '清空全部短信',
                icon: CupertinoIcons.trash_fill,
                compact: true,
                accent: p.accentCoral,
                onPressed: () => _confirmClearAllSms(context, ctrl),
              ),
            ],
          ),
        ],
      ),
    );

    if (ctrl.smsMessages.isEmpty) {
      return [
        storageBar,
        LiquidGlassCard(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Text('当前存储区域暂无短信记录', style: TextStyle(color: p.textSecondary)),
            ),
          ),
        ),
      ];
    }

    return [
      storageBar,
      ...ctrl.smsMessages.map((sms) {
        final otp = _extractOtp(sms.content);
        final selected = _selectedIds.contains(sms.id);
        return LiquidGlassCard(
          margin: const EdgeInsets.only(bottom: 12),
          tint: selected ? p.accentCoral : (sms.isUnread ? p.accentCyan : null),
          onTap: () async {
            if (_selectionMode) {
              setState(() {
                if (selected) {
                  _selectedIds.remove(sms.id);
                } else {
                  _selectedIds.add(sms.id);
                }
              });
              return;
            }
            if (sms.isUnread) {
              await ctrl.api.markSmsRead([sms.id]);
              await ctrl.refreshAll();
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (_selectionMode)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Icon(
                        selected
                            ? CupertinoIcons.checkmark_circle_fill
                            : CupertinoIcons.circle,
                        size: 20,
                        color: selected ? p.accentCoral : p.textTertiary,
                      ),
                    ),
                  if (sms.isUnread && !_selectionMode)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 7),
                      decoration: BoxDecoration(
                        color: p.accentCyan,
                        shape: BoxShape.circle,
                      ),
                    ),
                  Icon(
                    sms.isSent
                        ? CupertinoIcons.arrow_up_right_circle_fill
                        : CupertinoIcons.chat_bubble_text_fill,
                    size: 16,
                    color: sms.isSent ? p.accentViolet : p.accentBlue,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      sms.number,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    Formatters.formatZteDate(sms.date),
                    style: TextStyle(fontSize: 11, color: p.textTertiary),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                sms.content,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (otp != null)
                    LiquidGlassButton(
                      label: '复制验证码 $otp',
                      icon: CupertinoIcons.doc_on_clipboard_fill,
                      compact: true,
                      filled: true,
                      accent: p.accentMint,
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: otp));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('已复制验证码 $otp')),
                        );
                      },
                    ),
                  const Spacer(),
                  LiquidGlassButton(
                    label: '回复',
                    compact: true,
                    onPressed: () =>
                        _showComposeSmsSheet(context, ctrl, initialNumber: sms.number),
                  ),
                  const SizedBox(width: 6),
                  LiquidGlassButton(
                    label: '删除',
                    compact: true,
                    accent: p.accentCoral,
                    onPressed: () async {
                      await ctrl.api.deleteSms([sms.id]);
                      await ctrl.refreshAll();
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      }),
    ];
  }

  void _confirmClearAllSms(BuildContext context, RouterController ctrl) {
    final p = LiquidGlassPalette.of(context);
    final label = ctrl.smsMemStore == 0 ? 'SIM 卡' : '设备内置';
    showLiquidGlassSheet(
      context: context,
      title: '确认清空 $label 全部短信？',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '此操作将永久删除 CPE 中 $label 储存的所有短信（释放短信存储空间），删除后无法恢复。',
            style: TextStyle(color: p.textSecondary),
          ),
          const SizedBox(height: 16),
          LiquidGlassButton(
            label: '确认清空全部已存短信',
            icon: CupertinoIcons.trash_fill,
            filled: true,
            accent: p.accentCoral,
            onPressed: () async {
              Navigator.of(context).pop();
              final ok = await ctrl.api.deleteAllSms(memStore: ctrl.smsMemStore);
              await ctrl.refreshAll();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(ok ? '已清空 $label 全部短信' : '清空短信部分失败，请重试')),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  List<Widget> _buildBridgeView(
      BuildContext context, RouterController ctrl, LiquidGlassPalette p) {
    return [
      LiquidGlassCard(
        tint: ctrl.bridgeEnabled ? p.accentMint : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '内置短信自动转发引擎',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '每 ${ctrl.bridgePollSeconds} 秒轮询新短信并去重推送至 Bark / Telegram / 飞书 / 钉钉 / Webhook',
                        style: TextStyle(fontSize: 12, color: p.textSecondary),
                      ),
                    ],
                  ),
                ),
                CupertinoSwitch(
                  value: ctrl.bridgeEnabled,
                  activeTrackColor: p.accentMint,
                  onChanged: ctrl.setBridgeEnabled,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: LiquidGlassButton(
                    label: '添加推送通道',
                    icon: CupertinoIcons.bell_fill,
                    filled: true,
                    onPressed: () => _showAddChannelSheet(context, ctrl),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: LiquidGlassButton(
                    label: '测试转发最新短信',
                    icon: CupertinoIcons.paperplane_fill,
                    accent: p.accentMint,
                    onPressed: () async {
                      await ctrl.pollAndForwardSms(forceLatest: true);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('已触发测试转发，请在下方查看投递日志')),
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
      LiquidGlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GlassSectionHeader(
              title: '已配置转发通道 (${ctrl.bridgeChannels.length})',
              icon: CupertinoIcons.arrow_branch,
            ),
            if (ctrl.bridgeChannels.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  '尚未添加通道。点击“添加推送通道”即可配置 Bark (iOS 强提醒)、Telegram Bot、飞书、钉钉或自定义 Webhook。',
                  style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                ),
              )
            else
              ...ctrl.bridgeChannels.map(
                (ch) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: p.accentBlue.withOpacity(0.18),
                        ),
                        child: Text(
                          ch.type.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: p.accentBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(ch.name,
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, color: p.textPrimary)),
                            Text(
                              ch.keywordFilter.isEmpty
                                  ? '转发全部短信'
                                  : '关键词过滤: ${ch.keywordFilter}',
                              style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => ctrl.removeBridgeChannel(ch.id),
                        child: Icon(CupertinoIcons.trash, size: 18, color: p.accentCoral),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      LiquidGlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const GlassSectionHeader(
              title: '投递日志',
              icon: CupertinoIcons.doc_plaintext,
            ),
            if (ctrl.bridgeLogs.isEmpty)
              Text('暂无转发日志', style: TextStyle(fontSize: 12.5, color: p.textSecondary))
            else
              ...ctrl.bridgeLogs.take(10).map(
                    (log) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Icon(
                            log.success
                                ? CupertinoIcons.checkmark_circle_fill
                                : CupertinoIcons.xmark_circle_fill,
                            size: 16,
                            color: log.success ? p.accentMint : p.accentCoral,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${log.channelName} · ${log.smsNumber}',
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: p.textPrimary),
                                ),
                                Text(
                                  '${log.preview} (${log.detail})',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildContactsView(
      BuildContext context, RouterController ctrl, LiquidGlassPalette p) {
    if (ctrl.contacts.isEmpty) {
      return [
        LiquidGlassCard(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Text('路由器通讯录为空', style: TextStyle(color: p.textSecondary)),
            ),
          ),
        ),
      ];
    }
    return ctrl.contacts
        .map(
          (c) => LiquidGlassCard(
            margin: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: p.accentBlue.withOpacity(0.22),
                  child: Text(
                    c.name.isEmpty ? '?' : c.name.substring(0, 1),
                    style: TextStyle(fontWeight: FontWeight.w700, color: p.accentBlue),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name,
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: p.textPrimary)),
                      Text(c.mobile,
                          style: TextStyle(fontSize: 12.5, color: p.textSecondary)),
                    ],
                  ),
                ),
                LiquidGlassButton(
                  label: '发短信',
                  compact: true,
                  onPressed: () =>
                      _showComposeSmsSheet(context, ctrl, initialNumber: c.mobile),
                ),
              ],
            ),
          ),
        )
        .toList();
  }

  void _showComposeSmsSheet(
    BuildContext context,
    RouterController ctrl, {
    String initialNumber = '',
  }) {
    final numCtrl = TextEditingController(text: initialNumber);
    final bodyCtrl = TextEditingController();
    showLiquidGlassSheet(
      context: context,
      title: '发送新短信 (UCS-2 / GSM7)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassTextField(
            controller: numCtrl,
            label: '接收号码',
            hint: '例如 10001 或手机号',
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          GlassTextField(
            controller: bodyCtrl,
            label: '短信内容',
            hint: '支持中英文，自动使用 MC801A1 UCS-2 编码发送',
            maxLines: 4,
          ),
          const SizedBox(height: 16),
          LiquidGlassButton(
            label: '立即发送',
            icon: CupertinoIcons.paperplane_fill,
            filled: true,
            onPressed: () async {
              if (numCtrl.text.trim().isEmpty || bodyCtrl.text.trim().isEmpty) return;
              Navigator.of(context).pop();
              final ok = await ctrl.api.sendSms(
                number: numCtrl.text.trim(),
                body: bodyCtrl.text.trim(),
              );
              await ctrl.refreshAll();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(ok ? '短信已提交发送' : '短信发送失败')),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  void _showAddChannelSheet(BuildContext context, RouterController ctrl) {
    String type = 'bark';
    final nameCtrl = TextEditingController(text: '我的 iPhone Bark');
    final endpointCtrl = TextEditingController(text: 'https://api.day.app');
    final targetCtrl = TextEditingController();
    final filterCtrl = TextEditingController();

    showLiquidGlassSheet(
      context: context,
      title: '添加短信转发通道',
      child: StatefulBuilder(
        builder: (ctx, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in const [
                  ('Bark (iOS)', 'bark'),
                  ('Telegram', 'telegram'),
                  ('ServerChan', 'serverchan'),
                  ('PushPlus', 'pushplus'),
                  ('飞书', 'feishu'),
                  ('钉钉', 'dingtalk'),
                  ('企业微信', 'wecom'),
                  ('Webhook', 'webhook'),
                ])
                  LiquidGlassChip(
                    label: item.$1,
                    selected: type == item.$2,
                    onTap: () => setState(() => type = item.$2),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            GlassTextField(controller: nameCtrl, label: '通道名称'),
            const SizedBox(height: 10),
            GlassTextField(
              controller: endpointCtrl,
              label: type == 'telegram' ? 'Bot Token' : '接口 URL / Server 地址',
              hint: type == 'bark' ? 'https://api.day.app' : 'https://...',
            ),
            const SizedBox(height: 10),
            GlassTextField(
              controller: targetCtrl,
              label: type == 'telegram'
                  ? 'Chat ID'
                  : (type == 'bark' ? 'Bark Device Key' : 'Token / Key (可选)'),
            ),
            const SizedBox(height: 10),
            GlassTextField(
              controller: filterCtrl,
              label: '关键词过滤（留空转发所有，逗号分隔）',
              hint: '例如 验证码,银行,10001',
            ),
            const SizedBox(height: 16),
            LiquidGlassButton(
              label: '保存通道',
              filled: true,
              onPressed: () async {
                await ctrl.addOrUpdateBridgeChannel(
                  SmsBridgeChannel(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    name: nameCtrl.text.trim().isEmpty ? type : nameCtrl.text.trim(),
                    type: type,
                    endpoint: endpointCtrl.text.trim(),
                    target: targetCtrl.text.trim(),
                    keywordFilter: filterCtrl.text.trim(),
                  ),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showAddContactSheet(BuildContext context, RouterController ctrl) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    showLiquidGlassSheet(
      context: context,
      title: '新建通讯录联系人',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassTextField(controller: nameCtrl, label: '姓名'),
          const SizedBox(height: 10),
          GlassTextField(
              controller: phoneCtrl,
              label: '手机号码',
              keyboardType: TextInputType.phone),
          const SizedBox(height: 16),
          LiquidGlassButton(
            label: '保存到路由器',
            filled: true,
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) return;
              await ctrl.api.saveContact(
                name: nameCtrl.text.trim(),
                mobile: phoneCtrl.text.trim(),
              );
              await ctrl.refreshAll();
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }
}

class _SegmentTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SegmentTab({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = LiquidGlassPalette.of(context);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: active
                ? LinearGradient(
                    colors: [
                      p.accentBlue.withOpacity(0.88),
                      p.accentCyan.withOpacity(0.72),
                    ],
                  )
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
