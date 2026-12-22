import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/router_models.dart';
import '../services/sms_bridge_service.dart';
import '../services/traffic_history_service.dart';
import '../services/zte_api_client.dart';

/// Central reactive controller managing MC801A1 live telemetry polling,
/// traffic history analytics, Liquid Glass theme mode, and SMS Bridge forwarding.
class RouterController extends ChangeNotifier {
  final ZteApiClient api = ZteApiClient();
  final SmsBridgeService bridge = SmsBridgeService();
  final TrafficHistoryService trafficHistory = TrafficHistoryService();

  ThemeMode themeMode = ThemeMode.dark;
  bool initialized = false;
  bool connecting = false;
  String? lastError;

  RouterTelemetry telemetry = const RouterTelemetry();
  final List<double> downloadHistory = List<double>.filled(36, 0, growable: true);
  final List<double> uploadHistory = List<double>.filled(36, 0, growable: true);
  double peakDownloadMbps = 0;
  double peakUploadMbps = 0;

  List<SmsMessageItem> smsMessages = [];
  List<PhonebookContact> contacts = [];
  List<ConnectedDevice> devices = [];
  WifiAccessPointConfig wifi24 = const WifiAccessPointConfig(chipIndex: 0, apIndex: 0);
  WifiAccessPointConfig wifi5 = const WifiAccessPointConfig(chipIndex: 1, apIndex: 0);
  WifiAccessPointConfig wifiGuest = const WifiAccessPointConfig(chipIndex: 0, apIndex: 1, enabled: false);
  bool bandSteering = false;
  LanConfig lanConfig = const LanConfig();
  FirewallState firewall = const FirewallState();
  VpnConfig vpnConfig = const VpnConfig();

  // SMS Bridge state
  bool bridgeEnabled = false;
  int bridgePollSeconds = 15;
  List<SmsBridgeChannel> bridgeChannels = [];
  final Set<String> _forwardedSmsIds = {};
  final List<BridgeDeliveryLog> bridgeLogs = [];

  Timer? _telemetryTimer;
  Timer? _smsPollTimer;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final host = prefs.getString('router_host') ?? '192.168.100.1';
    final password = prefs.getString('router_password') ?? 'admin';
    final demoMode = prefs.getBool('router_demo_mode') ?? false;
    final darkPref = prefs.getString('theme_mode') ?? 'dark';
    themeMode = darkPref == 'light' ? ThemeMode.light : ThemeMode.dark;

    bridgeEnabled = prefs.getBool('bridge_enabled') ?? false;
    bridgePollSeconds = prefs.getInt('bridge_poll_sec') ?? 15;
    final savedChannels = prefs.getString('bridge_channels');
    if (savedChannels != null) {
      final list = jsonDecode(savedChannels) as List<dynamic>;
      bridgeChannels = list
          .map((e) => SmsBridgeChannel.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    _forwardedSmsIds.addAll(prefs.getStringList('forwarded_sms_ids') ?? []);

    api.profile = RouterProfile(host: host, password: password, demoMode: demoMode);
    await trafficHistory.load();
    initialized = true;
    notifyListeners();

    await connectAndRefresh();
  }

  Future<void> toggleTheme() async {
    themeMode = themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', themeMode == ThemeMode.dark ? 'dark' : 'light');
    notifyListeners();
  }

  Future<({bool ok, String message})> saveProfileAndConnect(RouterProfile next) async {
    api.profile = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('router_host', next.host);
    await prefs.setString('router_password', next.password);
    await prefs.setBool('router_demo_mode', next.demoMode);
    return connectAndRefresh();
  }

  Future<({bool ok, String message})> connectAndRefresh() async {
    connecting = true;
    lastError = null;
    notifyListeners();

    final res = await api.login();
    connecting = false;
    if (!res.ok) {
      lastError = res.message;
      notifyListeners();
      return res;
    }

    await refreshAll();
    _startPolling();
    return res;
  }

  void _startPolling() {
    _telemetryTimer?.cancel();
    _telemetryTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (api.isLoggedIn) refreshTelemetryOnly();
    });

