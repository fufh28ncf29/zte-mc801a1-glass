/// Unified data models for Multi-CPE support:
/// - ZTE MC801A1 5G CPE (goform JSON API)
/// - Huawei H153-381 / 5G CPE 5s (HiLink XML + SCRAM-SHA256 API)

enum CpeVendor {
  huaweiH153,
  zteMc801a1,
}

extension CpeVendorMeta on CpeVendor {
  String get displayName => this == CpeVendor.huaweiH153
      ? '华为 H153-381 (5G CPE 5s)'
      : '中兴 MC801A1 (5G CPE)';

  String get shortTag => this == CpeVendor.huaweiH153 ? 'Huawei HiLink' : 'ZTE goform';

  String get defaultHost =>
      this == CpeVendor.huaweiH153 ? '192.168.8.1' : '192.168.100.1';

  String get code => this == CpeVendor.huaweiH153 ? 'huawei_h153' : 'zte_mc801a1';

  static CpeVendor fromCode(String? raw) =>
      raw == 'zte_mc801a1' ? CpeVendor.zteMc801a1 : CpeVendor.huaweiH153;
}

class RouterProfile {
  final String id;
  final String name;
  final CpeVendor vendor;
  final String host;
  final String username;
  final String password;
  final bool demoMode;

  const RouterProfile({
    this.id = 'huawei-h153',
    this.name = '华为 5G CPE 5s (H153-381)',
    this.vendor = CpeVendor.huaweiH153,
    this.host = '192.168.8.1',
    this.username = 'admin',
    this.password = 'cloudflare1.',
    this.demoMode = false,
  });

  static List<RouterProfile> defaultProfiles() => const [
        RouterProfile(
          id: 'huawei-h153',
          name: '华为 5G CPE 5s (H153-381)',
          vendor: CpeVendor.huaweiH153,
          host: '192.168.8.1',
          username: 'admin',
          password: 'cloudflare1.',
        ),
        RouterProfile(
          id: 'zte-mc801a1',
          name: '中兴 MC801A1 5G CPE',
          vendor: CpeVendor.zteMc801a1,
          host: '192.168.100.1',
          username: 'admin',
          password: 'admin',
        ),
      ];

  String get baseUrl {
    final cleaned = host
        .trim()
        .replaceAll(RegExp(r'^https?://'), '')
        .replaceAll(RegExp(r'/$'), '');
    return 'http://$cleaned';
  }

  RouterProfile copyWith({
    String? id,
    String? name,
    CpeVendor? vendor,
    String? host,
    String? username,
    String? password,
    bool? demoMode,
  }) =>
      RouterProfile(
        id: id ?? this.id,
        name: name ?? this.name,
        vendor: vendor ?? this.vendor,
        host: host ?? this.host,
        username: username ?? this.username,
        password: password ?? this.password,
        demoMode: demoMode ?? this.demoMode,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'vendor': vendor.code,
        'host': host,
        'username': username,
        'password': password,
        'demoMode': demoMode,
      };

  factory RouterProfile.fromJson(Map<String, dynamic> j) => RouterProfile(
        id: (j['id'] ?? 'profile').toString(),
        name: (j['name'] ?? '5G CPE').toString(),
        vendor: CpeVendorMeta.fromCode(j['vendor']?.toString()),
        host: (j['host'] ?? '192.168.8.1').toString(),
        username: (j['username'] ?? 'admin').toString(),
        password: (j['password'] ?? '').toString(),
        demoMode: j['demoMode'] == true,
      );
}

class LoginAuditInfo {
  final String lastLoginTime;
  final String lastLoginIp;
  final String lastLoginState; // e.g. "成功" / "异常" / "0"
  final String currentClientIp;

  const LoginAuditInfo({
    this.lastLoginTime = '',
    this.lastLoginIp = '',
    this.lastLoginState = '',
    this.currentClientIp = '',
  });

  bool get hasData =>
      lastLoginTime.isNotEmpty ||
      lastLoginIp.isNotEmpty ||
      currentClientIp.isNotEmpty;
}

class SmsStorageInfo {
  final int localUsed;
  final int localMax;
  final int simUsed;
  final int simMax;
  final int unreadCount;

  const SmsStorageInfo({
    this.localUsed = 0,
    this.localMax = 500,
    this.simUsed = 0,
    this.simMax = 0,
    this.unreadCount = 0,
  });

  double get localUsageRatio =>
      localMax > 0 ? (localUsed / localMax).clamp(0.0, 1.0) : 0.0;
}

class DhcpStaticLease {
  final String id;
  final String hostname;
  final String mac;
  final String ip;
  final bool enabled;

