import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../models/order.dart';

/// ──────────────────────────────────────────────────────────────────────────
/// Horizontal bar chart of orders-by-status. No external dependencies.
/// ──────────────────────────────────────────────────────────────────────────
class OrdersStatusBarChart extends StatelessWidget {
  const OrdersStatusBarChart({
    super.key,
    required this.data,
    this.height = 180,
  });

  final Map<OrderStatus, int> data;
  final double height;

  static const Map<OrderStatus, Color> _statusColors = {
    OrderStatus.placed: Color(0xFF64B5F6),
    OrderStatus.preparing: Color(0xFFFFB74D),
    OrderStatus.shipped: Color(0xFFBA68C8),
    OrderStatus.outForDelivery: Color(0xFF4DB6AC),
    OrderStatus.delivered: Color(0xFF81C784),
  };

  @override
  Widget build(BuildContext context) {
    final entries = OrderStatus.values
        .map((s) => MapEntry(s, data[s] ?? 0))
        .toList();
    final maxValue = entries.fold<int>(
      0,
      (max, e) => e.value > max ? e.value : max,
    );
    final total = entries.fold<int>(0, (sum, e) => sum + e.value);
    if (total == 0) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text(
            'No order data yet',
            style: TextStyle(color: Colors.white70),
          ),
        ),
      );
    }
    return SizedBox(
      height: height,
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (context, index) {
          final entry = entries[index];
          final fraction =
              maxValue == 0 ? 0.0 : entry.value / maxValue.toDouble();
          final color = _statusColors[entry.key] ?? Colors.white70;
          return _BarRow(
            label: entry.key.label,
            value: entry.value,
            fraction: fraction,
            color: color,
          );
        },
      ),
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.value,
    required this.fraction,
    required this.color,
  });

  final String label;
  final int value;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Expanded(
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 14,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: fraction.clamp(0.0, 1.0),
                child: Container(
                  height: 14,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 28,
          child: Text(
            '$value',
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}

/// ──────────────────────────────────────────────────────────────────────────
/// Donut/pie chart of orders-by-status.
/// ──────────────────────────────────────────────────────────────────────────
class OrdersStatusDonut extends StatelessWidget {
  const OrdersStatusDonut({
    super.key,
    required this.data,
    this.size = 140,
  });

  final Map<OrderStatus, int> data;
  final double size;

  static const Map<OrderStatus, Color> _statusColors =
      OrdersStatusBarChart._statusColors;

  @override
  Widget build(BuildContext context) {
    final total = data.values.fold<int>(0, (sum, v) => sum + v);
    final segments = <_DonutSegment>[];
    for (final status in OrderStatus.values) {
      final value = data[status] ?? 0;
      if (value > 0) {
        segments.add(_DonutSegment(
          value: value.toDouble(),
          color: _statusColors[status] ?? Colors.white70,
          label: status.label,
        ));
      }
    }
    return SizedBox(
      height: size,
      child: Row(
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: _DonutPainter(segments: segments, total: total),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$total',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Text(
                      'Orders',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: segments
                  .map(
                    (s) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: s.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              s.label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${s.value.toInt()}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutSegment {
  const _DonutSegment({
    required this.value,
    required this.color,
    required this.label,
  });
  final double value;
  final Color color;
  final String label;
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.segments, required this.total});
  final List<_DonutSegment> segments;
  final int total;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2;
    final strokeWidth = radius * 0.3;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;
    if (segments.isEmpty || total == 0) {
      paint.color = Colors.white.withValues(alpha: 0.15);
      canvas.drawCircle(center, radius - strokeWidth / 2, paint);
      return;
    }
    double start = -math.pi / 2;
    for (final seg in segments) {
      final sweep = (seg.value / total) * 2 * math.pi;
      paint.color = seg.color;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - strokeWidth / 2),
        start,
        sweep,
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.segments != segments || oldDelegate.total != total;
  }
}

/// ──────────────────────────────────────────────────────────────────────────
/// Simple revenue trend line chart (last N days).
/// ──────────────────────────────────────────────────────────────────────────
class RevenueTrendChart extends StatelessWidget {
  const RevenueTrendChart({
    super.key,
    required this.orders,
    this.days = 7,
    this.height = 150,
  });

  final List<Order> orders;
  final int days;
  final double height;

  List<double> _bucketRevenue() {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final buckets = List<double>.filled(days, 0);
    for (final o in orders) {
      final daysAgo = startOfToday
          .difference(DateTime(
            o.createdAt.year,
            o.createdAt.month,
            o.createdAt.day,
          ))
          .inDays;
      if (daysAgo >= 0 && daysAgo < days) {
        buckets[days - 1 - daysAgo] += o.total;
      }
    }
    return buckets;
  }

  @override
  Widget build(BuildContext context) {
    final values = _bucketRevenue();
    final maxValue = values.fold<double>(0, math.max);
    final labels = <String>[];
    final today = DateTime.now();
    for (var i = days - 1; i >= 0; i--) {
      final d = today.subtract(Duration(days: i));
      labels.add(_dayAbbrev(d.weekday));
    }
    return SizedBox(
      height: height,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return CustomPaint(
                  size: Size(constraints.maxWidth, constraints.maxHeight),
                  painter: _LinePainter(
                    values: values,
                    maxValue: maxValue,
                    color: const Color(0xFFFFB55A),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: labels
                .map((l) => Expanded(
                      child: Text(
                        l,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                        ),
                      ),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }

  static String _dayAbbrev(int weekday) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[(weekday - 1).clamp(0, 6)];
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.values,
    required this.maxValue,
    required this.color,
  });
  final List<double> values;
  final double maxValue;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (maxValue <= 0) {
      return;
    }

    final points = <Offset>[];
    final step = values.length > 1
        ? size.width / (values.length - 1)
        : size.width;
    for (var i = 0; i < values.length; i++) {
      final x = i * step;
      final normalized = values[i] / maxValue;
      final y = size.height - (normalized * size.height * 0.95);
      points.add(Offset(x, y));
    }

    // Fill area under line.
    final fillPath = Path()
      ..moveTo(points.first.dx, size.height)
      ..lineTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      fillPath.lineTo(points[i].dx, points[i].dy);
    }
    fillPath
      ..lineTo(points.last.dx, size.height)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()..color = color.withValues(alpha: 0.25),
    );

    // Line.
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      linePath.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(linePath, linePaint);

    // Dots.
    final dotPaint = Paint()..color = color;
    for (final p in points) {
      canvas.drawCircle(p, 3, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.maxValue != maxValue ||
        oldDelegate.color != color;
  }
}
