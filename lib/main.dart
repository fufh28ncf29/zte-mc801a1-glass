import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/rf_lab_screen.dart';
import 'screens/sms_bridge_screen.dart';
import 'screens/system_router_screen.dart';
import 'screens/traffic_analytics_screen.dart';
import 'screens/wifi_devices_screen.dart';
import 'state/router_controller.dart';
import 'theme/liquid_glass_theme.dart';
import 'widgets/adaptive_glass_layout.dart';
import 'widgets/liquid_glass.dart';

void main() {
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();

      // Never show an opaque black/grey box on unexpected widget errors in release/LiveContainer
      ErrorWidget.builder = (FlutterErrorDetails details) {
        return Material(
          color: const Color(0xFF0A1224),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'ZTE Glass 界面渲染提示:\n${details.exceptionAsString()}',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ),
          ),
        );
      };

      FlutterError.onError = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
      };

      // Edge-to-edge UI (guarded for LiveContainer / iOS 26 scene transitions)
      try {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
        ));
      } catch (_) {}

      final controller = RouterController();
      runApp(
        ChangeNotifierProvider.value(
          value: controller,
          child: const ZteGlassApp(),
        ),
      );

      // Defer storage & network boot until after first frame paints cleanly
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.init();
      });
    },
    (Object error, StackTrace stack) {
      debugPrint('ZTE Glass uncaught error: $error');
    },
  );
}

class ZteGlassApp extends StatelessWidget {
  const ZteGlassApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<RouterController>();
    return MaterialApp(
      title: 'ZTE Glass · 5G CPE',
      debugShowCheckedModeBanner: false,
      themeMode: ctrl.themeMode,
      theme: LiquidGlassPalette.light.toThemeData(),
      darkTheme: LiquidGlassPalette.dark.toThemeData(),
      home: const _GlassMainShell(),
    );
  }
}

class _GlassMainShell extends StatefulWidget {
  const _GlassMainShell();

  @override
  State<_GlassMainShell> createState() => _GlassMainShellState();
}

class _GlassMainShellState extends State<_GlassMainShell> {
  int _tabIndex = 0;

  static const _screens = <Widget>[
    DashboardScreen(),
    TrafficAnalyticsScreen(),
    RfLabScreen(),
    SmsBridgeScreen(),
    WifiDevicesScreen(),
    SystemRouterScreen(),
  ];

  static const _navItems = <LiquidNavItem>[
    LiquidNavItem(
      label: '总览',
      icon: CupertinoIcons.gauge,
      activeIcon: CupertinoIcons.gauge,
    ),
    LiquidNavItem(
      label: '流量',
      icon: CupertinoIcons.chart_bar,
      activeIcon: CupertinoIcons.chart_bar_fill,
    ),
    LiquidNavItem(
      label: '射频',
      icon: CupertinoIcons.waveform_path_ecg,
      activeIcon: CupertinoIcons.waveform_path_ecg,
    ),
    LiquidNavItem(
      label: '短信',
      icon: CupertinoIcons.chat_bubble_2,
      activeIcon: CupertinoIcons.chat_bubble_2_fill,
    ),
    LiquidNavItem(
      label: 'Wi-Fi',
      icon: CupertinoIcons.wifi,
      activeIcon: CupertinoIcons.wifi,
    ),
    LiquidNavItem(
      label: '系统',
      icon: CupertinoIcons.slider_horizontal_3,
      activeIcon: CupertinoIcons.slider_horizontal_3,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<RouterController>();
    final metrics = AdaptiveGlassMetrics.of(context);
    final content = IndexedStack(index: _tabIndex, children: _screens);

    if (metrics.isCompact) {
      return Scaffold(
        extendBody: true,
        body: LiquidAuroraBackdrop(
          child: SafeArea(bottom: false, child: content),
        ),
        bottomNavigationBar: LiquidGlassFloatingNav(
          currentIndex: _tabIndex,
          onChanged: (i) => setState(() => _tabIndex = i),
          items: _navItems,
          smsBadge: ctrl.telemetry.smsUnreadCount,
          smsBadgeIndex: 3,
        ),
      );
    }

    // iPhone Duo (unfolded) & iPad mini 8 (portrait / landscape / Stage Manager)
    return Scaffold(
      body: LiquidAuroraBackdrop(
        child: Row(
          children: [
            LiquidGlassSideNav(
              currentIndex: _tabIndex,
              onChanged: (i) => setState(() => _tabIndex = i),
              items: _navItems,
              smsBadge: ctrl.telemetry.smsUnreadCount,
              expanded: metrics.useExpandedSidebar,
              routerHost: ctrl.api.profile.host,
              networkBadge: ctrl.telemetry.networkType.isEmpty
                  ? '5G'
                  : ctrl.telemetry.networkType,
              isDemoMode: ctrl.api.profile.demoMode,
              isDark: ctrl.themeMode == ThemeMode.dark,
              onToggleTheme: ctrl.toggleTheme,
            ),
            Expanded(
              child: SafeArea(left: false, child: content),
            ),
          ],
        ),
      ),
    );
  }
}