  const DhcpStaticLease({
    required this.id,
    required this.hostname,
    required this.mac,
    required this.ip,
    this.enabled = true,
  });
}

class CaScellInfo {
  final String pci;
  final String band;
  final String bandwidth;
  final String earfcn;

  const CaScellInfo({
    required this.pci,
    required this.band,
    required this.bandwidth,
    required this.earfcn,
  });
}

class RouterTelemetry {
  // Connection & Network
  final String networkType; // SA, ENDC, LTE, WCDMA...
  final String provider;
  final String pppStatus;
  final String wanIp;
  final String wanIpv6;
  final String wanApn;
  final String opMode;
  final String dialMode;
  final String roamingStatus;
  final String netSelect; // WL_AND_5G, LTE_AND_5G, Only_5G, Only_LTE...
  final String netSelectMode;

  // 4G LTE Signal
  final String lteRsrp;
  final String lteRsrq;
  final String lteSnr;
  final String lteRssi;
  final String ltePci;
  final String cellIdHex;
  final String wanActiveBand;
  final String wanActiveChannel;
  final String ltePcellBand;
  final String ltePcellBw;
  final String lteCaRaw;
  final List<CaScellInfo> caScells;

  // 5G NR Signal
  final String nr5gRsrp;
  final String nr5gSinr;
  final String nr5gPci;
  final String nr5gBand;
  final String nr5gChannel;
  final String nr5gCellIdHex;

  // Band Locks & DNS
  final String lteBandLockHex;
  final String nr5gNsaBandLock;
  final String nr5gSaBandLock;
  final String dnsMode;
  final String primaryDns;
  final String secondaryDns;
  final String ipv6DnsMode;
  final String ipv6PrimaryDns;
  final String ipv6SecondaryDns;
  final String pdpType;

  // Throughput & Traffic
  final double rxBps;
  final double txBps;
  final int sessionRxBytes;
  final int sessionTxBytes;
  final int sessionSeconds;
  final int monthlyRxBytes;
  final int monthlyTxBytes;
  final bool dataLimitEnabled;
  final String dataLimitSize;
  final String dataLimitUnit;
  final String dataAlertPercent;
  final String trafficClearDate;

  // Hardware, Thermal & Versions
  final String tempMdm;
  final String temp5g;
  final String tempWifi;
  final String thermPaLevel;
  final String thermTjLevel;
  final String modelName;
  final String firmwareVersion;
  final String crVersion;
  final String hardwareVersion;
  final String webVersion;
  final String imei;
  final String imsi;
  final String macAddress;

  // Wi-Fi, SMS Storage, Login Audit & Status counters
  final bool wifiEnabled;
  final int connectedDevicesCount;
  final int smsUnreadCount;
  final bool nightModeLedEnabled;
  final bool antExternalEnabled;
  final bool thermalControlEnabled;
  final bool watchdogEnabled;
  final SmsStorageInfo smsStorage;
  final LoginAuditInfo loginAudit;

  const RouterTelemetry({
    this.networkType = 'SA',
    this.provider = '中国电信',
    this.pppStatus = 'ppp_connected',
    this.wanIp = '',
    this.wanIpv6 = '',
    this.wanApn = 'ctnet',
    this.opMode = 'PPP',
    this.dialMode = 'auto_dial',
    this.roamingStatus = 'Home',
    this.netSelect = 'WL_AND_5G',
    this.netSelectMode = 'auto_select',
    this.lteRsrp = '',
    this.lteRsrq = '',
    this.lteSnr = '',
    this.lteRssi = '',
    this.ltePci = '',
    this.cellIdHex = '',
    this.wanActiveBand = '',
    this.wanActiveChannel = '',
    this.ltePcellBand = '',
    this.ltePcellBw = '',
    this.lteCaRaw = '',
    this.caScells = const [],
    this.nr5gRsrp = '',
    this.nr5gSinr = '',
    this.nr5gPci = '',
    this.nr5gBand = '',
    this.nr5gChannel = '',
    this.nr5gCellIdHex = '',
    this.lteBandLockHex = '',
    this.nr5gNsaBandLock = '',
    this.nr5gSaBandLock = '',
    this.dnsMode = 'auto',
    this.primaryDns = '',
    this.secondaryDns = '',
    this.ipv6DnsMode = 'auto',
    this.ipv6PrimaryDns = '',
    this.ipv6SecondaryDns = '',
    this.pdpType = 'IPv4v6',
    this.rxBps = 0,
    this.txBps = 0,
    this.sessionRxBytes = 0,
    this.sessionTxBytes = 0,
    this.sessionSeconds = 0,
    this.monthlyRxBytes = 0,
    this.monthlyTxBytes = 0,
    this.dataLimitEnabled = false,
    this.dataLimitSize = '500',
    this.dataLimitUnit = 'data',
    this.dataAlertPercent = '80',
    this.trafficClearDate = '1',
    this.tempMdm = '',
    this.temp5g = '',
    this.tempWifi = '',
    this.thermPaLevel = '0',
    this.thermTjLevel = '0',
    this.modelName = 'H153-381',
    this.firmwareVersion = '',
    this.crVersion = '',
    this.hardwareVersion = '',
    this.webVersion = '',
    this.imei = '',
    this.imsi = '',
    this.macAddress = '',
    this.wifiEnabled = true,
    this.connectedDevicesCount = 0,
    this.smsUnreadCount = 0,
    this.nightModeLedEnabled = false,
    this.antExternalEnabled = false,
    this.thermalControlEnabled = true,
    this.watchdogEnabled = false,
    this.smsStorage = const SmsStorageInfo(),
    this.loginAudit = const LoginAuditInfo(),
  });

