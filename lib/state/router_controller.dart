import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/router_models.dart';
import '../services/cpe_client.dart';
import '../services/huawei_hilink_client.dart';
import '../services/sms_bridge_service.dart';
import '../services/traffic_history_service.dart';
import '../services/zte_api_client.dart';

/// Central reactive controller managing Multi-CPE profiles (Huawei H153-381 & ZTE MC801A1),
/// live telemetry polling, DHCP static leases, traffic history, login audit, and SMS Bridge.
class RouterController extends ChangeNotifier {
  late CpeClient api;
  final SmsBridgeService bridge = SmsBridgeService();
  final TrafficHistoryService trafficHistory = TrafficHistoryService();

  List<RouterProfile> profiles = RouterProfile.defaultProfiles();
  String activeProfileId = 'huawei-h153';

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
  int smsMemStore = 1; // 1 = Device, 0 = SIM
  List<PhonebookContact> contacts = [];
  List<ConnectedDevice> devices = [];
  List<DhcpStaticLease> staticDhcpLeases = [];

  WifiAccessPointConfig wifi24 = const WifiAccessPointConfig(chipIndex: 0, apIndex: 0);
  WifiAccessPointConfig wifi5 = const WifiAccessPointConfig(chipIndex: 1, apIndex: 0);
  WifiAccessPointConfig wifiGuest =
      const WifiAccessPointConfig(chipIndex: 0, apIndex: 1, enabled: false);
  bool bandSteering = false;
  LanConfig lanConfig = const LanConfig();
  FirewallState firewall = const FirewallState();
  VpnConfig vpnConfig = const VpnConfig();

  // Persisted fallback last-login audit per profile (complements Huawei history-login)
  String _cachedLastLoginTime = '';
  String _cachedLastLoginIp = '';

  // SMS Bridge state
  bool bridgeEnabled = false;
  int bridgePollSeconds = 15;
  List<SmsBridgeChannel> bridgeChannels = [];
  final Set<String> _forwardedSmsIds = {};
  final List<BridgeDeliveryLog> bridgeLogs = [];

  Timer? _telemetryTimer;
  Timer? _smsPollTimer;
  bool _isRefreshingAll = false;
  bool _isPollingTelemetry = false;

  RouterController() {
    api = HuaweiHilinkClient(profile: profiles.first);
  }

  RouterProfile get activeProfile => profiles.firstWhere(
        (p) => p.id == activeProfileId,
        orElse: () => profiles.first,
      );

  static CpeClient _createClient(RouterProfile p) => p.vendor == CpeVendor.huaweiH153
      ? HuaweiHilinkClient(profile: p)
      : ZteApiClient(profile: p);

