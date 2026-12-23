import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import '../models/router_models.dart';
import 'cpe_client.dart';

/// Native Dart HTTP client for ZTE MC801A1 (firmware BD_FLYMODEMMC801A1V1.0.0B06+)
/// Implements exact SHA-256 challenge login, MD5 AD write tokens, UCS-2 SMS codec,
/// complete MC801A1 goform APIs, and j0sp0r/ZTE-MC801-change-DNS advanced controls.
class ZteApiClient implements CpeClient {
  static const Duration _requestTimeout = Duration(seconds: 15);

  static http.Client _createDirectHttpClient() {
    final io = HttpClient();
    io.findProxy = (_) => 'DIRECT';
    io.maxConnectionsPerHost = 2;
    io.connectionTimeout = const Duration(seconds: 12);
    io.idleTimeout = const Duration(seconds: 4);
    return IOClient(io);
  }

  @override
  RouterProfile profile;
  final http.Client _http = _createDirectHttpClient();

  String _cookieHeader = '';
  String _waInnerVersion = '';
  String _crVersion = '';
  bool _loggedIn = false;

  // Demo mode live state
  String _demoNetMode = 'WL_AND_5G';
  String _demoLteMask = '0xA3E2AB0908DF';
  String _demoNrMask = '1,28,41,78,79';
  String _demoDnsMode = 'manual';
  String _demoDns1 = '223.5.5.5';
  String _demoDns2 = '1.1.1.1';
  bool _demoDataOn = true;
  bool _demoWifiOn = true;
  bool _demoLedNight = false;
  bool _demoAntExt = false;
  bool _demoThermal = true;
  final List<DhcpStaticLease> _demoStaticLeases = [
    const DhcpStaticLease(
      id: '0',
      hostname: 'HomeLab-NAS',
      mac: '74:4D:28:11:CC:51',
      ip: '192.168.100.112',
    ),
  ];
  final List<SmsMessageItem> _demoSms = [
    const SmsMessageItem(
      id: '104',
      number: '10001',
      content: '【中国电信】尊敬的用户，您本月5G畅享套餐已用流量 84.62GB，剩余通用流量 415.38GB，当前处于 5G SA 独立组网覆盖区域。',
      date: '26,12,23,00,04,18,+32',
      tag: '1',
    ),
    const SmsMessageItem(
      id: '103',
      number: '106819204412',
      content: '【Apple】您的 Apple ID 验证码为：582914，10分钟内有效，请勿向任何人泄露。',
      date: '26,12,22,22,41,09,+32',
      tag: '0',
    ),
    const SmsMessageItem(
      id: '102',
      number: '95588',
      content: '您尾号8826的储蓄卡账户于12月22日支出人民币128.00元（云服务续费），当前余额详见手机银行。',
      date: '26,12,22,19,15,32,+32',
      tag: '0',
    ),
    const SmsMessageItem(
      id: '101',
      number: '10001',
      content: 'CXLL',
      date: '26,12,22,18,00,05,+32',
      tag: '2',
    ),
  ];

  ZteApiClient({RouterProfile? profile})
      : profile = profile ??
            const RouterProfile(
              id: 'zte-mc801a1',
              name: '中兴 MC801A1 5G CPE',
              vendor: CpeVendor.zteMc801a1,
              host: '192.168.100.1',
              password: 'admin',
            );

  @override
  bool get isLoggedIn => profile.demoMode ? true : _loggedIn;

  Map<String, String> get _headers => {
        'Referer': '${profile.baseUrl}/index.html',
        'X-Requested-With': 'XMLHttpRequest',
        if (_cookieHeader.isNotEmpty) 'Cookie': _cookieHeader,
      };

  void _captureCookies(http.Response res) {
    final setCookie = res.headers['set-cookie'];
    if (setCookie == null || setCookie.isEmpty) return;
    final parts = setCookie
        .split(RegExp(r',(?=[^ ;]+=)'))
        .map((s) => s.split(';').first.trim())
        .where((s) => s.contains('='))
        .toList();
    if (parts.isNotEmpty) {
      _cookieHeader = parts.join('; ');
    }
  }

  /// Uppercase SHA-256 hex digest matching ZTE `paswordAlgorithmsCookie`.
  static String sha256Upper(String input) =>
      sha256.convert(utf8.encode(input)).toString().toUpperCase();

  /// Lowercase MD5 hex digest matching ZTE `hex_md5`.
  static String md5Lower(String input) =>
      md5.convert(utf8.encode(input)).toString().toLowerCase();

  /// Exact MC801A1 UCS-2 hex encoder (ported from `js/util.js:encodeMessage`).
  static String encodeUcs2(String text) {
    final buf = StringBuffer();
    for (final unit in text.codeUnits) {
      buf.write(unit.toRadixString(16).toUpperCase().padLeft(4, '0'));
    }
    return buf.toString();
  }

  /// Exact MC801A1 UCS-2 hex decoder (ported from `js/util.js:decodeMessage`).
  static String decodeUcs2(String hex) {
    if (hex.isEmpty) return '';
    final clean = hex.trim();
    if (!RegExp(r'^[0-9A-Fa-f]+$').hasMatch(clean) || clean.length % 4 != 0) {
      return hex;
    }
    final units = <int>[];
    for (int i = 0; i < clean.length; i += 4) {
      units.add(int.parse(clean.substring(i, i + 4), radix: 16));
    }
    return String.fromCharCodes(units);
  }

  /// Detects GSM7 vs UNICODE encoding type for `SEND_SMS`.
  static String detectSmsEncodeType(String text) {
    for (final unit in text.codeUnits) {
      if (unit > 127) return 'UNICODE';
    }
    return 'GSM7_default';
  }

  /// Formats ZTE SMS timestamp `yy;MM;dd;HH;mm;ss;+tz`.
  static String currentZteSmsTime() {
    final now = DateTime.now();
    final yy = (now.year % 100).toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mi = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    final offsetHours = now.timeZoneOffset.inHours;
    final sign = offsetHours >= 0 ? '+' : '-';
    return '$yy;$mm;$dd;$hh;$mi;$ss;$sign${offsetHours.abs()}';
  }

