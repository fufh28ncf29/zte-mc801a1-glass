import 'package:flutter/material.dart';
import '../theme/liquid_glass_theme.dart';

class Formatters {
  static String formatSpeed(double bps) {
    if (bps <= 0) return '0.0 Mbps';
    final mbps = bps / 1e6;
    if (mbps >= 1000) return '${(mbps / 1000).toStringAsFixed(2)} Gbps';
    if (mbps >= 1) return '${mbps.toStringAsFixed(1)} Mbps';
    final kbps = bps / 1e3;
    return '${kbps.toStringAsFixed(0)} Kbps';
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    double value = bytes.toDouble();
    int idx = 0;
    while (value >= 1024 && idx < units.length - 1) {
      value /= 1024;
      idx++;
    }
    return '${value.toStringAsFixed(idx >= 3 ? 2 : 1)} ${units[idx]}';
  }

  static String formatDuration(int seconds) {
    if (seconds <= 0) return '0m';
    final d = seconds ~/ 86400;
    final h = (seconds % 86400) ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (d > 0) return '${d}天 ${h}小时';
    if (h > 0) return '${h}小时 ${m}分';
    return '${m}分钟';
  }

  static String formatZteDate(String raw) {
    final parts = raw.split(RegExp(r'[,;]'));
    if (parts.length >= 6) {
      return '20${parts[0]}-${parts[1]}-${parts[2]} ${parts[3]}:${parts[4]}';
    }
    return raw;
  }

  /// Exact j0sp0r RSRP rating thresholds: >= -85 Excellent, >= -95 Good, >= -105 Medium, else Weak.
  static ({String label, Color color}) rateRsrp(double? rsrp, LiquidGlassPalette p) {
    if (rsrp == null) return (label: '未知', color: p.textSecondary);
    if (rsrp >= -85) return (label: '极佳', color: p.accentMint);
    if (rsrp >= -95) return (label: '良好', color: p.accentCyan);
    if (rsrp >= -105) return (label: '中等', color: p.accentAmber);
    return (label: '较弱', color: p.accentCoral);
  }

  /// Exact j0sp0r SINR rating thresholds: >= 20 Excellent, >= 13 Good, >= 5 Medium, else Weak.
  static ({String label, Color color}) rateSinr(double? sinr, LiquidGlassPalette p) {
    if (sinr == null) return (label: '未知', color: p.textSecondary);
    if (sinr >= 20) return (label: '极佳', color: p.accentMint);
    if (sinr >= 13) return (label: '良好', color: p.accentCyan);
    if (sinr >= 5) return (label: '中等', color: p.accentAmber);
    return (label: '较弱', color: p.accentCoral);
  }

  static String describeNetworkType(String netType) {
    switch (netType.toUpperCase()) {
      case 'SA':
        return '5G SA 独立组网';
      case 'ENDC':
      case 'NSA':
        return '5G NSA 混合组网';
      case 'LTE':
        return '4G LTE 网络';
      default:
        return netType.isEmpty ? '待机 / 搜索中' : netType;
    }
  }
}
