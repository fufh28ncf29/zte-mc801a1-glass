# ZTE Glass — 多品牌 5G CPE 原生 iOS / iPadOS / Android 液态玻璃客户端

基于 **Apple Liquid Glass (iOS 26)** 全平台设计语言打造的双品牌 5G CPE 原生客户端（Flutter / Dart），**一个 App 一键切换管理两台不同厂商的 5G CPE**：
- **华为 5G CPE 5s（H153-381）**：完整原生实现华为 HiLink XML 协议与 **SCRAM-SHA256** 挑战认证（实测验证 `192.168.8.1`，固件 `4.0.0.5(H6623SP2C233)`）。
- **中兴 MC801A1 5G CPE**：完整原生实现 `goform` JSON 协议、`SHA-256 + LD` 与 `AD` 令牌校验（实测验证 `192.168.100.1`，固件 `BD_FLYMODEMMC801A1V1.0.0B06`），并深度融合 [`j0sp0r/ZTE-MC801-change-DNS`](https://github.com/j0sp0r/ZTE-MC801-change-DNS) 隐藏高级射频/DNS 能力。
- **内置多通道短信转发桥接引擎**（替代 Docker `zte-sms-bridge`）、**短信存储空间管理与批量/一键清空**、**DHCP 动态租约与静态 IP 绑定管理**、**上次登录时间与登录 IP 审计展示**。

---

## 核心特性

### 1. Apple Liquid Glass 全平台视觉与多形态设备适配
- **iPhone / Android 手机**：悬浮液态玻璃胶囊底部导航 (`LiquidGlassFloatingNav`) + 单列沉浸流光卡片。
- **iPhone Duo（折叠屏）深度适配**：通过 `MediaQuery.displayFeatures` 与近方形展开屏比例自动识别展开态，启用 **防折痕双栏光学布局 (`HingeAwareDualPane`)** 与左侧紧凑悬浮玻璃导轨，确保所有玻璃卡片与控件避开中轴折痕。
- **iPad mini 8（竖屏 / 横屏 / 台前调度）深度适配**：支持全四向旋转 (`UISupportedInterfaceOrientations~ipad`) 与多任务分屏 (`UIRequiresFullScreen = false`)；横屏启用 iPadOS 26 风格 **悬浮液态玻璃侧边栏 (`LiquidGlassSideNav`)** + 双栏 Bento / Master-Detail 布局，并针对触控板与 Apple Pencil 悬停加入 `MouseRegion` 镜面高光增强。

### 2. 实时流量与历史消耗流量统计
- **实时流量速率波形 (`TrafficAnalyticsScreen`)**：3 秒实时采样上下行速率、峰值/均值追踪、本次会话用量与在线时长。
- **持久化历史消耗统计 (`TrafficHistoryService` + `LiquidTrafficBarChart`)**：自动记录路由器累计字节增量（兼容路由器重启/账单清零），支持 **今日 24h / 近 7 天 / 近 30 天** 交互式堆叠液态玻璃柱状图（点击柱体查看下行/上行明细）、**日均消耗**、**月底用量预测**，并支持原厂手工校准 (`FLOW_CALIBRATION_MANUAL`) 与清零 (`RESET_DATA_COUNTER`)。

### 2. 完整 MC801A1 网页功能原生移植
- **实机协议 100% 对齐**：
  - 登录认证：`WEB_ATTR_IF_SUPPORT_SHA256 = 2`（`SHA256_UPPER(SHA256_UPPER(password) + LD)` 挑战哈希 + 自动 Cookie 会话维护 + 掉线自动重登）。
  - 写入安全校验：每次写操作前动态拉取 `wa_inner_version,cr_version,RD` 并计算 `AD = md5(md5(wa_inner_version + cr_version) + RD)`。
- **总览与实时监控**：5G SA/NSA/LTE 状态、实时上下行速率与 Bezier 曲线图、月度流量限额与清零、4G/5G/Wi-Fi 芯片温度监控、快捷开关（移动数据 / 夜间熄灯 `SET_DEVICE_LED` / 外置天线 `WAN_ANT_SWITCH_SET` / 重启）。
- **射频与 j0sp0r 高级实验室**：
  - 5G NR & 4G LTE & 多载波聚合 (CA Scell) 实时遥测，自动解码 `gNodeB / eNodeB` 与扇区 (`Sector`)，支持 RSRP/SINR 分级评估。
  - **网络制式切换 (`SET_BEARER_PREFERENCE`)**：`WL_AND_5G`、`Only_5G`、`LTE_AND_5G`、`Only_LTE`、`WCDMA_AND_LTE`、`Only_WCDMA`。
  - **安全自定义 DNS (`APN_PROC_EX`)**：移植 `j0sp0r` 安全写入逻辑——先读取当前 `pdp_type` / `wan_apn` / IPv6 与认证参数并原样保留，两步保存并设为默认，彻底避免 `IPv4v6` 降级断网，内置 AliDNS / Cloudflare / Google / AdGuard / Pi-hole 预设。
  - **5G NR 锁频段 (`WAN_PERFORM_NR5G_BAND_LOCK` / `WAN_PERFORM_NR5G_SANSA_BAND_LOCK`)**：可视化频段胶囊选择 + 一键恢复 AUTO。
  - **4G LTE 锁频段 (`BAND_SELECT`)**：128 位 `BigInt` 十六进制位掩码实时计算 + 一键恢复 `0xA3E2AB0908DF`。
  - **锁小区 (`LTE_LOCK_CELL_SET` / `NR5G_LOCK_CELL_SET`)** 与 **内置信号摆位检测 (`SIGNAL_QUALITY_DETECT_START`)**。
- **短信、通讯录与原生 Webhook 桥接（替代 `zte-sms-bridge`）**：
  - 完整 UCS-2 / GSM7 编解码短信收发、标记已读、删除、验证码一键识别复制、路由器通讯录管理。
  - **内置多通道短信转发引擎**：支持 **Bark (iOS)**、**Telegram Bot**、**ServerChan**、**PushPlus**、**飞书**、**钉钉**、**企业微信** 及 **自定义 Webhook**，支持关键词过滤、去重防重发与投递日志。
- **Wi-Fi 6 与终端管理**：2.4G / 5G / 访客网络配置、双频合一、扫码分享 Wi-Fi 二维码、WPS 配对、在线终端（Wi-Fi + LAN）备注名修改与一键拉黑。
- **路由、防火墙、VPN 与系统维护**：工作模式切换（路由/桥接/宽带/多 WAN）、APN 档案、USSD 拨号、LAN/DHCP/MTU、UPnP/FullCone NAT/DMZ/端口转发、VPN 客户端（L2TP/PPTP/L2TPv3/GRE/IPSec）、温控与断网看门狗（含 464XLAT ICMP 防重启循环提示）、改密/重启/关机/恢复出厂。

---

## 快速体验与打包指南

### 1. 立即预览 Apple Liquid Glass UI
直接用浏览器打开 [`preview/index.html`](preview/index.html) 即可交互体验全套 Apple Liquid Glass 界面、深浅主题切换、5G/4G 锁频位掩码实时计算、DNS 预设与实时速率曲线。

### 2. GitHub Actions 一键云端打包 Android APK & iOS IPA（推荐，无需本地环境）
1. 将本目录推送至您的 GitHub 仓库（`main` 分支）。
2. 打开仓库的 **Actions** 页面，等待 **Build ZTE Glass (Android APK & iOS IPA)** 自动完成。
3. 在 **Artifacts** 中直接下载：
   - **`ZTE-Glass-Android-APK`**：`app-arm64-v8a-release.apk` / 通用 `app-release.apk`，直接安装到安卓手机。
   - **`ZTE-Glass-iOS-IPA`**：`ZTE-Glass-iOS-unsigned.ipa`，已针对 **LiveContainer** 与 **iOS 26（iPhone / iPhone Duo / iPad mini 8）** 深度优化（原生 `UIScene / FlutterSceneDelegate` 生命周期、`MinimumOSVersion 15.0` 零冗余 `libswift*.dylib`、清理残留 `_CodeSignature` 以兼容 ZSign / AltSign），支持 **LiveContainer**、**TrollStore**、**AltStore**、**SideStore** 与 **Sideloadly**。
     - **LiveContainer 推荐设置**：导入后如使用默认模式，建议使用 **ZSign** 签名器（LiveContainer 3.1+ 默认），无需开启旧版 Fix Black Screen；同时原生支持 LiveContainer 多任务窗口与 iPad mini 8 分屏。

### 3. 本地编译（如已安装 Flutter 3.24+）
```bash
flutter pub get
flutter test
flutter build apk --release
# macOS 构建 iOS:
flutter build ios --release --no-codesign
```