  Future<Map<String, dynamic>> getCmd(
    String cmd, {
    bool multiData = true,
    Map<String, String>? extraParams,
  }) async {
    final query = <String, String>{
      'isTest': 'false',
      'cmd': cmd,
      if (multiData) 'multi_data': '1',
      '_': DateTime.now().millisecondsSinceEpoch.toString(),
      if (extraParams != null) ...extraParams,
    };
    final uri = Uri.parse('${profile.baseUrl}/goform/goform_get_cmd_process')
        .replace(queryParameters: query);
    final http.Response res;
    try {
      res = await _http.get(uri, headers: _headers).timeout(_requestTimeout);
    } on TimeoutException {
      throw Exception(
        '请求 ${profile.host} ($cmd) 超时 (${_requestTimeout.inSeconds}s)。请确认已连接中兴 CPE Wi-Fi、允许 iOS「本地网络」权限，且代理已绕过 ${profile.host}',
      );
    }
    _captureCookies(res);
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode} reading $cmd');
    }
    final decoded = jsonDecode(res.body);
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  /// Computes fresh `AD` token: `md5(md5(wa_inner_version + cr_version) + RD)`.
  Future<String> _fetchAdToken() async {
    final data = await getCmd('wa_inner_version,cr_version,RD');
    final wa = (data['wa_inner_version'] ?? _waInnerVersion).toString();
    final cr = (data['cr_version'] ?? _crVersion).toString();
    final rd = (data['RD'] ?? '').toString();
    if (wa.isNotEmpty) _waInnerVersion = wa;
    _crVersion = cr;
    return md5Lower(md5Lower(wa + cr) + rd);
  }

  Future<Map<String, dynamic>> setCmd(
    String goformId,
    Map<String, String> params, {
    bool includeAd = true,
  }) async {
    final body = <String, String>{
      'isTest': 'false',
      'goformId': goformId,
      ...params,
    };
    if (includeAd && goformId != 'LOGIN' && goformId != 'SET_WEB_LANGUAGE') {
      body['AD'] = await _fetchAdToken();
    }
    final uri = Uri.parse('${profile.baseUrl}/goform/goform_set_cmd_process');
    final http.Response res;
    try {
      res = await _http
          .post(
            uri,
            headers: {
              ..._headers,
              'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
            },
            body: body,
          )
          .timeout(_requestTimeout);
    } on TimeoutException {
      throw Exception(
        '写入 ${profile.host} ($goformId) 超时 (${_requestTimeout.inSeconds}s)。请检查 Wi-Fi 与代理绕过设置',
      );
    }
    _captureCookies(res);
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode} writing $goformId');
    }
    final decoded = jsonDecode(res.body);
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  /// Logs into ZTE MC801A1 using SHA-256 challenge (`WEB_ATTR_IF_SUPPORT_SHA256 = 2`),
  /// with automatic fallback to Base64 for legacy firmware.
  Future<({bool ok, String message})> login() async {
    if (profile.demoMode) {
      _loggedIn = true;
      return (ok: true, message: '已进入演示模式 (MC801A1 实时仿真)');
    }
    try {
      final meta = await getCmd('LD,wa_inner_version,cr_version,loginfo');
      _waInnerVersion = (meta['wa_inner_version'] ?? '').toString();
      _crVersion = (meta['cr_version'] ?? '').toString();
      final ld = (meta['LD'] ?? '').toString();

      final hashedPwd = ld.isNotEmpty
          ? sha256Upper(sha256Upper(profile.password) + ld)
          : base64Encode(utf8.encode(profile.password));

      final res = await setCmd(
        'LOGIN',
        {'password': hashedPwd},
        includeAd: false,
      );
      final code = (res['result'] ?? '').toString();
      if (code == '0' || code == '4') {
        _loggedIn = true;
        return (ok: true, message: '已连接至 ${profile.host}');
      }
      _loggedIn = false;
      switch (code) {
        case '3':
          return (ok: false, message: '路由器管理员密码错误');
        case '2':
          return (ok: false, message: '已有其他设备登录此路由器');
        case '5':
          return (ok: false, message: '登录尝试次数过多，请稍后再试');
        default:
          return (ok: false, message: '登录失败 (result=$code)');
      }
    } catch (e) {
      _loggedIn = false;
      final clean = e.toString().replaceFirst('Exception: ', '');
      return (ok: false, message: '无法连接 ${profile.host}: $clean');
    }
  }

  Future<void> logout() async {
    if (profile.demoMode) return;
    try {
      await setCmd('LOGOUT', {});
    } catch (_) {}
    _loggedIn = false;
    _cookieHeader = '';
  }

  // ===========================================================================
  // 1. TELEMETRY, SIGNAL & OVERVIEW (MC801A1 + j0sp0r full field set)
  // ===========================================================================

  static const String _telemetryBatch1 =
      'network_type,network_provider_fullname,network_provider,ppp_status,wan_ipaddr,ipv6_wan_ipaddr,wan_apn,opms_wan_mode,dial_mode,simcard_roam,net_select,net_select_mode,lte_rsrp,lte_rsrq,lte_snr,lte_rssi,lte_pci,cell_id,wan_active_band,wan_active_channel,lte_ca_pcell_band,lte_ca_pcell_bandwidth,lte_multi_ca_scell_info,Z5g_rsrp,Z5g_SINR,nr5g_pci,nr5g_action_band,nr5g_action_channel,nr5g_cell_id';

  static const String _telemetryBatch2 =
      'lte_band_lock,nr5g_nsa_band_lock,nr5g_sa_band_lock,dns_mode,prefer_dns_manual,standby_dns_manual,ipv6_dns_mode,ipv6_prefer_dns_manual,ipv6_standby_dns_manual,pdp_type,realtime_rx_thrpt,realtime_tx_thrpt,realtime_rx_bytes,realtime_tx_bytes,realtime_time,monthly_rx_bytes,monthly_tx_bytes,data_volume_limit_switch,data_volume_limit_size,data_volume_limit_unit,data_volume_alert_percent,traffic_clear_date';

  static const String _telemetryBatch3 =
      'pm_sensor_mdm,pm_modem_5g,wifi_chip_temp,therm_pa_level,therm_tj_level,model_name,wa_inner_version,cr_version,hardware_version,web_version,imei,imsi,wlan_mac_address,wifi_onoff_state,wifi_access_sta_num,sms_unread_num,night_mode_switch,ant_switch_enable,thermal_control_enable,net_link_detect_enable,user_ip_addr,loginfo';

  @override
  Future<RouterTelemetry> fetchTelemetry({bool allowRelogin = true}) async {
    if (profile.demoMode) {
      final rng = math.Random();
      final dlMbps = _demoDataOn ? 185.0 + rng.nextDouble() * 165.0 : 0.0;
      final ulMbps = _demoDataOn ? 38.0 + rng.nextDouble() * 28.0 : 0.0;
      return RouterTelemetry(
        networkType: _demoNetMode == 'Only_LTE'
            ? 'LTE'
            : (_demoNetMode == 'LTE_AND_5G' ? 'ENDC' : 'SA'),
        provider: '中国电信 5G',
        pppStatus: _demoDataOn ? 'ipv4_ipv6_connected' : 'ppp_disconnected',
        wanIp: _demoDataOn ? '10.168.42.19' : '',
        wanIpv6: _demoDataOn ? '240e:390:6c2:4a10::8b2' : '',
        wanApn: 'ctnet',
        opMode: 'PPP',
        dialMode: 'auto_dial',
        roamingStatus: 'Home',
        netSelect: _demoNetMode,
        netSelectMode: 'auto_select',
        lteRsrp: '${-84 + rng.nextInt(4)}',
        lteRsrq: '-8',
        lteSnr: '${(16.4 + rng.nextDouble() * 3.0).toStringAsFixed(1)}',
        lteRssi: '-58',
        ltePci: '248',
        cellIdHex: '1A4B203',
        wanActiveBand: 'LTE BAND 3',
        wanActiveChannel: '1825',
        ltePcellBand: 'B3',
        ltePcellBw: '20MHz',
        caScells: const [
          CaScellInfo(pci: '248', band: '1', bandwidth: '20', earfcn: '100'),
          CaScellInfo(pci: '312', band: '41', bandwidth: '20', earfcn: '40340'),
        ],
        nr5gRsrp: '${-79 + rng.nextInt(4)}',
        nr5gSinr: '${(21.5 + rng.nextDouble() * 3.5).toStringAsFixed(1)}',
        nr5gPci: '512',
        nr5gBand: 'n78',
        nr5gChannel: '633984',
        nr5gCellIdHex: '3B812410',
        lteBandLockHex: _demoLteMask,
        nr5gNsaBandLock: _demoNrMask,
        nr5gSaBandLock: _demoNrMask,
        dnsMode: _demoDnsMode,
        primaryDns: _demoDnsMode == 'manual' ? _demoDns1 : '',
        secondaryDns: _demoDnsMode == 'manual' ? _demoDns2 : '',
        pdpType: 'IPv4v6',
        rxBps: dlMbps * 1000 * 1000,
        txBps: ulMbps * 1000 * 1000,
        sessionRxBytes: 14820491264,
        sessionTxBytes: 2184912896,
        sessionSeconds: 184220,
        monthlyRxBytes: 84620000000,
        monthlyTxBytes: 11940000000,
        dataLimitEnabled: true,
        dataLimitSize: '500',
        dataLimitUnit: 'data',
        dataAlertPercent: '85',
        trafficClearDate: '1',
        tempMdm: '${43 + rng.nextInt(2)}',
        temp5g: '${46 + rng.nextInt(3)}',
        tempWifi: '41',
        thermPaLevel: '0',
        thermTjLevel: '0',
        modelName: 'MC801A1',
        firmwareVersion: 'BD_FLYMODEMMC801A1V1.0.0B06',
        hardwareVersion: 'MC801A1HW-1.0',
        webVersion: 'WEB_CNCNLMC801A1V1.0.0B06',
        imei: '861924050088123',
        imsi: '460110928412345',
        macAddress: '48:83:C7:A1:80:1A',
        wifiEnabled: _demoWifiOn,
        connectedDevicesCount: 6,
        smsUnreadCount: _demoSms.where((m) => m.isUnread).length,
        nightModeLedEnabled: _demoLedNight,
        antExternalEnabled: _demoAntExt,
        thermalControlEnabled: _demoThermal,
        watchdogEnabled: false,
        smsStorage: SmsStorageInfo(
          localUsed: _demoSms.length,
          localMax: 100,
          simUsed: 0,
          simMax: 50,
          unreadCount: _demoSms.where((m) => m.isUnread).length,
        ),
        loginAudit: const LoginAuditInfo(
          lastLoginTime: '2026-12-23 00:12:40',
          lastLoginIp: '192.168.100.102',
          lastLoginState: '上次登录成功',
          currentClientIp: '192.168.100.102',
        ),
      );
    }

    final results = await Future.wait([
      getCmd(_telemetryBatch1),
      getCmd(_telemetryBatch2),
      getCmd(_telemetryBatch3),
      getCmd('sms_capacity_info', multiData: false).catchError((_) => <String, dynamic>{}),
    ]);
    final d = <String, dynamic>{...results[0], ...results[1], ...results[2]};
    final cap = results[3];

    // Detect silent session expiry (per FIELDS.md)
    if ((d['loginfo'] ?? '').toString().toLowerCase() != 'ok' && allowRelogin) {
      _loggedIn = false;
      final relogin = await login();
      if (relogin.ok) {
        return fetchTelemetry(allowRelogin: false);
      }
    }

    String str(String key) => (d[key] ?? '').toString().trim();
    double dbl(String key) => double.tryParse(str(key)) ?? 0;
    int intVal(String key) => int.tryParse(str(key)) ?? 0;

    // Parse LTE CA scell info (`lte_multi_ca_scell_info`)
    final caRaw = str('lte_multi_ca_scell_info');
    final scells = <CaScellInfo>[];
    if (caRaw.isNotEmpty) {
      for (final chunk in caRaw.split(';')) {
        if (chunk.trim().isEmpty) continue;
        final parts = chunk.split(',');
        if (parts.length >= 6) {
          scells.add(CaScellInfo(
            pci: parts[1],
            band: parts[3],
            earfcn: parts[4],
            bandwidth: parts[5],
          ));
        }
      }
    }

    return RouterTelemetry(
      networkType: str('network_type'),
      provider: str('network_provider_fullname').isNotEmpty
          ? str('network_provider_fullname')
          : str('network_provider'),
      pppStatus: str('ppp_status'),
      wanIp: str('wan_ipaddr'),
      wanIpv6: str('ipv6_wan_ipaddr'),
      wanApn: str('wan_apn'),
      opMode: str('opms_wan_mode'),
      dialMode: str('dial_mode'),
      roamingStatus: str('simcard_roam'),
      netSelect: str('net_select'),
      netSelectMode: str('net_select_mode'),
      lteRsrp: str('lte_rsrp'),
      lteRsrq: str('lte_rsrq'),
      lteSnr: str('lte_snr'),
      lteRssi: str('lte_rssi'),
      ltePci: str('lte_pci'),
      cellIdHex: str('cell_id'),
      wanActiveBand: str('wan_active_band'),
      wanActiveChannel: str('wan_active_channel'),
      ltePcellBand: str('lte_ca_pcell_band'),
      ltePcellBw: str('lte_ca_pcell_bandwidth'),
      lteCaRaw: caRaw,
      caScells: scells,
      nr5gRsrp: str('Z5g_rsrp'),
      nr5gSinr: str('Z5g_SINR'),
      nr5gPci: str('nr5g_pci'),
      nr5gBand: str('nr5g_action_band'),
      nr5gChannel: str('nr5g_action_channel'),
      nr5gCellIdHex: str('nr5g_cell_id'),
      lteBandLockHex: str('lte_band_lock'),
      nr5gNsaBandLock: str('nr5g_nsa_band_lock'),
      nr5gSaBandLock: str('nr5g_sa_band_lock'),
      dnsMode: str('dns_mode').isEmpty ? 'auto' : str('dns_mode'),
      primaryDns: str('prefer_dns_manual'),
      secondaryDns: str('standby_dns_manual'),
      ipv6DnsMode: str('ipv6_dns_mode'),
      ipv6PrimaryDns: str('ipv6_prefer_dns_manual'),
      ipv6SecondaryDns: str('ipv6_standby_dns_manual'),
      pdpType: str('pdp_type').isEmpty ? 'IPv4v6' : str('pdp_type'),
      rxBps: dbl('realtime_rx_thrpt'),
      txBps: dbl('realtime_tx_thrpt'),
      sessionRxBytes: intVal('realtime_rx_bytes'),
      sessionTxBytes: intVal('realtime_tx_bytes'),
      sessionSeconds: intVal('realtime_time'),
      monthlyRxBytes: intVal('monthly_rx_bytes'),
      monthlyTxBytes: intVal('monthly_tx_bytes'),
      dataLimitEnabled: str('data_volume_limit_switch') == '1',
      dataLimitSize: str('data_volume_limit_size'),
      dataLimitUnit: str('data_volume_limit_unit'),
      dataAlertPercent: str('data_volume_alert_percent'),
      trafficClearDate: str('traffic_clear_date'),
      tempMdm: str('pm_sensor_mdm'),
      temp5g: str('pm_modem_5g'),
      tempWifi: str('wifi_chip_temp'),
      thermPaLevel: str('therm_pa_level'),
      thermTjLevel: str('therm_tj_level'),
      modelName: str('model_name').isEmpty ? 'MC801A1' : str('model_name'),
      firmwareVersion: str('wa_inner_version'),
      crVersion: str('cr_version'),
      hardwareVersion: str('hardware_version'),
      webVersion: str('web_version'),
      imei: str('imei'),
      imsi: str('imsi'),
      macAddress: str('wlan_mac_address'),
      wifiEnabled: str('wifi_onoff_state') != '0',
      connectedDevicesCount: intVal('wifi_access_sta_num'),
      smsUnreadCount: intVal('sms_unread_num'),
      nightModeLedEnabled: str('night_mode_switch') == '1',
      antExternalEnabled: str('ant_switch_enable') == '1',
      thermalControlEnabled: str('thermal_control_enable') != '0',
      watchdogEnabled: str('net_link_detect_enable') == '1',
      smsStorage: SmsStorageInfo(
        localUsed: (int.tryParse((cap['sms_nv_rev_total'] ?? '0').toString()) ?? 0) +
            (int.tryParse((cap['sms_nv_send_total'] ?? '0').toString()) ?? 0) +
            (int.tryParse((cap['sms_nv_draftbox_total'] ?? '0').toString()) ?? 0),
        localMax: int.tryParse((cap['sms_nv_total'] ?? '100').toString()) ?? 100,
        simUsed: (int.tryParse((cap['sms_sim_rev_total'] ?? '0').toString()) ?? 0) +
            (int.tryParse((cap['sms_sim_send_total'] ?? '0').toString()) ?? 0) +
            (int.tryParse((cap['sms_sim_draftbox_total'] ?? '0').toString()) ?? 0),
        simMax: int.tryParse((cap['sms_sim_total'] ?? '0').toString()) ?? 0,
        unreadCount: intVal('sms_unread_num'),
      ),
      loginAudit: LoginAuditInfo(
        currentClientIp: str('user_ip_addr'),
      ),
    );
  }

  // ===========================================================================
  // 2. j0sp0r ADVANCED RF / BAND LOCK / CELL LOCK / SAFE DNS ENGINE
  // ===========================================================================

  Future<bool> setMobileData(bool connect) async {
    if (profile.demoMode) {
      _demoDataOn = connect;
      return true;
    }
    final res = await setCmd(connect ? 'CONNECT_NETWORK' : 'DISCONNECT_NETWORK', {});
    return (res['result'] ?? '').toString() == 'success';
  }

  /// Sets network bearer preference (`WL_AND_5G`, `LTE_AND_5G`, `Only_5G`, `WCDMA_AND_LTE`, `Only_LTE`, `Only_WCDMA`).
  Future<bool> setNetworkMode(String mode) async {
    if (profile.demoMode) {
      _demoNetMode = mode;
      return true;
    }
    final res = await setCmd('SET_BEARER_PREFERENCE', {'BearerPreference': mode});
    return (res['result'] ?? '').toString() == 'success';
  }

  /// Locks 4G LTE bands using exact 128-bit BigInt hex bitmask (`BAND_SELECT`).
  /// Pass empty list for AUTO (`0xA3E2AB0908DF`).
  Future<bool> setLteBandLock(List<int> bands) async {
    String maskHex;
    if (bands.isEmpty) {
      maskHex = '0xA3E2AB0908DF';
    } else {
      BigInt mask = BigInt.zero;
      for (final b in bands) {
        if (b >= 1 && b <= 128) {
          mask |= (BigInt.one << (b - 1));
        }
      }
      maskHex = '0x${mask.toRadixString(16)}';
    }
    if (profile.demoMode) {
      _demoLteMask = maskHex;
      return true;
    }
    final res = await setCmd('BAND_SELECT', {
      'is_gw_band': '0',
      'gw_band_mask': '0',
      'is_lte_band': '1',
      'lte_band_mask': maskHex,
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  /// Locks 5G NR bands (`WAN_PERFORM_NR5G_BAND_LOCK` & SA/NSA variant).
  /// Pass empty list for AUTO.
  Future<bool> setNr5gBandLock(List<String> bands, {String? saNsaType}) async {
    const defaultAuto =
        '1,2,3,5,7,8,20,28,38,41,50,51,66,70,71,74,75,76,77,78,79,80,81,82,83,84';
    final mask = bands.isEmpty ? defaultAuto : bands.join(',');
    if (profile.demoMode) {
      _demoNrMask = mask;
      return true;
    }
    if (saNsaType != null && saNsaType.isNotEmpty) {
      final res = await setCmd('WAN_PERFORM_NR5G_SANSA_BAND_LOCK', {
        'nr5g_band_mask': mask,
        'type': saNsaType,
      });
      return (res['result'] ?? '').toString() == 'success';
    }
    final res = await setCmd('WAN_PERFORM_NR5G_BAND_LOCK', {
      'nr5g_band_mask': mask,
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  /// Locks LTE PCI & EARFCN (`LTE_LOCK_CELL_SET`). Pass empty strings to unlock.
  Future<bool> setLteCellLock({required String pci, required String earfcn}) async {
    if (profile.demoMode) return true;
    final res = await setCmd('LTE_LOCK_CELL_SET', {
      'lte_pci_lock': pci.trim(),
      'lte_earfcn_lock': earfcn.trim(),
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  /// Locks 5G NR Cell (`NR5G_LOCK_CELL_SET`). Format: `pci,arfcn,scs,band` or empty to unlock.
  Future<bool> setNr5gCellLock(String cellSpec) async {
    if (profile.demoMode) return true;
    final res = await setCmd('NR5G_LOCK_CELL_SET', {
      'nr5g_cell_lock': cellSpec.trim(),
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  /// Safe j0sp0r DNS Override: reads active APN profile (`pdp_type`, `wan_apn`,
  /// IPv6 parameters, credentials) first so it NEVER downgrades IPv4v6 or breaks APN,
  /// then executes two-step `APN_PROC_EX` (`save` -> `set_default`).
  Future<bool> setCustomDns({
    required bool manual,
    String primaryDns = '',
    String secondaryDns = '',
  }) async {
    if (profile.demoMode) {
      _demoDnsMode = manual && primaryDns.isNotEmpty ? 'manual' : 'auto';
      _demoDns1 = primaryDns;
      _demoDns2 = secondaryDns;
      return true;
    }

    final dnsMode = (manual && primaryDns.trim().isNotEmpty) ? 'manual' : 'auto';
    const apnFields =
        'm_profile_name,profile_name,pdp_type,pdp_type_roaming,wan_apn,ppp_auth_mode,ppp_username,ppp_passwd,ipv6_wan_apn,ipv6_pdp_type,ipv6_ppp_auth_mode,ipv6_ppp_username,ipv6_ppp_passwd,ipv6_dns_mode,ipv6_prefer_dns_manual,ipv6_standby_dns_manual';
    final a = await getCmd(apnFields);
    String s(String k, [String fallback = '']) =>
        (a[k] ?? '').toString().isEmpty ? fallback : a[k].toString();

    final pdpType = s('pdp_type', 'IPv4v6');
    final pdpRoaming = s('pdp_type_roaming', pdpType);
    final profileName = s('m_profile_name', s('profile_name', 'Internet'));

    final saveParams = <String, String>{
      'apn_action': 'save',
      'apn_mode': 'manual',
      'profile_name': profileName,
      'wan_dial': '*99#',
      'apn_select': 'manual',
      'pdp_type': pdpType,
      'pdp_type_roaming': pdpRoaming,
      'pdp_select': 'auto',
      'pdp_addr': '',
      'index': '1',
    };

    if (pdpType != 'IPv6') {
      saveParams.addAll({
        'wan_apn': s('wan_apn'),
        'ppp_auth_mode': s('ppp_auth_mode', 'none'),
        'ppp_username': s('ppp_username'),
        'ppp_passwd': s('ppp_passwd'),
        'dns_mode': dnsMode,
        'prefer_dns_manual': dnsMode == 'manual' ? primaryDns.trim() : '',
        'standby_dns_manual': dnsMode == 'manual' ? secondaryDns.trim() : '',
      });
    }
    if (pdpType != 'IP') {
      saveParams.addAll({
        'ipv6_wan_apn': s('ipv6_wan_apn', s('wan_apn')),
        'ipv6_ppp_auth_mode': s('ipv6_ppp_auth_mode', 'none'),
        'ipv6_ppp_username': s('ipv6_ppp_username'),
        'ipv6_ppp_passwd': s('ipv6_ppp_passwd'),
        'ipv6_dns_mode': s('ipv6_dns_mode', 'auto'),
        'ipv6_prefer_dns_manual': s('ipv6_prefer_dns_manual'),
        'ipv6_standby_dns_manual': s('ipv6_standby_dns_manual'),
      });
    }

    await setCmd('APN_PROC_EX', saveParams);
    final res2 = await setCmd('APN_PROC_EX', {
      'apn_mode': 'manual',
      'apn_action': 'set_default',
      'set_default_flag': '1',
      'pdp_type': pdpType,
      'pdp_type_roaming': pdpRoaming,
      'index': '1',
    });
    return (res2['result'] ?? '').toString() == 'success';
  }

  Future<bool> saveApnProfile({
    required String profileName,
    required String apn,
    required String pdpType,
    required String authMode,
    String username = '',
    String password = '',
  }) async {
    if (profile.demoMode) return true;
    await setCmd('APN_PROC_EX', {
      'apn_action': 'save',
      'apn_mode': 'manual',
      'profile_name': profileName,
      'wan_dial': '*99#',
      'apn_select': 'manual',
      'pdp_type': pdpType,
      'pdp_type_roaming': pdpType,
      'pdp_select': 'auto',
      'pdp_addr': '',
      'wan_apn': apn,
      'ipv6_wan_apn': apn,
      'ppp_auth_mode': authMode,
      'ppp_username': username,
      'ppp_passwd': password,
      'dns_mode': 'auto',
      'index': '1',
    });
    final res = await setCmd('APN_PROC_EX', {
      'apn_mode': 'manual',
      'apn_action': 'set_default',
      'set_default_flag': '1',
      'pdp_type': pdpType,
      'pdp_type_roaming': pdpType,
      'index': '1',
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  /// Signal Positioning Detector (`SIGNAL_QUALITY_DETECT_START`).
  Future<({int progress, String quality})> runSignalPositionDetect() async {
    if (profile.demoMode) {
      return (progress: 100, quality: '5G SA 极佳位置 (94/100 · RSRP -78 dBm · SINR 23 dB)');
    }
    await setCmd('SIGNAL_QUALITY_DETECT_START', {});
    await Future.delayed(const Duration(seconds: 2));
    final data = await getCmd('signal_detect_progress,signal_detect_quality');
    return (
      progress: int.tryParse((data['signal_detect_progress'] ?? '100').toString()) ?? 100,
      quality: (data['signal_detect_quality'] ?? '检测完成').toString(),
    );
  }

  Future<bool> setExternalAntenna(bool external) async {
    if (profile.demoMode) {
      _demoAntExt = external;
      return true;
    }
    final res = await setCmd('WAN_ANT_SWITCH_SET', {
      'ant_switch_enable': external ? '1' : '0',
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> setThermalControl(bool enable, {bool ledAlert = true}) async {
    if (profile.demoMode) {
      _demoThermal = enable;
      return true;
    }
    final res = await setCmd('SET_THERMAL_CONTROL', {
      'thermal_control_enable': enable ? '1' : '0',
      'thermal_led_enable': ledAlert ? '1' : '0',
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> setWatchdog({
    required bool enable,
    String detectUrl = '223.5.5.5',
    String pingTimes = '3',
    String timeGap = '60',
    String timeout = '5',
    bool rebootOnFail = true,
  }) async {
    if (profile.demoMode) return true;
    final params = <String, String>{
      'notCallback': 'true',
      'net_link_detect_enable': enable ? '1' : '0',
    };
    if (enable) {
      params.addAll({
        'net_link_detect_url': detectUrl,
        'net_link_detect_ping_times': pingTimes,
        'net_link_detect_time_gap': timeGap,
        'net_link_detect_timeout': timeout,
        'watch_dog_reboot_enable': rebootOnFail ? '1' : '0',
      });
    }
    final res = await setCmd('WATCH_DOG_SWITCH', params);
    return (res['result'] ?? '').toString() == 'success';
  }

  // ===========================================================================
  // 3. SMS & PHONEBOOK (Full MC801A1 parity + zte-sms-bridge replacement)
  // ===========================================================================

  Future<List<SmsMessageItem>> fetchSmsMessages({
    int memStore = 1, // 1=Device, 0=SIM
    int tags = 10, // 10=All, 12=Inbox, 2=Sent, 11=Draft
    int count = 50,
  }) async {
    if (profile.demoMode) {
      return List<SmsMessageItem>.from(_demoSms);
    }
    final data = await getCmd(
      'sms_data_total',
      multiData: false,
      extraParams: {
        'page': '0',
        'data_per_page': '$count',
        'mem_store': '$memStore',
        'tags': '$tags',
        'order_by': 'order by id desc',
      },
    );
    final rawList = data['messages'];
    if (rawList is! List) return [];
    return rawList.map<SmsMessageItem>((m) {
      final map = m as Map<String, dynamic>;
      return SmsMessageItem(
        id: (map['id'] ?? '').toString(),
        number: (map['number'] ?? '').toString(),
        content: decodeUcs2((map['content'] ?? '').toString()),
        date: (map['date'] ?? '').toString(),
        tag: (map['tag'] ?? '0').toString(),
        memStore: memStore,
      );
    }).toList();
  }

  Future<bool> sendSms({required String number, required String body}) async {
    if (profile.demoMode) {
      _demoSms.insert(
        0,
        SmsMessageItem(
          id: '${105 + _demoSms.length}',
          number: number,
          content: body,
          date: currentZteSmsTime().replaceAll(';', ','),
          tag: '2',
        ),
      );
      return true;
    }
    final res = await setCmd('SEND_SMS', {
      'notCallback': 'true',
      'Number': number.trim(),
      'sms_time': currentZteSmsTime(),
      'MessageBody': encodeUcs2(body),
      'ID': '-1',
      'encode_type': detectSmsEncodeType(body),
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> markSmsRead(List<String> ids) async {
    if (ids.isEmpty) return true;
    if (profile.demoMode) {
      for (int i = 0; i < _demoSms.length; i++) {
        if (ids.contains(_demoSms[i].id) && _demoSms[i].tag == '1') {
          _demoSms[i] = SmsMessageItem(
            id: _demoSms[i].id,
            number: _demoSms[i].number,
            content: _demoSms[i].content,
            date: _demoSms[i].date,
            tag: '0',
          );
        }
      }
      return true;
    }
    final res = await setCmd('SET_MSG_READ', {
      'msg_id': '${ids.join(';')};',
      'tag': '0',
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  @override
  Future<bool> deleteSms(List<String> ids) async {
    if (ids.isEmpty) return true;
    if (profile.demoMode) {
      _demoSms.removeWhere((m) => ids.contains(m.id));
      return true;
    }
    final res = await setCmd('DELETE_SMS', {
      'notCallback': 'true',
      'msg_id': '${ids.join(';')};',
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  @override
  Future<bool> deleteAllSms({int memStore = 1}) async {
    if (profile.demoMode) {
      _demoSms.clear();
      return true;
    }
    final res = await setCmd('ALL_DELETE_SMS', {
      'notCallback': 'true',
      'which_cgi': memStore == 0 ? 'sim' : 'nv',
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<List<PhonebookContact>> fetchPhonebook() async {
    if (profile.demoMode) {
      return const [
        PhonebookContact(index: '1', name: '电信客服', mobile: '10001', group: 'common'),
        PhonebookContact(index: '2', name: '家庭网关值守', mobile: '13800138000', group: 'family'),
      ];
    }
    final data = await getCmd(
      'pbm_data_total',
      multiData: false,
      extraParams: {
        'page': '0',
        'data_per_page': '100',
        'mem_store': '2',
        'tags': '10',
        'orderBy': 'name',
        'isAsc': 'true',
      },
    );
    final list = data['pbm_data'];
    if (list is! List) return [];
    return list.map<PhonebookContact>((c) {
      final m = c as Map<String, dynamic>;
      return PhonebookContact(
        index: (m['pbm_id'] ?? '').toString(),
        name: decodeUcs2((m['pbm_name'] ?? '').toString()),
        mobile: (m['pbm_number'] ?? '').toString(),
        homePhone: (m['pbm_home_num'] ?? '').toString(),
        officePhone: (m['pbm_office_num'] ?? '').toString(),
        email: decodeUcs2((m['pbm_email'] ?? '').toString()),
        group: (m['pbm_group'] ?? 'common').toString(),
        location: int.tryParse((m['pbm_location'] ?? '1').toString()) ?? 1,
      );
    }).toList();
  }

  Future<bool> saveContact({required String name, required String mobile, String group = 'common'}) async {
    if (profile.demoMode) return true;
    final res = await setCmd('PBM_CONTACT_ADD', {
      'notCallback': 'true',
      'location': '1',
      'name': encodeUcs2(name),
      'mobilephone_num': mobile.trim(),
      'add_index_pc': '-1',
      'homephone_num': '',
      'officephone_num': '',
      'email': '',
      'groupchoose': group,
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  // ===========================================================================
  // 4. WI-FI 6, GUEST WI-FI, WPS & CONNECTED DEVICES
  // ===========================================================================

  Future<({WifiAccessPointConfig wifi24, WifiAccessPointConfig wifi5, WifiAccessPointConfig guest, bool bandSteering})>
      fetchWifiConfigs() async {
    if (profile.demoMode) {
      return (
        wifi24: WifiAccessPointConfig(
          chipIndex: 0,
          apIndex: 0,
          enabled: _demoWifiOn,
          ssid: 'ZTE-MC801A1-2.4G',
          password: '********',
          channel: '6',
          bandwidth: '40',
        ),
        wifi5: WifiAccessPointConfig(
          chipIndex: 1,
          apIndex: 0,
          enabled: _demoWifiOn,
          ssid: 'ZTE-MC801A1-5G',
          password: '********',
          channel: '149',
          bandwidth: '80',
        ),
        guest: const WifiAccessPointConfig(
          chipIndex: 0,
          apIndex: 1,
          enabled: false,
          ssid: 'ZTE-Guest-WiFi',
          password: '',
          authMode: 'OPEN',
          guestActiveTime: '4',
        ),
        bandSteering: false,
      );
    }
    final d = await getCmd(
      'wifi_chip1_ssid1_ssid,wifi_chip1_ssid1_auth_mode,wifi_chip1_ssid1_max_access_num,wifi_chip2_ssid1_ssid,wifi_chip2_ssid1_auth_mode,wifi_chip2_ssid1_max_access_num,wifi_onoff_state,guest_switch,m_SSID2,Channel,m_Channel,wifi_lbd_enable',
    );
    String s(String k, [String fb = '']) => (d[k] ?? '').toString().isEmpty ? fb : d[k].toString();
    return (
      wifi24: WifiAccessPointConfig(
        chipIndex: 0,
        apIndex: 0,
        enabled: s('wifi_onoff_state', '1') != '0',
        ssid: s('wifi_chip1_ssid1_ssid', 'MC801A1_2.4G'),
        authMode: s('wifi_chip1_ssid1_auth_mode', 'WPAPSKWPA2PSK'),
        maxStations: int.tryParse(s('wifi_chip1_ssid1_max_access_num', '22')) ?? 22,
        channel: s('Channel', '0'),
      ),
      wifi5: WifiAccessPointConfig(
        chipIndex: 1,
        apIndex: 0,
        enabled: s('wifi_onoff_state', '1') != '0',
        ssid: s('wifi_chip2_ssid1_ssid', 'MC801A1_5G'),
        authMode: s('wifi_chip2_ssid1_auth_mode', 'WPAPSKWPA2PSK'),
        maxStations: int.tryParse(s('wifi_chip2_ssid1_max_access_num', '22')) ?? 22,
        channel: s('m_Channel', '0'),
      ),
      guest: WifiAccessPointConfig(
        chipIndex: 0,
        apIndex: 1,
        enabled: s('guest_switch') == '1',
        ssid: s('m_SSID2', 'MC801A1_Guest'),
      ),
      bandSteering: s('wifi_lbd_enable') == '1',
    );
  }

  Future<bool> setWifiMasterSwitch(bool enabled, {bool bandSteering = false}) async {
    if (profile.demoMode) {
      _demoWifiOn = enabled;
      return true;
    }
    final params = <String, String>{
      'SwitchOption': enabled ? '1' : '0',
      if (enabled) 'wifi_lbd_enable': bandSteering ? '1' : '0',
    };
    final res = await setCmd('switchWiFiModule', params);
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> saveWifiAp(WifiAccessPointConfig cfg) async {
    if (profile.demoMode) return true;
    final params = <String, String>{
      'ChipIndex': '${cfg.chipIndex}',
      'AccessPointIndex': '${cfg.apIndex}',
      'AccessPointSwitchStatus': cfg.enabled ? '1' : '0',
      'SSID': cfg.ssid,
      'AuthMode': cfg.authMode,
      'ApBroadcastDisabled': cfg.broadcastHidden ? '1' : '0',
      'ApIsolate': cfg.apIsolate ? '1' : '0',
      'ApMaxStationNumber': '${cfg.maxStations}',
      'QrImageShow': '1',
      if (cfg.password.isNotEmpty && cfg.authMode != 'OPEN') ...{
        'EncrypType': 'CCMP',
        'Password': base64Encode(utf8.encode(cfg.password)),
      },
      if (cfg.chipIndex == 0 && cfg.apIndex == 1)
        'GuestSSIDActiveTime': cfg.guestActiveTime,
    };
    final res = await setCmd('setAccessPointInfo', params);
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> startWps({int chipIndex = 1}) async {
    if (profile.demoMode) return true;
    final res = await setCmd('startWps', {
      'ChipIndex': '$chipIndex',
      'ActiveWpsAccessPointIndex': '0',
      'WpsMode': 'PBC',
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  /// Fixed ZTE MC801A1 connected devices loader:
  /// `station_list` and `lan_station_list` return JSON arrays ONLY when queried
  /// individually WITHOUT `multi_data=1` (verified from firmware `js/service.js`).
  @override
  Future<List<ConnectedDevice>> fetchConnectedDevices() async {
    if (profile.demoMode) {
      return const [
        ConnectedDevice(mac: 'A4:83:E7:21:9B:04', ip: '192.168.100.102', hostname: 'iPhone 16 Pro', interfaceType: '5GHz Wi-Fi 6'),
        ConnectedDevice(mac: '3C:22:FB:88:14:D2', ip: '192.168.100.105', hostname: 'MacBook Pro', interfaceType: '5GHz Wi-Fi 6'),
        ConnectedDevice(mac: 'D8:BB:C1:4A:77:09', ip: '192.168.100.108', hostname: 'Windows-Workstation', interfaceType: 'LAN 2.5G'),
        ConnectedDevice(mac: '74:4D:28:11:CC:51', ip: '192.168.100.112', hostname: 'HomeLab-NAS', interfaceType: 'LAN 1G', addressSource: 'Static'),
        ConnectedDevice(mac: 'F0:18:98:6E:22:A8', ip: '192.168.100.118', hostname: 'iPad mini 8', interfaceType: '5GHz Wi-Fi 6'),
        ConnectedDevice(mac: '50:EC:50:99:3B:10', ip: '192.168.100.125', hostname: 'Mi-SmartHome', interfaceType: '2.4GHz'),
      ];
    }

    final results = await Future.wait([
      getCmd('station_list', multiData: false).catchError((_) => <String, dynamic>{}),
      getCmd('lan_station_list', multiData: false).catchError((_) => <String, dynamic>{}),
    ]);

    final devices = <ConnectedDevice>[];
    final seenMac = <String>{};

    void parseList(dynamic raw, String defaultIface) {
      if (raw is! List) return;
      for (final item in raw) {
        if (item is! Map) continue;
        final mac = (item['mac_addr'] ?? item['mac'] ?? '').toString().toUpperCase();
        if (mac.isEmpty || seenMac.contains(mac)) continue;
        seenMac.add(mac);
        final ssidIdx = (item['ssid_index'] ?? '').toString();
        String iface = defaultIface;
        if (defaultIface == 'Wi-Fi') {
          if (ssidIdx == '0') iface = '2.4GHz Wi-Fi';
          if (ssidIdx == '1') iface = '5GHz Wi-Fi';
          if (ssidIdx == '2') iface = '访客 Wi-Fi';
        }
        final host = (item['hostname'] ?? item['host_name'] ?? '').toString().trim();
        devices.add(ConnectedDevice(
          mac: mac,
          ip: (item['ip_addr'] ?? item['ip'] ?? '').toString(),
          hostname: host.isEmpty ? '未知设备' : host,
          interfaceType: iface,
          isOnline: true,
          addressSource: 'DHCP',
        ));
      }
    }

    parseList(results[0]['station_list'], 'Wi-Fi');
    parseList(results[1]['lan_station_list'] ?? results[1]['station_list'], 'LAN 有线');
    return devices;
  }

  @override
  Future<List<DhcpStaticLease>> fetchStaticDhcpLeases() async {
    if (profile.demoMode) return List<DhcpStaticLease>.from(_demoStaticLeases);
    final d = await getCmd('current_static_addr_list', multiData: false)
        .catchError((_) => <String, dynamic>{});
    final raw = d['current_static_addr_list'];
    if (raw is! List) return [];
    final list = <DhcpStaticLease>[];
    for (int i = 0; i < raw.length; i++) {
      final m = raw[i];
      if (m is! Map) continue;
      final mac = (m['mac'] ?? '').toString().toUpperCase();
      final ip = (m['ip'] ?? '').toString();
      if (mac.isEmpty || ip.isEmpty) continue;
      list.add(DhcpStaticLease(
        id: '$i',
        hostname: (m['hostname'] ?? mac).toString(),
        mac: mac,
        ip: ip,
      ));
    }
    return list;
  }

  @override
  Future<bool> saveStaticDhcpLease({
    required String mac,
    required String ip,
    required String hostname,
  }) async {
    final normMac = mac.trim().toUpperCase();
    final normIp = ip.trim();
    if (profile.demoMode) {
      _demoStaticLeases.removeWhere((l) => l.mac == normMac);
      _demoStaticLeases.add(DhcpStaticLease(
        id: '${_demoStaticLeases.length}',
        hostname: hostname.isEmpty ? normMac : hostname,
        mac: normMac,
        ip: normIp,
      ));
      return true;
    }
    final res = await setCmd('DHCP_RESERVATION_TO_STATIC', {
      'action': 'add',
      'mac_addr': normMac,
      'ip_addr': normIp,
      'host_name': hostname.trim().isEmpty ? 'Device' : hostname.trim(),
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  @override
  Future<bool> deleteStaticDhcpLease(DhcpStaticLease lease) async {
    if (profile.demoMode) {
      _demoStaticLeases.removeWhere((l) => l.mac == lease.mac);
      return true;
    }
    final res = await setCmd('DHCP_RESERVATION_TO_STATIC', {
      'action': 'del',
      'mac_addr': lease.mac,
      'ip_addr': lease.ip,
      'host_name': lease.hostname,
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> renameDevice({required String mac, required String hostname}) async {
    if (profile.demoMode) return true;
    final res = await setCmd('EDIT_HOSTNAME', {
      'mac': mac,
      'hostname': hostname.trim(),
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> blockDeviceMac(String mac, String hostname) async {
    if (profile.demoMode) return true;
    final res = await setCmd('setDeviceAccessControlList', {
      'AclMode': '2',
      'BlackMacList': mac,
      'BlackNameList': hostname,
      'WhiteMacList': '',
      'WhiteNameList': '',
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  // ===========================================================================
  // 5. ROUTER, DHCP, FIREWALL, VPN, TRAFFIC & SYSTEM MANAGEMENT
  // ===========================================================================

  Future<LanConfig> fetchLanConfig() async {
    if (profile.demoMode) return const LanConfig();
    final d = await getCmd('lan_ipaddr,lan_netmask,dhcpEnabled,dhcpStart,dhcpEnd,dhcpLease_hour,mtu,tcp_mss');
    String s(String k, String fb) => (d[k] ?? '').toString().isEmpty ? fb : d[k].toString();
    return LanConfig(
      ipAddress: s('lan_ipaddr', '192.168.100.1'),
      subnetMask: s('lan_netmask', '255.255.255.0'),
      dhcpEnabled: s('dhcpEnabled', '1') == '1',
      dhcpStart: s('dhcpStart', '192.168.100.100'),
      dhcpEnd: s('dhcpEnd', '192.168.100.200'),
      dhcpLeaseHours: s('dhcpLease_hour', '24'),
      mtu: s('mtu', '1500'),
      tcpMss: s('tcp_mss', '1460'),
    );
  }

  Future<bool> saveLanConfig(LanConfig cfg) async {
    if (profile.demoMode) return true;
    final res = await setCmd('DHCP_SETTING', {
      'lanIp': cfg.ipAddress,
      'lanNetmask': cfg.subnetMask,
      'lanDhcpType': cfg.dhcpEnabled ? 'SERVER' : 'DISABLE',
      'dhcpStart': cfg.dhcpStart,
      'dhcpEnd': cfg.dhcpEnd,
      'dhcpLease': cfg.dhcpLeaseHours,
    });
    await setCmd('SET_DEVICE_MTU', {'mtu': cfg.mtu, 'tcp_mss': cfg.tcpMss});
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<FirewallState> fetchFirewallState() async {
    if (profile.demoMode) {
      return const FirewallState(
        portForwardEnabled: true,
        portForwardRules: [
          PortForwardRule(index: 0, ipAddress: '192.168.100.112', portStart: '51820', portEnd: '51820', protocol: 'UDP', comment: 'WireGuard'),
        ],
        dmzEnabled: false,
        dmzIp: '192.168.100.112',
        upnpEnabled: true,
        natSymmetric: false,
        remoteMgmtEnabled: false,
        wanPingBlocked: true,
      );
    }
    final d = await getCmd(
      'PortForwardEnable,PortForwardRules_0,PortForwardRules_1,PortForwardRules_2,PortForwardRules_3,PortForwardRules_4,DMZEnable,DMZIPAddress,upnpEnabled,nat_mode,RemoteManagement,WANPingFilter',
    );
    final rules = <PortForwardRule>[];
    for (int i = 0; i < 5; i++) {
      final raw = (d['PortForwardRules_$i'] ?? '').toString();
      if (raw.isNotEmpty) {
        final parts = raw.split(',');
        if (parts.length >= 5) {
          rules.add(PortForwardRule(
            index: i,
            ipAddress: parts[0],
            portStart: parts[1],
            portEnd: parts[2],
            protocol: parts[3],
            comment: parts[4],
          ));
        }
      }
    }
    return FirewallState(
      portForwardEnabled: (d['PortForwardEnable'] ?? '') == '1',
      portForwardRules: rules,
      dmzEnabled: (d['DMZEnable'] ?? '') == '1',
      dmzIp: (d['DMZIPAddress'] ?? '').toString(),
      upnpEnabled: (d['upnpEnabled'] ?? '') == '1',
      natSymmetric: (d['nat_mode'] ?? '') == '0',
      remoteMgmtEnabled: (d['RemoteManagement'] ?? '') == '1',
      wanPingBlocked: (d['WANPingFilter'] ?? '') == '1',
    );
  }

  Future<bool> setDmz(bool enable, String ip) async {
    if (profile.demoMode) return true;
    final res = await setCmd('DMZ_SETTING', {
      'DMZEnabled': enable ? '1' : '0',
      'DMZIPAddress': ip.trim(),
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> setUpnp(bool enable) async {
    if (profile.demoMode) return true;
    final res = await setCmd('UPNP_SETTING', {
      'upnp_setting_option': enable ? '1' : '0',
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> setNatMode(bool symmetric) async {
    if (profile.demoMode) return true;
    final res = await setCmd('NAT_SETTING', {
      'nat_mode': symmetric ? '0' : '',
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> addPortForward(PortForwardRule rule) async {
    if (profile.demoMode) return true;
    await setCmd('VIRTUAL_SERVER', {'PortForwardEnable': '1'});
    final res = await setCmd('FW_FORWARD_ADD', {
      'ipAddress': rule.ipAddress,
      'portStart': rule.portStart,
      'portEnd': rule.portEnd,
      'protocol': rule.protocol,
      'comment': rule.comment,
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> setOperationMode(String opMode) async {
    if (profile.demoMode) return true;
    final res = await setCmd('OPERATION_MODE', {
      'opms_wan_mode': opMode,
      'opms_wan_auto_mode': opMode,
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> saveVpnConfig(VpnConfig cfg) async {
    if (profile.demoMode) return true;
    final res = await setCmd('VPN_CLIENT_SET', {
      'vpn_type': cfg.vpnType,
      'vpn_server_ip': cfg.serverIp,
      'vpn_account': cfg.account,
      'vpn_passwd': cfg.password,
      'vpn_auto_start': cfg.autoStart ? '1' : '0',
      if (cfg.vpnType == 'L2TP') 'vpn_l2tp_passwd': cfg.l2tpSecret,
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> setTrafficLimit({
    required bool enabled,
    required String limitGb,
    required String alertPercent,
    required String clearDate,
  }) async {
    if (profile.demoMode) return true;
    final res = await setCmd('DATA_LIMIT_SETTING', {
      'data_volume_limit_switch': enabled ? '1' : '0',
      if (enabled) ...{
        'data_volume_limit_unit': 'data',
        'data_volume_limit_size': '${limitGb}_1024',
        'data_volume_alert_percent': alertPercent,
      },
      'wan_auto_clear_flow_data_switch': '1',
      'traffic_clear_date': clearDate,
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> resetTrafficCounter() async {
    if (profile.demoMode) return true;
    final res = await setCmd('RESET_DATA_COUNTER', {});
    return (res['result'] ?? '').toString() == 'success';
  }

  /// Calibrates monthly used traffic on MC801A1 (`FLOW_CALIBRATION_MANUAL`).
  Future<bool> calibrateMonthlyTraffic(double usedGb) async {
    if (profile.demoMode) return true;
    final usedMb = (usedGb * 1024).round();
    final res = await setCmd('FLOW_CALIBRATION_MANUAL', {
      'calibration_way': 'data',
      'data_used': '$usedMb',
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> setNightModeLed(bool enable, {String start = '22:00', String end = '07:00'}) async {
    if (profile.demoMode) {
      _demoLedNight = enable;
      return true;
    }
    final res = await setCmd('SET_DEVICE_LED', {
      'night_mode_switch': enable ? '1' : '0',
      if (enable) ...{
        'night_mode_start_time': start,
        'night_mode_end_time': end,
        'night_mode_close_all_led': '1',
      },
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<String> sendUssd(String code) async {
    if (profile.demoMode) {
      return 'USSD 响应 ($code): 当前套餐状态正常，余额 ¥128.50，5G SA 服务已开通。';
    }
    await setCmd('USSD_PROCESS', {
      'notCallback': 'true',
      'USSD_operator': 'ussd_send',
      'USSD_send_number': code.trim(),
    });
    await Future.delayed(const Duration(seconds: 2));
    final d = await getCmd('ussd_data_info');
    return decodeUcs2((d['ussd_data_info'] ?? '无返回内容').toString());
  }

  Future<bool> changeAdminPassword(String oldPwd, String newPwd) async {
    if (profile.demoMode) return true;
    final res = await setCmd('CHANGE_PASSWORD', {
      'oldPassword': sha256Upper(oldPwd),
      'newPassword': sha256Upper(newPwd),
    });
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> rebootRouter() async {
    if (profile.demoMode) return true;
    final res = await setCmd('REBOOT_DEVICE', {});
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> shutdownRouter() async {
    if (profile.demoMode) return true;
    final res = await setCmd('SHUTDOWN_DEVICE', {});
    return (res['result'] ?? '').toString() == 'success';
  }

  Future<bool> factoryReset() async {
    if (profile.demoMode) return true;
    final res = await setCmd('RESTORE_FACTORY_SETTINGS', {});
    return (res['result'] ?? '').toString() == 'success';
  }
}
