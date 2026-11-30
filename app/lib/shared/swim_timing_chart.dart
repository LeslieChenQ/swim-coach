import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme.dart';

class SwimTimingChart extends StatelessWidget {
  final List<Map<String, dynamic>> points;

  const SwimTimingChart({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      label: '分段秒表成绩变化折线图，共 ${points.length} 次记录',
      child: SizedBox(
        height: 196,
        width: double.infinity,
        child: CustomPaint(
          painter: _SwimTimingPainter(
            points: points,
            primaryColor: cs.primary,
            accentColor: cs.secondary,
            gridColor: cs.outlineVariant.withValues(alpha: 0.45),
            labelColor: cs.onSurfaceVariant,
            surfaceColor: cs.surface,
          ),
        ),
      ),
    );
  }
}

class _SwimTimingPainter extends CustomPainter {
  final List<Map<String, dynamic>> points;
  final Color primaryColor;
  final Color accentColor;
  final Color gridColor;
  final Color labelColor;
  final Color surfaceColor;

  _SwimTimingPainter({
    required this.points,
    required this.primaryColor,
    required this.accentColor,
    required this.gridColor,
    required this.labelColor,
    required this.surfaceColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const leftPad = 46.0;
    const rightPad = 18.0;
    const topPad = 24.0;
    const bottomPad = 28.0;
    final plotW = size.width - leftPad - rightPad;
    final plotH = size.height - topPad - bottomPad;

    final values = points.map((p) => (p['durationSeconds'] as num).toDouble()).toList();
    double minVal = values.reduce(math.min);
    double maxVal = values.reduce(math.max);
    if ((maxVal - minVal).abs() < 1.0) {
      minVal = math.max(0, minVal - 2.0);
      maxVal += 2.0;
    } else {
      final margin = (maxVal - minVal) * 0.18;
      minVal = math.max(0, minVal - margin);
      maxVal += margin;
    }

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    for (int i = 0; i <= 3; i++) {
      final ratio = i / 3.0;
      final y = topPad + plotH * ratio;
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - rightPad, y), gridPaint);
      final secVal = maxVal - (maxVal - minVal) * ratio;
      final tp = TextPainter(
        text: TextSpan(
          text: '${secVal.toStringAsFixed(1)}s',
          style: TextStyle(
            fontSize: 11,
            color: labelColor,
            fontFeatures: AppTheme.tabularNums,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(2, y - tp.height / 2));
    }

    final offsets = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? leftPad + plotW / 2
          : leftPad + plotW * (i / (values.length - 1));
      final norm = (maxVal - values[i]) / (maxVal - minVal);
      final y = topPad + plotH * norm;
      offsets.add(Offset(x, y));
    }

    if (offsets.length >= 2) {
      final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
      for (int i = 0; i < offsets.length - 1; i++) {
        final p0 = offsets[i];
        final p1 = offsets[i + 1];
        final midX = (p0.dx + p1.dx) / 2;
        path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      }

      final fillPath = Path.from(path)
        ..lineTo(offsets.last.dx, topPad + plotH)
        ..lineTo(offsets.first.dx, topPad + plotH)
        ..close();

      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            primaryColor.withValues(alpha: 0.22),
            primaryColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(leftPad, topPad, plotW, plotH));
      canvas.drawPath(fillPath, fillPaint);

      final linePaint = Paint()
        ..color = primaryColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(path, linePaint);
    }

    final dotFill = Paint()..color = surfaceColor;
    final dotBorder = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    for (int i = 0; i < offsets.length; i++) {
      final pt = offsets[i];
      canvas.drawCircle(pt, 4.5, dotFill);
      canvas.drawCircle(pt, 4.5, dotBorder);

      final valPainter = TextPainter(
        text: TextSpan(
          text: '${values[i].toStringAsFixed(1)}s',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: primaryColor,
            fontFeatures: AppTheme.tabularNums,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      valPainter.paint(canvas, Offset(pt.dx - valPainter.width / 2, pt.dy - 18));

      final dt = DateTime.tryParse(points[i]['recordedAt']?.toString() ?? '')?.toLocal();
      final dateStr = dt != null ? '${dt.month}/${dt.day}' : '#${i + 1}';
      final datePainter = TextPainter(
        text: TextSpan(
          text: dateStr,
          style: TextStyle(
            fontSize: 10.5,
            color: labelColor,
            fontFeatures: AppTheme.tabularNums,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      datePainter.paint(canvas, Offset(pt.dx - datePainter.width / 2, topPad + plotH + 7));
    }
  }

  @override
  bool shouldRepaint(covariant _SwimTimingPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.primaryColor != primaryColor;
}
