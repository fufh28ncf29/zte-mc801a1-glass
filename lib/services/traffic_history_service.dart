import 'dart:convert';
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';

class TrafficBucket {
  final String key; // yyyy-MM-dd or yyyy-MM-dd-HH
  final String label; // e.g. "14:00" or "12/23"
  final int rxBytes;
  final int txBytes;

  const TrafficBucket({
    required this.key,
    required this.label,
    required this.rxBytes,
    required this.txBytes,
  });

  int get totalBytes => rxBytes + txBytes;

  TrafficBucket addDelta(int dRx, int dTx) => TrafficBucket(
        key: key,
        label: label,
        rxBytes: rxBytes + math.max(0, dRx),
        txBytes: txBytes + math.max(0, dTx),
      );

  Map<String, dynamic> toJson() => {
        'k': key,
        'l': label,
        'rx': rxBytes,
        'tx': txBytes,
      };

  factory TrafficBucket.fromJson(Map<String, dynamic> j) => TrafficBucket(
        key: (j['k'] ?? '').toString(),
        label: (j['l'] ?? '').toString(),
        rxBytes: (j['rx'] as num?)?.toInt() ?? 0,
        txBytes: (j['tx'] as num?)?.toInt() ?? 0,
      );
}

/// Persistent local store that converts MC801A1 cumulative router byte counters
/// (`monthly_rx_bytes` / `monthly_tx_bytes`) into hourly (24h) and daily (30d)
/// historical traffic consumption buckets, resilient to router reboots & counter resets.
class TrafficHistoryService {
  static const _hourlyKey = 'zte_traffic_hourly_v1';
  static const _dailyKey = 'zte_traffic_daily_v1';
  static const _lastAnchorKey = 'zte_traffic_anchor_v1';

