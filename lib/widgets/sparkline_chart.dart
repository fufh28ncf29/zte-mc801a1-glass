import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Smooth Bezier dual-series throughput sparkline for Downlink & Uplink speeds.
class ThroughputSparkline extends StatelessWidget {
  final List<double> downloadSamples;
  final List<double> uploadSamples;
  final Color downloadColor;
  final Color uploadColor;
  final double height;

  const ThroughputSparkline({
    super.key,
    required this.downloadSamples,
    required this.uploadSamples,
    required this.downloadColor,
    required this.uploadColor,
    this.height = 76,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparklinePainter(
          download: downloadSamples,
          upload: uploadSamples,
          downloadColor: downloadColor,
          uploadColor: uploadColor,
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> download;
  final List<double> upload;
  final Color downloadColor;
  final Color uploadColor;

  _SparklinePainter({
    required this.download,
    required this.upload,
    required this.downloadColor,
    required this.uploadColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final all = [...download, ...upload];
    final maxVal = all.isEmpty ? 1.0 : math.max(1.0, all.reduce(math.max));

    _drawSeries(canvas, size, upload, maxVal, uploadColor, fillOpacity: 0.12);
    _drawSeries(canvas, size, download, maxVal, downloadColor, fillOpacity: 0.24);
  }

  void _drawSeries(
    Canvas canvas,
    Size size,
    List<double> samples,
    double maxVal,
    Color color, {
    required double fillOpacity,
  }) {
    if (samples.length < 2) return;
    final path = Path();
    final stepX = size.width / (samples.length - 1);

    Offset pointAt(int i) {
      final norm = (samples[i] / maxVal).clamp(0.0, 1.0);
      final y = size.height - 6 - norm * (size.height - 14);
      return Offset(i * stepX, y);
    }

    final p0 = pointAt(0);
    path.moveTo(p0.dx, p0.dy);
    for (int i = 1; i < samples.length; i++) {
      final prev = pointAt(i - 1);
      final curr = pointAt(i);
      final midX = (prev.dx + curr.dx) / 2;
      path.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withOpacity(fillOpacity), color.withOpacity(0.0)],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    final last = pointAt(samples.length - 1);
    canvas.drawCircle(last, 4.2, Paint()..color = color.withOpacity(0.32));
    canvas.drawCircle(last, 2.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) => true;
}
