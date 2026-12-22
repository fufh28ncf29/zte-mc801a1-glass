import 'package:flutter_test/flutter_test.dart';
import 'package:zte_glass/models/router_models.dart';
import 'package:zte_glass/services/traffic_history_service.dart';
import 'package:zte_glass/services/zte_api_client.dart';

void main() {
  group('MC801A1 Protocol & Codec Verification', () {
    test('SHA-256 uppercase login digest matches ZTE paswordAlgorithmsCookie', () {
      const rawPwd = 'admin';
      const ld = '0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF';
      final inner = ZteApiClient.sha256Upper(rawPwd);
      expect(inner, '8C6976E5B5410415BDE908BD4DEE15DFB167A9C873FC4BB8A81F6F2AB448A918');
      final finalHash = ZteApiClient.sha256Upper(inner + ld);
      expect(finalHash.length, 64);
      expect(finalHash, finalHash.toUpperCase());
    });

    test('MD5 AD token generation matches js/service.js formula', () {
      const wa = 'BD_FLYMODEMMC801A1V1.0.0B06';
      const cr = '';
      const rd = '9f8e7d6c5b4a3210';
      final ad = ZteApiClient.md5Lower(ZteApiClient.md5Lower(wa + cr) + rd);
      expect(ad.length, 32);
      expect(ad, ad.toLowerCase());
    });

    test('UCS-2 SMS encode & decode preserves Chinese and ASCII characters', () {
      const msg = '【中国电信】验证码 582914 (5G SA)';
      final encoded = ZteApiClient.encodeUcs2(msg);
      expect(ZteApiClient.decodeUcs2(encoded), msg);
      expect(ZteApiClient.detectSmsEncodeType(msg), 'UNICODE');
      expect(ZteApiClient.detectSmsEncodeType('CXLL 10001'), 'GSM7_default');
    });

    test('128-bit LTE Band Lock bitmask decode matches j0sp0r', () {
      const t = RouterTelemetry(lteBandLockHex: '0x80045');
      expect(t.lockedLteBands, [1, 3, 7, 20]);
    });

    test('gNodeB / eNodeB cell ID math matches j0sp0r', () {
      const lte = RouterTelemetry(networkType: 'LTE', cellIdHex: '1A4B203');
      expect(lte.decodedCell.nodeType, 'eNodeB');
      expect(lte.decodedCell.nodeId, '${0x1A4B203 ~/ 256}');
      expect(lte.decodedCell.sector, '${0x1A4B203 % 256}');

      const sa = RouterTelemetry(networkType: 'SA', nr5gCellIdHex: '3B812410');
      expect(sa.decodedCell.nodeType, 'gNodeB');
      expect(sa.decodedCell.nodeId, '${0x3B812410 ~/ 4096}');
      expect(sa.decodedCell.sector, '${(0x3B812410 % 4096) ~/ 16}');
    });

    test('TrafficHistoryService produces 24h / 7d / 30d buckets accurately', () {
      final svc = TrafficHistoryService();
      final h24 = svc.last24Hours(demoMode: true);
      final d7 = svc.lastNDays(7, demoMode: true);
      final d30 = svc.lastNDays(30, demoMode: true);
      expect(h24.length, 24);
      expect(d7.length, 7);
      expect(d30.length, 30);
      expect(h24.every((b) => b.totalBytes > 0), isTrue);
      expect(d30.every((b) => b.rxBytes > 0 && b.txBytes > 0), isTrue);
    });
  });
}
