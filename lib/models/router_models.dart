/// Data models for ZTE MC801A1 5G CPE (firmware BD_FLYMODEMMC801A1V1.0.0B06+)

class RouterProfile {
  final String host;
  final String password;
  final bool demoMode;

  const RouterProfile({
    this.host = '192.168.100.1',
    this.password = 'admin',
    this.demoMode = false,
  });

  String get baseUrl {
    final cleaned = host.trim().replaceAll(RegExp(r'^https?://'), '').replaceAll(RegExp(r'/$'), '');
    return 'http://$cleaned';
  }

  RouterProfile copyWith({String? host, String? password, bool? demoMode}) =>
      RouterProfile(
        host: host ?? this.host,
        password: password ?? this.password,
        demoMode: demoMode ?? this.demoMode,
      );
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

  // Band Locks & DNS (j0sp0r)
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

  // Wi-Fi & Status counters
  final bool wifiEnabled;
  final int connectedDevicesCount;
  final int smsUnreadCount;
  final bool nightModeLedEnabled;
  final bool antExternalEnabled;
  final bool thermalControlEnabled;
  final bool watchdogEnabled;

  const RouterTelemetry({
    this.networkType = 'SA',
    this.provider = 'China Telecom',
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
    this.modelName = 'MC801A1',
    this.firmwareVersion = 'BD_FLYMODEMMC801A1V1.0.0B06',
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

  /// Decodes gNodeB / eNodeB and Sector from hex cell_id (exact j0sp0r math).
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
  final String group; // common, family, friend, colleague
  final int location; // 1=device, 0=SIM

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

  const ConnectedDevice({
    required this.mac,
    required this.ip,
    required this.hostname,
    this.interfaceType = 'Wi-Fi',
    this.blocked = false,
  });
}

class WifiAccessPointConfig {
  final int chipIndex; // 0=2.4GHz, 1=5GHz
  final int apIndex; // 0=Main, 1=Guest
  final bool enabled;
  final String ssid;
  final String password;
  final String authMode; // OPEN, WPA2PSK, WPAPSKWPA2PSK, WPA2PSKWPA3PSK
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
    this.ssid = 'ZTE_5G_MC801A1',
    this.password = '',
    this.authMode = 'WPAPSKWPA2PSK',
    this.broadcastHidden = false,
    this.apIsolate = false,
    this.maxStations = 22,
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
    this.ipAddress = '192.168.100.1',
    this.subnetMask = '255.255.255.0',
    this.dhcpEnabled = true,
    this.dhcpStart = '192.168.100.100',
    this.dhcpEnd = '192.168.100.200',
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
  final String protocol; // TCP&UDP, TCP, UDP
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
  final String vpnType; // PPTP, L2TP, L2TPV3, GRE, IPSEC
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
  final String type; // telegram, bark, serverchan, pushplus, dingtalk, feishu, wecom, webhook
  final bool enabled;
  final String endpoint; // URL or Bot Token
  final String target; // Chat ID or Device Key or Secret
  final String keywordFilter; // comma-separated keywords, empty = all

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