  bool get isConnected =>
      pppStatus.contains('connected') && !pppStatus.contains('disconnected');

  double? get activeRsrp =>
      double.tryParse(nr5gRsrp.isNotEmpty ? nr5gRsrp : lteRsrp);

  double? get activeSinr =>
      double.tryParse(nr5gSinr.isNotEmpty ? nr5gSinr : lteSnr);

  int get activeCarrierCount {
    int count = 1 + caScells.length;
    if (networkType == 'ENDC' && nr5gBand.isNotEmpty) count += 1;
    return count;
  }

  /// Decodes gNodeB / eNodeB and Sector from hex cell_id.
  ({String nodeType, String nodeId, String sector}) get decodedCell {
    if (networkType == 'SA' && nr5gCellIdHex.isNotEmpty) {
      final id = int.tryParse(nr5gCellIdHex, radix: 16);
      if (id != null) {
        return (
          nodeType: 'gNodeB',
          nodeId: '${id ~/ 4096}',
          sector: '${(id % 4096) ~/ 16}',
        );
      }
    }
    if (cellIdHex.isNotEmpty) {
      final id = int.tryParse(cellIdHex, radix: 16);
      if (id != null) {
        return (
          nodeType: 'eNodeB',
          nodeId: '${id ~/ 256}',
          sector: '${id % 256}',
        );
      }
    }
    return (nodeType: 'Cell', nodeId: '—', sector: '—');
  }

  /// Decodes 128-bit hex `lte_band_lock` into band numbers (Bit 0 = Band 1).
  List<int> get lockedLteBands {
    if (lteBandLockHex.isEmpty) return [];
    try {
      final clean = lteBandLockHex.toLowerCase().replaceFirst('0x', '');
      final mask = BigInt.parse(clean, radix: 16);
      final bands = <int>[];
      for (int i = 0; i < 128; i++) {
        if (((mask >> i) & BigInt.one) == BigInt.one) {
          bands.add(i + 1);
        }
      }
      return bands;
    } catch (_) {
      return [];
    }
  }

