import '../models/router_models.dart';

/// Unified abstract CPE backend contract implemented by both:
/// - [ZteApiClient] (ZTE MC801A1 goform API)
/// - [HuaweiHilinkClient] (Huawei H153-381 / 5G CPE 5s HiLink XML + SCRAM-SHA256 API)
abstract class CpeClient {
  RouterProfile get profile;
  set profile(RouterProfile value);
  bool get isLoggedIn;

  Future<({bool ok, String message})> login();
  Future<void> logout();

  // Telemetry & Status
  Future<RouterTelemetry> fetchTelemetry();

  // RF, Band Lock, Cell Lock, DNS & Hardware Controls
  Future<bool> setMobileData(bool connect);
  Future<bool> setNetworkMode(String mode);
  Future<bool> setLteBandLock(List<int> bands);
  Future<bool> setNr5gBandLock(List<String> bands, {String? saNsaType});
  Future<bool> setLteCellLock({required String pci, required String earfcn});
  Future<bool> setNr5gCellLock(String cellSpec);
  Future<bool> setCustomDns({
    required bool manual,
    String primaryDns = '',
    String secondaryDns = '',
  });
  Future<bool> saveApnProfile({
    required String profileName,
    required String apn,
    required String pdpType,
    required String authMode,
    String username = '',
    String password = '',
  });
  Future<({int progress, String quality})> runSignalPositionDetect();
  Future<bool> setExternalAntenna(bool external);
  Future<bool> setThermalControl(bool enable, {bool ledAlert = true});
  Future<bool> setWatchdog({
    required bool enable,
    String detectUrl = '223.5.5.5',
    String pingTimes = '3',
    String timeGap = '60',
    String timeout = '5',
    bool rebootOnFail = true,
  });

  // SMS & Storage Cleanup & Phonebook
  Future<List<SmsMessageItem>> fetchSmsMessages({
    int memStore = 1,
    int tags = 10,
    int count = 50,
  });
  Future<bool> sendSms({required String number, required String body});
  Future<bool> markSmsRead(List<String> ids);
  Future<bool> deleteSms(List<String> ids);
  Future<bool> deleteAllSms({int memStore = 1});
  Future<List<PhonebookContact>> fetchPhonebook();
  Future<bool> saveContact({
    required String name,
    required String mobile,
    String group = 'common',
  });

  // Wi-Fi, Connected Devices & DHCP IP Reservations
  Future<({
    WifiAccessPointConfig wifi24,
    WifiAccessPointConfig wifi5,
    WifiAccessPointConfig guest,
    bool bandSteering,
  })> fetchWifiConfigs();
  Future<bool> setWifiMasterSwitch(bool enabled, {bool bandSteering = false});
  Future<bool> saveWifiAp(WifiAccessPointConfig cfg);
  Future<bool> startWps({int chipIndex = 1});
  Future<List<ConnectedDevice>> fetchConnectedDevices();
  Future<bool> renameDevice({required String mac, required String hostname});
  Future<bool> blockDeviceMac(String mac, String hostname);

  Future<List<DhcpStaticLease>> fetchStaticDhcpLeases();
  Future<bool> saveStaticDhcpLease({
    required String mac,
    required String ip,
    required String hostname,
  });
  Future<bool> deleteStaticDhcpLease(DhcpStaticLease lease);

  // Router, LAN/DHCP, Firewall, VPN, Traffic & System
  Future<LanConfig> fetchLanConfig();
  Future<bool> saveLanConfig(LanConfig cfg);
  Future<FirewallState> fetchFirewallState();
  Future<bool> setDmz(bool enable, String ip);
  Future<bool> setUpnp(bool enable);
  Future<bool> setNatMode(bool symmetric);
  Future<bool> addPortForward(PortForwardRule rule);
  Future<bool> setOperationMode(String opMode);
  Future<bool> saveVpnConfig(VpnConfig cfg);
  Future<bool> setTrafficLimit({
    required bool enabled,
    required String limitGb,
    required String alertPercent,
    required String clearDate,
  });
  Future<bool> resetTrafficCounter();
  Future<bool> calibrateMonthlyTraffic(double usedGb);
  Future<bool> setNightModeLed(bool enable, {String start = '22:00', String end = '07:00'});
  Future<String> sendUssd(String code);
  Future<bool> changeAdminPassword(String oldPwd, String newPwd);
  Future<bool> rebootRouter();
  Future<bool> shutdownRouter();
  Future<bool> factoryReset();
}