  final Map<String, TrafficBucket> _hourly = {};
  final Map<String, TrafficBucket> _daily = {};
  int? _lastMonthlyRx;
  int? _lastMonthlyTx;
  DateTime _lastPersist = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawH = prefs.getString(_hourlyKey);
      if (rawH != null) {
        for (final item in (jsonDecode(rawH) as List<dynamic>)) {
          final b = TrafficBucket.fromJson(item as Map<String, dynamic>);
          _hourly[b.key] = b;
        }
      }
      final rawD = prefs.getString(_dailyKey);
      if (rawD != null) {
        for (final item in (jsonDecode(rawD) as List<dynamic>)) {
          final b = TrafficBucket.fromJson(item as Map<String, dynamic>);
          _daily[b.key] = b;
        }
      }
      final anchor = prefs.getString(_lastAnchorKey);
      if (anchor != null) {
        final map = jsonDecode(anchor) as Map<String, dynamic>;
        _lastMonthlyRx = (map['rx'] as num?)?.toInt();
        _lastMonthlyTx = (map['tx'] as num?)?.toInt();
      }
    } catch (_) {}
  }

  /// Records a live telemetry sample and updates current hour & day buckets.
  Future<void> recordLiveCounters({
    required int monthlyRx,
    required int monthlyTx,
    required double rxBps,
    required double txBps,
    required bool demoMode,
  }) async {
    if (demoMode) {
      _ensureDemoSeed();
      final now = DateTime.now();
      final hKey = _hourKey(now);
      final dKey = _dayKey(now);
      final deltaRx = (rxBps / 8 * 3).round();
      final deltaTx = (txBps / 8 * 3).round();
      _hourly[hKey] = (_hourly[hKey] ?? TrafficBucket(key: hKey, label: _hourLabel(now), rxBytes: 0, txBytes: 0))
          .addDelta(deltaRx, deltaTx);
      _daily[dKey] = (_daily[dKey] ?? TrafficBucket(key: dKey, label: _dayLabel(now), rxBytes: 0, txBytes: 0))
          .addDelta(deltaRx, deltaTx);
      return;
    }

    int dRx = 0;
    int dTx = 0;
    if (_lastMonthlyRx != null && _lastMonthlyTx != null) {
      if (monthlyRx >= _lastMonthlyRx!) {
        dRx = monthlyRx - _lastMonthlyRx!;
      } else {
        // Router counter reset or new billing cycle
        dRx = monthlyRx;
      }
      if (monthlyTx >= _lastMonthlyTx!) {
        dTx = monthlyTx - _lastMonthlyTx!;
      } else {
        dTx = monthlyTx;
      }
    } else if (monthlyRx > 0 || monthlyTx > 0) {
      // First observation on live router: seed today's bucket with a sensible baseline if empty
      final now = DateTime.now();
      final dKey = _dayKey(now);
      if (!_daily.containsKey(dKey)) {
        _daily[dKey] = TrafficBucket(
          key: dKey,
          label: _dayLabel(now),
          rxBytes: (rxBps / 8 * 3).round(),
          txBytes: (txBps / 8 * 3).round(),
        );
      }
    }

    _lastMonthlyRx = monthlyRx;
    _lastMonthlyTx = monthlyTx;

    if (dRx > 0 || dTx > 0) {
      final now = DateTime.now();
      final hKey = _hourKey(now);
      final dKey = _dayKey(now);
      _hourly[hKey] = (_hourly[hKey] ??
              TrafficBucket(key: hKey, label: _hourLabel(now), rxBytes: 0, txBytes: 0))
          .addDelta(dRx, dTx);
      _daily[dKey] = (_daily[dKey] ??
              TrafficBucket(key: dKey, label: _dayLabel(now), rxBytes: 0, txBytes: 0))
          .addDelta(dRx, dTx);
    }

    if (DateTime.now().difference(_lastPersist).inSeconds >= 12) {
      await _persist();
    }
  }

  List<TrafficBucket> last24Hours({bool demoMode = false}) {
    if (demoMode) _ensureDemoSeed();
    final now = DateTime.now();
    final list = <TrafficBucket>[];
    for (int i = 23; i >= 0; i--) {
      final dt = now.subtract(Duration(hours: i));
      final k = _hourKey(dt);
      list.add(_hourly[k] ??
          TrafficBucket(key: k, label: _hourLabel(dt), rxBytes: 0, txBytes: 0));
    }
    return list;
  }

  List<TrafficBucket> lastNDays(int days, {bool demoMode = false}) {
    if (demoMode) _ensureDemoSeed();
    final now = DateTime.now();
    final list = <TrafficBucket>[];
    for (int i = days - 1; i >= 0; i--) {
      final dt = now.subtract(Duration(days: i));
      final k = _dayKey(dt);
      list.add(_daily[k] ??
          TrafficBucket(key: k, label: _dayLabel(dt), rxBytes: 0, txBytes: 0));
    }
    return list;
  }

  Future<void> clearHistory() async {
    _hourly.clear();
    _daily.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_hourlyKey);
    await prefs.remove(_dailyKey);
  }

  Future<void> _persist() async {
    _lastPersist = DateTime.now();
    // Prune older than 48h hourly / 60d daily
    final hKeys = _hourly.keys.toList()..sort();
    while (hKeys.length > 48) {
      _hourly.remove(hKeys.removeAt(0));
    }
    final dKeys = _daily.keys.toList()..sort();
    while (dKeys.length > 60) {
      _daily.remove(dKeys.removeAt(0));
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _hourlyKey,
        jsonEncode(_hourly.values.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(
        _dailyKey,
        jsonEncode(_daily.values.map((e) => e.toJson()).toList()),
      );
      if (_lastMonthlyRx != null && _lastMonthlyTx != null) {
        await prefs.setString(
          _lastAnchorKey,
          jsonEncode({'rx': _lastMonthlyRx, 'tx': _lastMonthlyTx}),
        );
      }
    } catch (_) {}
  }

  bool _demoSeeded = false;
  void _ensureDemoSeed() {
    if (_demoSeeded) return;
    _demoSeeded = true;
    final rng = math.Random(801);
    final now = DateTime.now();
    for (int i = 23; i >= 0; i--) {
      final dt = now.subtract(Duration(hours: i));
      final k = _hourKey(dt);
      if (!_hourly.containsKey(k)) {
        final peak = (dt.hour >= 19 && dt.hour <= 23) ? 2.4 : (dt.hour >= 9 ? 1.2 : 0.35);
        final rxMb = (80 + rng.nextInt(380)) * peak;
        final txMb = rxMb * (0.14 + rng.nextDouble() * 0.12);
        _hourly[k] = TrafficBucket(
          key: k,
          label: _hourLabel(dt),
          rxBytes: (rxMb * 1024 * 1024).round(),
          txBytes: (txMb * 1024 * 1024).round(),
        );
      }
    }
    for (int i = 29; i >= 0; i--) {
      final dt = now.subtract(Duration(days: i));
      final k = _dayKey(dt);
      if (!_daily.containsKey(k)) {
        final weekend = (dt.weekday == 6 || dt.weekday == 7) ? 1.55 : 1.0;
        final rxGb = (1.6 + rng.nextDouble() * 3.8) * weekend;
        final txGb = rxGb * (0.13 + rng.nextDouble() * 0.08);
        _daily[k] = TrafficBucket(
          key: k,
          label: _dayLabel(dt),
          rxBytes: (rxGb * 1024 * 1024 * 1024).round(),
          txBytes: (txGb * 1024 * 1024 * 1024).round(),
        );
      }
    }
  }

  static String _hourKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}-${dt.hour.toString().padLeft(2, '0')}';

  static String _dayKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  static String _hourLabel(DateTime dt) => '${dt.hour.toString().padLeft(2, '0')}时';

  static String _dayLabel(DateTime dt) => '${dt.month}/${dt.day}';
}