  Future<SharedPreferences?> _safePrefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  Future<void> init() async {
    final prefs = await _safePrefs();
    final savedProfiles = prefs?.getString('cpe_profiles_v2');
    if (savedProfiles != null) {
      try {
        final raw = jsonDecode(savedProfiles) as List<dynamic>;
        final parsed = raw
            .map((e) => RouterProfile.fromJson(e as Map<String, dynamic>))
            .toList();
        if (parsed.isNotEmpty) profiles = parsed;
      } catch (_) {}
    }

    activeProfileId = prefs?.getString('cpe_active_profile_id') ?? profiles.first.id;
    api = _createClient(activeProfile);

    final darkPref = prefs?.getString('theme_mode') ?? 'dark';
    themeMode = darkPref == 'light' ? ThemeMode.light : ThemeMode.dark;

    bridgeEnabled = prefs?.getBool('bridge_enabled') ?? false;
    bridgePollSeconds = prefs?.getInt('bridge_poll_sec') ?? 15;
    final savedChannels = prefs?.getString('bridge_channels');
    if (savedChannels != null) {
      try {
        final list = jsonDecode(savedChannels) as List<dynamic>;
        bridgeChannels = list
            .map((e) => SmsBridgeChannel.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }
    _forwardedSmsIds.addAll(prefs?.getStringList('forwarded_sms_ids') ?? []);

    _cachedLastLoginTime = prefs?.getString('last_login_time_$activeProfileId') ?? '';
    _cachedLastLoginIp = prefs?.getString('last_login_ip_$activeProfileId') ?? '';

    await trafficHistory.load();
    initialized = true;
    notifyListeners();

    await connectAndRefresh();
  }

  Future<void> _persistProfiles() async {
    final prefs = await _safePrefs();
    if (prefs == null) return;
    await prefs.setString(
      'cpe_profiles_v2',
      jsonEncode(profiles.map((p) => p.toJson()).toList()),
    );
    await prefs.setString('cpe_active_profile_id', activeProfileId);
  }

  Future<({bool ok, String message})> switchProfile(String profileId) async {
    final target = profiles.firstWhere(
      (p) => p.id == profileId,
      orElse: () => profiles.first,
    );
    activeProfileId = target.id;
    api = _createClient(target);
    peakDownloadMbps = 0;
    peakUploadMbps = 0;
    downloadHistory.fillRange(0, downloadHistory.length, 0);
    uploadHistory.fillRange(0, uploadHistory.length, 0);

    final prefs = await _safePrefs();
    _cachedLastLoginTime = prefs?.getString('last_login_time_$activeProfileId') ?? '';
    _cachedLastLoginIp = prefs?.getString('last_login_ip_$activeProfileId') ?? '';
    await _persistProfiles();
    notifyListeners();
    return connectAndRefresh();
  }

  Future<({bool ok, String message})> saveProfileAndConnect(RouterProfile next) async {
    final idx = profiles.indexWhere((p) => p.id == next.id);
    if (idx >= 0) {
      profiles[idx] = next;
    } else {
      profiles.add(next);
    }
    activeProfileId = next.id;
    api = _createClient(next);
    await _persistProfiles();
    return connectAndRefresh();
  }

  Future<void> deleteProfile(String profileId) async {
    if (profiles.length <= 1) return;
    profiles.removeWhere((p) => p.id == profileId);
    if (activeProfileId == profileId) {
      await switchProfile(profiles.first.id);
    } else {
      await _persistProfiles();
      notifyListeners();
    }
  }

  Future<void> toggleTheme() async {
    themeMode = themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    final prefs = await _safePrefs();
    await prefs?.setString('theme_mode', themeMode == ThemeMode.dark ? 'dark' : 'light');
    notifyListeners();
  }

  Future<({bool ok, String message})> connectAndRefresh() async {
    _telemetryTimer?.cancel();
    _smsPollTimer?.cancel();
    connecting = true;
    lastError = null;
    notifyListeners();

    final res = await api.login();
    connecting = false;
    if (!res.ok) {
      lastError = res.message.replaceFirst('Exception: ', '');
      notifyListeners();
      return res;
    }

    await refreshAll();

    // Persist local login audit snapshot for next session reference (especially useful on ZTE)
    final prefs = await _safePrefs();
    final nowStr = DateTime.now().toString().substring(0, 19);
    final clientIp = telemetry.loginAudit.currentClientIp.isNotEmpty
        ? telemetry.loginAudit.currentClientIp
        : telemetry.loginAudit.lastLoginIp;
    await prefs?.setString('last_login_time_$activeProfileId', nowStr);
    if (clientIp.isNotEmpty) {
      await prefs?.setString('last_login_ip_$activeProfileId', clientIp);
    }

    _startPolling();
    return res;
  }

  void _startPolling() {
    _telemetryTimer?.cancel();
    final pollSeconds = activeProfile.vendor == CpeVendor.huaweiH153 ? 4 : 3;
    _telemetryTimer = Timer.periodic(Duration(seconds: pollSeconds), (_) {
      if (api.isLoggedIn && !_isRefreshingAll && !_isPollingTelemetry && !connecting) {
        refreshTelemetryOnly();
      }
    });

    _smsPollTimer?.cancel();
    _smsPollTimer = Timer.periodic(Duration(seconds: bridgePollSeconds), (_) {
      if (api.isLoggedIn && bridgeEnabled && !_isRefreshingAll && !connecting) {
        pollAndForwardSms();
      }
    });
  }

  RouterTelemetry _mergeFallbackAudit(RouterTelemetry raw) {
    final a = raw.loginAudit;
    final mergedAudit = LoginAuditInfo(
      lastLoginTime: a.lastLoginTime.isNotEmpty ? a.lastLoginTime : _cachedLastLoginTime,
      lastLoginIp: a.lastLoginIp.isNotEmpty
          ? a.lastLoginIp
          : (_cachedLastLoginIp.isNotEmpty ? _cachedLastLoginIp : a.currentClientIp),
      lastLoginState: a.lastLoginState.isNotEmpty
          ? a.lastLoginState
          : (a.lastLoginTime.isNotEmpty || _cachedLastLoginTime.isNotEmpty
              ? '上次登录正常'
              : '首次登录'),
      currentClientIp: a.currentClientIp.isNotEmpty ? a.currentClientIp : a.lastLoginIp,
    );
    return RouterTelemetry(
      networkType: raw.networkType,
      provider: raw.provider,
      pppStatus: raw.pppStatus,
      wanIp: raw.wanIp,
      wanIpv6: raw.wanIpv6,
      wanApn: raw.wanApn,
      opMode: raw.opMode,
      dialMode: raw.dialMode,
      roamingStatus: raw.roamingStatus,
      netSelect: raw.netSelect,
      netSelectMode: raw.netSelectMode,
      lteRsrp: raw.lteRsrp,
      lteRsrq: raw.lteRsrq,
      lteSnr: raw.lteSnr,
      lteRssi: raw.lteRssi,
      ltePci: raw.ltePci,
      cellIdHex: raw.cellIdHex,
      wanActiveBand: raw.wanActiveBand,
      wanActiveChannel: raw.wanActiveChannel,
      ltePcellBand: raw.ltePcellBand,
      ltePcellBw: raw.ltePcellBw,
      lteCaRaw: raw.lteCaRaw,
      caScells: raw.caScells,
      nr5gRsrp: raw.nr5gRsrp,
      nr5gSinr: raw.nr5gSinr,
      nr5gPci: raw.nr5gPci,
      nr5gBand: raw.nr5gBand,
      nr5gChannel: raw.nr5gChannel,
      nr5gCellIdHex: raw.nr5gCellIdHex,
      lteBandLockHex: raw.lteBandLockHex,
      nr5gNsaBandLock: raw.nr5gNsaBandLock,
      nr5gSaBandLock: raw.nr5gSaBandLock,
      dnsMode: raw.dnsMode,
      primaryDns: raw.primaryDns,
      secondaryDns: raw.secondaryDns,
      ipv6DnsMode: raw.ipv6DnsMode,
      ipv6PrimaryDns: raw.ipv6PrimaryDns,
      ipv6SecondaryDns: raw.ipv6SecondaryDns,
      pdpType: raw.pdpType,
      rxBps: raw.rxBps,
      txBps: raw.txBps,
      sessionRxBytes: raw.sessionRxBytes,
      sessionTxBytes: raw.sessionTxBytes,
      sessionSeconds: raw.sessionSeconds,
      monthlyRxBytes: raw.monthlyRxBytes,
      monthlyTxBytes: raw.monthlyTxBytes,
      dataLimitEnabled: raw.dataLimitEnabled,
      dataLimitSize: raw.dataLimitSize,
      dataLimitUnit: raw.dataLimitUnit,
      dataAlertPercent: raw.dataAlertPercent,
      trafficClearDate: raw.trafficClearDate,
      tempMdm: raw.tempMdm,
      temp5g: raw.temp5g,
      tempWifi: raw.tempWifi,
      thermPaLevel: raw.thermPaLevel,
      thermTjLevel: raw.thermTjLevel,
      modelName: raw.modelName,
      firmwareVersion: raw.firmwareVersion,
      crVersion: raw.crVersion,
      hardwareVersion: raw.hardwareVersion,
      webVersion: raw.webVersion,
      imei: raw.imei,
      imsi: raw.imsi,
      macAddress: raw.macAddress,
      wifiEnabled: raw.wifiEnabled,
      connectedDevicesCount:
          devices.isNotEmpty ? devices.where((d) => d.isOnline).length : raw.connectedDevicesCount,
      smsUnreadCount: raw.smsUnreadCount,
      nightModeLedEnabled: raw.nightModeLedEnabled,
      antExternalEnabled: raw.antExternalEnabled,
      thermalControlEnabled: raw.thermalControlEnabled,
      watchdogEnabled: raw.watchdogEnabled,
      smsStorage: raw.smsStorage,
      loginAudit: mergedAudit,
    );
  }

  Future<void> refreshTelemetryOnly() async {
    if (_isPollingTelemetry) return;
    _isPollingTelemetry = true;
    try {
      final raw = await api.fetchTelemetry();
      telemetry = _mergeFallbackAudit(raw);
      final dlMbps = raw.rxBps / 1e6;
      final ulMbps = raw.txBps / 1e6;
      if (dlMbps > peakDownloadMbps) peakDownloadMbps = dlMbps;
      if (ulMbps > peakUploadMbps) peakUploadMbps = ulMbps;
      downloadHistory
        ..removeAt(0)
        ..add(dlMbps);
      uploadHistory
        ..removeAt(0)
        ..add(ulMbps);
      await trafficHistory.recordLiveCounters(
        monthlyRx: raw.monthlyRxBytes,
        monthlyTx: raw.monthlyTxBytes,
        rxBps: raw.rxBps,
        txBps: raw.txBps,
        demoMode: api.profile.demoMode,
      );
      lastError = null;
      notifyListeners();
    } catch (e) {
      lastError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    } finally {
      _isPollingTelemetry = false;
    }
  }

  Future<void> setSmsMemStore(int memStore) async {
    smsMemStore = memStore;
    try {
      smsMessages = await api.fetchSmsMessages(memStore: memStore);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> refreshAll() async {
    if (_isRefreshingAll) return;
    _isRefreshingAll = true;
    try {
      // Load telemetry FIRST so Dashboard signal, speed & login audit appear in ~0.3s,
      // then sequentially hydrate sub-modules (prevents concurrent bursts on Huawei H153-381).
      await refreshTelemetryOnly();

      devices = await api.fetchConnectedDevices().catchError((_) => <ConnectedDevice>[]);
      telemetry = _mergeFallbackAudit(telemetry);
      notifyListeners();

      staticDhcpLeases =
          await api.fetchStaticDhcpLeases().catchError((_) => <DhcpStaticLease>[]);
      final wifi = await api.fetchWifiConfigs().catchError((_) => (
            wifi24: wifi24,
            wifi5: wifi5,
            guest: wifiGuest,
            bandSteering: bandSteering,
          ));
      wifi24 = wifi.wifi24;
      wifi5 = wifi.wifi5;
      wifiGuest = wifi.guest;
      bandSteering = wifi.bandSteering;

      smsMessages = await api
          .fetchSmsMessages(memStore: smsMemStore)
          .catchError((_) => <SmsMessageItem>[]);
      contacts = await api.fetchPhonebook().catchError((_) => <PhonebookContact>[]);
      lanConfig = await api.fetchLanConfig().catchError((_) => lanConfig);
      firewall = await api.fetchFirewallState().catchError((_) => firewall);

      notifyListeners();
    } catch (e) {
      lastError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    } finally {
      _isRefreshingAll = false;
    }
  }

  Future<void> setBridgeEnabled(bool enabled) async {
    bridgeEnabled = enabled;
    final prefs = await _safePrefs();
    await prefs?.setBool('bridge_enabled', enabled);
    if (enabled) {
      if (_forwardedSmsIds.isEmpty) {
        for (final m in smsMessages) {
          _forwardedSmsIds.add(m.id);
        }
        await prefs?.setStringList('forwarded_sms_ids', _forwardedSmsIds.toList());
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
    final prefs = await _safePrefs();
    await prefs?.setString(
      'bridge_channels',
      jsonEncode(bridgeChannels.map((c) => c.toJson()).toList()),
    );
  }

  Future<void> pollAndForwardSms({bool forceLatest = false}) async {
    try {
      final fetched = await api.fetchSmsMessages(memStore: 1);
      if (smsMemStore == 1) smsMessages = fetched;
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

      final prefs = await _safePrefs();
      await prefs?.setStringList('forwarded_sms_ids', _forwardedSmsIds.toList());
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
