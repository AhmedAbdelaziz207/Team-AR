import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';

/// Circular score gauge displaying a 0-100 Athletic Score.
class AthleticScoreRing extends StatelessWidget {
  final int score;
  final double size;

  const AthleticScoreRing({
    super.key,
    required this.score,
    this.size = 86,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = score.clamp(0, 100);
    final Color ringColor = clamped >= 75
        ? const Color(0xFF10B981)
        : clamped >= 50
            ? const Color(0xFFF59E0B)
            : const Color(0xFFEF4444);

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ScoreRingPainter(
          progress: clamped / 100.0,
          activeColor: ringColor,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$clamped',
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  height: 1.0,
                ),
              ),
              Text(
                '/100',
                style: TextStyle(
                  fontSize: 10.sp,
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreRingPainter extends CustomPainter {
  final double progress;
  final Color activeColor;

  _ScoreRingPainter({required this.progress, required this.activeColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 6;

    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;

    final arcPaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.activeColor != activeColor;
}

/// Pure Flutter smooth area-line chart for weight progression or 1RM/load history.
class TrendLineChart extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final Color lineColor;
  final String? unitSuffix;
  final double height;

  const TrendLineChart({
    super.key,
    required this.values,
    required this.labels,
    this.lineColor = AppColors.newPrimaryColor,
    this.unitSuffix,
    this.height = 148,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedSuffix = unitSuffix ??
        safeTr('common.kgUnit', fallback: 'كجم', context: context);
    if (values.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            safeTr(
              'record.needTwoPointsChart',
              fallback: 'أضف قراءتين على الأقل لعرض منحنى التطوّر',
              context: context,
            ),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.sp,
              color: Colors.grey[500],
            ),
          ),
        ),
      );
    }

    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              safeTr(
                'record.highestVal',
                fallback: 'الأعلى: ${maxVal.toStringAsFixed(1)} $resolvedSuffix',
                args: [maxVal.toStringAsFixed(1), resolvedSuffix],
                context: context,
              ),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10.5.sp,
                color: const Color(0xFF475569),
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              safeTr(
                'record.lowestVal',
                fallback: 'الأقل: ${minVal.toStringAsFixed(1)} $resolvedSuffix',
                args: [minVal.toStringAsFixed(1), resolvedSuffix],
                context: context,
              ),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10.5.sp,
                color: const Color(0xFF64748B),
              ),
            ),
          ],
        ),
        SizedBox(height: 6.h),
        SizedBox(
          height: height - 34,
          child: CustomPaint(
            painter: _TrendLinePainter(
              values: values,
              lineColor: lineColor,
            ),
          ),
        ),
        SizedBox(height: 4.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (labels.isNotEmpty)
              Text(
                labels.first,
                style: TextStyle(fontSize: 10.sp, color: Colors.grey[600]),
              ),
            if (labels.length > 1)
              Text(
                labels.last,
                style: TextStyle(fontSize: 10.sp, color: Colors.grey[600]),
              ),
          ],
        ),
      ],
    );
  }
}

class _TrendLinePainter extends CustomPainter {
  final List<double> values;
  final Color lineColor;

  _TrendLinePainter({required this.values, required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = (maxV - minV).abs() < 0.01 ? 1.0 : (maxV - minV);
    const double padX = 10;
    const double padY = 10;
    final usableW = math.max(1.0, size.width - padX * 2);
    final usableH = math.max(1.0, size.height - padY * 2);

    final gridPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.14)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(padX, padY), Offset(size.width - padX, padY), gridPaint);
    canvas.drawLine(
      Offset(padX, size.height - padY),
      Offset(size.width - padX, size.height - padY),
      gridPaint,
    );

    final List<Offset> points = [];
    for (var i = 0; i < values.length; i++) {
      final dx = values.length == 1
          ? size.width / 2
          : padX + (i / (values.length - 1)) * usableW;
      final norm = (values[i] - minV) / span;
      final dy = padY + (1 - norm) * usableH;
      points.add(Offset(dx, dy));
    }

    if (points.length >= 2) {
      final linePath = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        final prev = points[i - 1];
        final curr = points[i];
        final midX = (prev.dx + curr.dx) / 2;
        linePath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
      }

      final fillPath = Path.from(linePath)
        ..lineTo(points.last.dx, size.height - padY)
        ..lineTo(points.first.dx, size.height - padY)
        ..close();

      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.24),
            lineColor.withValues(alpha: 0.01),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawPath(fillPath, fillPaint);

      final strokePaint = Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(linePath, strokePaint);
    }

    final dotFill = Paint()..color = lineColor;
    final dotBorder = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (final p in points) {
      canvas.drawCircle(p, 4.2, dotFill);
      canvas.drawCircle(p, 4.2, dotBorder);
    }
  }

  @override
  bool shouldRepaint(covariant _TrendLinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.lineColor != lineColor;
}

/// 6-week rounded bar chart visualizing training volume tonnage.
class WeeklyVolumeBarChart extends StatelessWidget {
  final List<WeeklyVolumePoint> weeks;

  const WeeklyVolumeBarChart({super.key, required this.weeks});

  @override
  Widget build(BuildContext context) {
    final maxVol = weeks.fold<double>(
      0,
      (prev, w) => w.volumeKg > prev ? w.volumeKg : prev,
    );

    if (maxVol <= 0) {
      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 20.h),
          child: Text(
            safeTr(
              'record.startLoggingVolumeChart',
              fallback:
                  'ابدأ بتسجيل مجموعات وأوزان التمارين ليظهر رسم الحجم الأسبوعي',
              context: context,
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.sp,
              color: Colors.grey[500],
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 152.h,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: weeks.map((w) {
          final ratio = (w.volumeKg / maxVol).clamp(0.0, 1.0);
          final bool isCurrent = w == weeks.last;
          final labelText = w.volumeKg >= 1000
              ? '${(w.volumeKg / 1000).toStringAsFixed(1)}t'
              : w.volumeKg.toStringAsFixed(0);

          return Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 4.w),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    w.volumeKg > 0 ? labelText : '-',
                    style: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.bold,
                      color: isCurrent
                          ? AppColors.newPrimaryColor
                          : const Color(0xFF475569),
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: math.max(0.08, ratio),
                        widthFactor: 0.72,
                        child: Container(
                          decoration: BoxDecoration(
                            color: w.volumeKg <= 0
                                ? const Color(0xFFE2E8F0)
                                : (isCurrent
                                    ? AppColors.newPrimaryColor
                                    : const Color(0xFF102E50)
                                        .withValues(alpha: 0.72)),
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(8.r),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    w.weekLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 10.sp,
                      color: Colors.grey[600],
                      fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