    _smsPollTimer?.cancel();
    _smsPollTimer = Timer.periodic(Duration(seconds: bridgePollSeconds), (_) {
      if (api.isLoggedIn && bridgeEnabled) {
        pollAndForwardSms();
      }
    });
  }

  Future<void> refreshTelemetryOnly() async {
    try {
      final next = await api.fetchTelemetry();
      telemetry = next;
      final dlMbps = next.rxBps / 1e6;
      final ulMbps = next.txBps / 1e6;
      if (dlMbps > peakDownloadMbps) peakDownloadMbps = dlMbps;
      if (ulMbps > peakUploadMbps) peakUploadMbps = ulMbps;
      downloadHistory
        ..removeAt(0)
        ..add(dlMbps);
      uploadHistory
        ..removeAt(0)
        ..add(ulMbps);
      await trafficHistory.recordLiveCounters(
        monthlyRx: next.monthlyRxBytes,
        monthlyTx: next.monthlyTxBytes,
        rxBps: next.rxBps,
        txBps: next.txBps,
        demoMode: api.profile.demoMode,
      );
      lastError = null;
      notifyListeners();
    } catch (e) {
      lastError = e.toString();
      notifyListeners();
    }
  }

  Future<void> refreshAll() async {
    try {
      await refreshTelemetryOnly();
      final results = await Future.wait([
        api.fetchSmsMessages(),
        api.fetchPhonebook(),
        api.fetchWifiConfigs(),
        api.fetchConnectedDevices(),
        api.fetchLanConfig(),
        api.fetchFirewallState(),
      ]);
      smsMessages = results[0] as List<SmsMessageItem>;
      contacts = results[1] as List<PhonebookContact>;
      final wifi = results[2] as ({
        WifiAccessPointConfig wifi24,
        WifiAccessPointConfig wifi5,
        WifiAccessPointConfig guest,
        bool bandSteering
      });
      wifi24 = wifi.wifi24;
      wifi5 = wifi.wifi5;
      wifiGuest = wifi.guest;
      bandSteering = wifi.bandSteering;
      devices = results[3] as List<ConnectedDevice>;
      lanConfig = results[4] as LanConfig;
      firewall = results[5] as FirewallState;
      notifyListeners();
    } catch (e) {
      lastError = e.toString();
      notifyListeners();
    }
  }

  Future<void> setBridgeEnabled(bool enabled) async {
    bridgeEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('bridge_enabled', enabled);
    if (enabled) {
      // Seed existing SMS IDs so we only forward newly arriving messages
      if (_forwardedSmsIds.isEmpty) {
        for (final m in smsMessages) {
          _forwardedSmsIds.add(m.id);
        }
        await prefs.setStringList('forwarded_sms_ids', _forwardedSmsIds.toList());
      }
      _startPolling();
    }
    notifyListeners();
  }

  Future<void> addOrUpdateBridgeChannel(SmsBridgeChannel ch) async {
    final idx = bridgeChannels.indexWhere((c) => c.id == ch.id);
    if (idx >= 0) {
      bridgeChannels[idx] = ch;
    } else {
      bridgeChannels.add(ch);
    }
    await _persistBridgeChannels();
    notifyListeners();
  }

  Future<void> removeBridgeChannel(String id) async {
    bridgeChannels.removeWhere((c) => c.id == id);
    await _persistBridgeChannels();
    notifyListeners();
  }

  Future<void> _persistBridgeChannels() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'bridge_channels',
      jsonEncode(bridgeChannels.map((c) => c.toJson()).toList()),
    );
  }

  Future<void> pollAndForwardSms({bool forceLatest = false}) async {
    try {
      final fetched = await api.fetchSmsMessages();
      smsMessages = fetched;
      final activeChannels = bridgeChannels.where((c) => c.enabled).toList();
      if (activeChannels.isEmpty) {
        notifyListeners();
        return;
      }

      final inbox = fetched.where((m) => m.isInbox).toList();
      final candidates = forceLatest && inbox.isNotEmpty
          ? [inbox.first]
          : inbox.where((m) => !_forwardedSmsIds.contains(m.id)).toList();

      for (final msg in candidates) {
        for (final ch in activeChannels) {
          if (!bridge.matchesFilter(msg, ch)) continue;
          final log = await bridge.forwardSms(msg, ch);
          bridgeLogs.insert(0, log);
          if (bridgeLogs.length > 50) bridgeLogs.removeLast();
        }
        _forwardedSmsIds.add(msg.id);
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('forwarded_sms_ids', _forwardedSmsIds.toList());
      notifyListeners();
    } catch (_) {}
  }

  @override
  void dispose() {
    _telemetryTimer?.cancel();
    _smsPollTimer?.cancel();
    super.dispose();
  }
}
