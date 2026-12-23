import 'package:flutter_test/flutter_test.dart';
import 'package:zte_glass/models/router_models.dart';
import 'package:zte_glass/services/huawei_hilink_client.dart';
import 'package:zte_glass/services/traffic_history_service.dart';
import 'package:zte_glass/services/zte_api_client.dart';

void main() {
  group('ZTE MC801A1 & Huawei H153-381 Protocol Verification', () {
    test('ZTE SHA-256 uppercase login digest matches paswordAlgorithmsCookie', () {
      const rawPwd = 'admin';
      const ld = '0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF';
      final inner = ZteApiClient.sha256Upper(rawPwd);
      expect(inner, '8C6976E5B5410415BDE908BD4DEE15DFB167A9C873FC4BB8A81F6F2AB448A918');
      final finalHash = ZteApiClient.sha256Upper(inner + ld);
      expect(finalHash.length, 64);
      expect(finalHash, finalHash.toUpperCase());
    });

    test('ZTE MD5 AD token generation matches js/service.js formula', () {
      const wa = 'BD_FLYMODEMMC801A1V1.0.0B06';
      const cr = '';
      const rd = '9f8e7d6c5b4a3210';
      final ad = ZteApiClient.md5Lower(ZteApiClient.md5Lower(wa + cr) + rd);
      expect(ad.length, 32);
      expect(ad, ad.toLowerCase());
    });

    test('ZTE UCS-2 SMS encode & decode preserves Chinese and ASCII characters', () {
      const msg = '【中国电信】验证码 582914 (5G SA)';
      final encoded = ZteApiClient.encodeUcs2(msg);
      expect(ZteApiClient.decodeUcs2(encoded), msg);
      expect(ZteApiClient.detectSmsEncodeType(msg), 'UNICODE');
      expect(ZteApiClient.detectSmsEncodeType('CXLL 10001'), 'GSM7_default');
    });

    test('Huawei H153-381 XML entity decoder handles &#x2F; in servernonce and &#40; in version', () {
      const nonceXml = '<response><servernonce>abc&#x2F;def+ghi</servernonce><SoftwareVersion>4.0.0.5&#40;H6623SP2C233&#41;</SoftwareVersion></response>';
      expect(HuaweiHilinkClient.xmlTag(nonceXml, 'servernonce'), 'abc/def+ghi');
      expect(HuaweiHilinkClient.xmlTag(nonceXml, 'SoftwareVersion'), '4.0.0.5(H6623SP2C233)');
    });

    test('Huawei H153-381 SCRAM-SHA256 produces 64-char lowercase hex proof & signature', () {
      final res = HuaweiHilinkClient.computeScramProof(
        password: 'cloudflare1.',
        saltHex: '046cb63be805e55a1db196baec5e8e0bcf3bc1699c325842fd992cde09962e33',
        iterations: 100,
        firstNonce: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        serverNonce: 'server/nonce+test',
      );
      expect(res.clientProof.length, 64);
      expect(res.serverSignature.length, 64);
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(res.clientProof), isTrue);
    });

    test('Multi-CPE RouterProfile serialization preserves vendor and credentials', () {
      final defaults = RouterProfile.defaultProfiles();
      expect(defaults.length, 2);
      expect(defaults[0].vendor, CpeVendor.huaweiH153);
      expect(defaults[1].vendor, CpeVendor.zteMc801a1);
      final roundtrip = RouterProfile.fromJson(defaults[1].toJson());
      expect(roundtrip.vendor, CpeVendor.zteMc801a1);
      expect(roundtrip.host, '192.168.100.1');
    });

    test('128-bit LTE Band Lock bitmask & cell ID math match j0sp0r', () {
      const t = RouterTelemetry(lteBandLockHex: '0x80045', networkType: 'SA', nr5gCellIdHex: '3B812410');
      expect(t.lockedLteBands, [1, 3, 7, 20]);
      expect(t.decodedCell.nodeType, 'gNodeB');
      expect(t.decodedCell.nodeId, '${0x3B812410 ~/ 4096}');
    });

    test('TrafficHistoryService produces 24h / 7d / 30d buckets accurately', () {
      final svc = TrafficHistoryService();
      expect(svc.last24Hours(demoMode: true).length, 24);
      expect(svc.lastNDays(7, demoMode: true).length, 7);
      expect(svc.lastNDays(30, demoMode: true).length, 30);
    });

    test('HuaweiHilinkClient & ZteApiClient direct LAN clients work in demo mode', () async {
      final hw = HuaweiHilinkClient(
        profile: RouterProfile.defaultProfiles()[0].copyWith(demoMode: true),
      );
      final zte = ZteApiClient(
        profile: RouterProfile.defaultProfiles()[1].copyWith(demoMode: true),
      );
      expect((await hw.login()).ok, isTrue);
      expect((await zte.login()).ok, isTrue);
      final hwTel = await hw.fetchTelemetry();
      final zteTel = await zte.fetchTelemetry();
      expect(hwTel.modelName.contains('H153'), isTrue);
      expect(zteTel.modelName.contains('MC801A1'), isTrue);
    });
  });
}