  List<String> get lockedNrBands {
    final src = nr5gSaBandLock.isNotEmpty ? nr5gSaBandLock : nr5gNsaBandLock;
    if (src.isEmpty) return [];
    return src
        .split(RegExp(r'[,+]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }
}

class SmsMessageItem {
  final String id;
  final String number;
  final String content;
  final String date;
  final String tag; // "0"=read inbox, "1"=unread inbox, "2"=sent, "3"=sent fail, "4"=draft
  final int memStore; // 1=device, 0=SIM

  const SmsMessageItem({
    required this.id,
    required this.number,
    required this.content,
    required this.date,
    required this.tag,
    this.memStore = 1,
  });

  bool get isUnread => tag == '1';
  bool get isInbox => tag == '0' || tag == '1';
  bool get isSent => tag == '2' || tag == '3';
  bool get isDraft => tag == '4';
}

class PhonebookContact {
  final String index;
  final String name;
  final String mobile;
  final String homePhone;
  final String officePhone;
  final String email;
  final String group;
  final int location;

  const PhonebookContact({
    required this.index,
    required this.name,
    required this.mobile,
    this.homePhone = '',
    this.officePhone = '',
    this.email = '',
    this.group = 'common',
    this.location = 1,
  });
}

class ConnectedDevice {
  final String mac;
  final String ip;
  final String hostname;
  final String interfaceType; // 2.4GHz, 5GHz, Guest, LAN
  final bool blocked;
  final bool isOnline;
  final String addressSource; // DHCP / Static
  final int leaseTimeSeconds;
  final String brand;

  const ConnectedDevice({
    required this.mac,
    required this.ip,
    required this.hostname,
    this.interfaceType = 'Wi-Fi',
    this.blocked = false,
    this.isOnline = true,
    this.addressSource = 'DHCP',
    this.leaseTimeSeconds = 0,
    this.brand = '',
  });
}

class WifiAccessPointConfig {
  final int chipIndex; // 0=2.4GHz, 1=5GHz
  final int apIndex; // 0=Main, 1=Guest
  final bool enabled;
  final String ssid;
  final String password;
  final String authMode;
  final bool broadcastHidden;
  final bool apIsolate;
  final int maxStations;
  final String channel;
  final String bandwidth;
  final String wirelessMode;
  final String guestActiveTime;

  const WifiAccessPointConfig({
    required this.chipIndex,
    required this.apIndex,
    this.enabled = true,
    this.ssid = '5G_CPE_WiFi',
    this.password = '',
    this.authMode = 'WPAPSKWPA2PSK',
    this.broadcastHidden = false,
    this.apIsolate = false,
    this.maxStations = 32,
    this.channel = '0',
    this.bandwidth = '80',
    this.wirelessMode = '8',
    this.guestActiveTime = '0',
  });
}

class LanConfig {
  final String ipAddress;
  final String subnetMask;
  final bool dhcpEnabled;
  final String dhcpStart;
  final String dhcpEnd;
  final String dhcpLeaseHours;
  final String mtu;
  final String tcpMss;

  const LanConfig({
    this.ipAddress = '192.168.8.1',
    this.subnetMask = '255.255.255.0',
    this.dhcpEnabled = true,
    this.dhcpStart = '192.168.8.2',
    this.dhcpEnd = '192.168.8.254',
    this.dhcpLeaseHours = '24',
    this.mtu = '1500',
    this.tcpMss = '1460',
  });
}

class PortForwardRule {
  final int index;
  final String ipAddress;
  final String portStart;
  final String portEnd;
  final String protocol;
  final String comment;

  const PortForwardRule({
    required this.index,
    required this.ipAddress,
    required this.portStart,
    required this.portEnd,
    required this.protocol,
    required this.comment,
  });
}

class FirewallState {
  final bool portForwardEnabled;
  final List<PortForwardRule> portForwardRules;
  final bool dmzEnabled;
  final String dmzIp;
  final bool upnpEnabled;
  final bool natSymmetric;
  final bool remoteMgmtEnabled;
  final bool wanPingBlocked;

  const FirewallState({
    this.portForwardEnabled = false,
    this.portForwardRules = const [],
    this.dmzEnabled = false,
    this.dmzIp = '',
    this.upnpEnabled = true,
    this.natSymmetric = false,
    this.remoteMgmtEnabled = false,
    this.wanPingBlocked = true,
  });
}

class VpnConfig {
  final String vpnType;
  final String serverIp;
  final String account;
  final String password;
  final String l2tpSecret;
  final bool autoStart;
  final String status;

  const VpnConfig({
    this.vpnType = 'L2TP',
    this.serverIp = '',
    this.account = '',
    this.password = '',
    this.l2tpSecret = '',
    this.autoStart = false,
    this.status = 'disconnected',
  });
}

class SmsBridgeChannel {
  final String id;
  final String name;
  final String type;
  final bool enabled;
  final String endpoint;
  final String target;
  final String keywordFilter;

  const SmsBridgeChannel({
    required this.id,
    required this.name,
    required this.type,
    this.enabled = true,
    required this.endpoint,
    this.target = '',
    this.keywordFilter = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'enabled': enabled,
        'endpoint': endpoint,
        'target': target,
        'keywordFilter': keywordFilter,
      };

  factory SmsBridgeChannel.fromJson(Map<String, dynamic> j) => SmsBridgeChannel(
        id: j['id'] ?? '',
        name: j['name'] ?? '',
        type: j['type'] ?? 'webhook',
        enabled: j['enabled'] ?? true,
        endpoint: j['endpoint'] ?? '',
        target: j['target'] ?? '',
        keywordFilter: j['keywordFilter'] ?? '',
      );
}

class BridgeDeliveryLog {
  final DateTime timestamp;
  final String channelName;
  final String smsNumber;
  final String preview;
  final bool success;
  final String detail;

  const BridgeDeliveryLog({
    required this.timestamp,
    required this.channelName,
    required this.smsNumber,
    required this.preview,
    required this.success,
    required this.detail,
  });
}
