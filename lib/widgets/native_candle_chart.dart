import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/app_theme.dart';

import '../models/instrument.dart';
import '../providers/providers.dart';

/// Chart candlestick native (fallback ketika WebView TradingView tidak tersedia).
/// Fitur: candle hijau/merah, sumbu harga, label waktu, zoom (pinch/double tap),
/// geser horizontal.
class NativeCandleChart extends ConsumerStatefulWidget {
  final String instrumentId;
  final String interval;

  const NativeCandleChart({
    super.key,
    required this.instrumentId,
    required this.interval,
  });

  @override
  ConsumerState<NativeCandleChart> createState() => _NativeCandleChartState();
}

class _NativeCandleChartState extends ConsumerState<NativeCandleChart> {
  double _visibleCount = 80; // jumlah candle yang tampil
  int _panOffset = 0; // 0 = candle terbaru di ujung kanan

  @override
  Widget build(BuildContext context) {
    final req = _CandleQuery(widget.instrumentId, widget.interval);
    final async = ref.watch(_candleChartProvider(req));

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Gagal memuat candle:\n$e', textAlign: TextAlign.center),
        ),
      ),
      data: (candles) {
        if (candles.isEmpty) {
          return const Center(child: Text('Data candle kosong'));
        }
        final maxVisible = candles.length.toDouble();
        final visible = _visibleCount.clamp(10, maxVisible).toInt();
        final end = candles.length - _panOffset;
        final start = math.max(0, end - visible);
        final slice = candles.sublist(start, math.max(start + 1, end));

        return LayoutBuilder(
          builder: (context, constraints) {
            return GestureDetector(
              onScaleUpdate: (d) {
                setState(() {
                  _visibleCount = (_visibleCount / d.scale).clamp(10, maxVisible);
                });
              },
              onDoubleTap: () => setState(() {
                _visibleCount = 80;
                _panOffset = 0;
              }),
              onHorizontalDragUpdate: (d) {
                setState(() {
                  final perCandle =
                      constraints.maxWidth / _visibleCount.clamp(10, maxVisible);
                  final delta = (d.delta.dx / perCandle).round();
                  _panOffset = (_panOffset + delta)
                      .clamp(0, math.max(0, candles.length - 10));
                });
              },
              child: CustomPaint(
                painter: _CandlePainter(
                  candles: slice,
                  upColor: AppColors.up,
                  downColor: AppColors.down,
                  gridColor: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.3),
                  labelStyle: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                  bg: Theme.of(context).colorScheme.surface,
                ),
                size: Size.infinite,
              ),
            );
          },
        );
      },
    );
  }
}

class _CandleQuery {
  final String id;
  final String interval;
  const _CandleQuery(this.id, this.interval);

  @override
  bool operator ==(Object other) =>
      other is _CandleQuery && other.id == id && other.interval == interval;

  @override
  int get hashCode => Object.hash(id, interval);
}

final _candleChartProvider =
    FutureProvider.family<List<Candle>, _CandleQuery>(
  (ref, q) => ref.watch(apiProvider).fetchCandles(q.id, q.interval, size: 300),
);

class _CandlePainter extends CustomPainter {
  final List<Candle> candles;
  final Color upColor;
  final Color downColor;
  final Color gridColor;
  final TextStyle? labelStyle;
  final Color bg;

  _CandlePainter({
    required this.candles,
    required this.upColor,
    required this.downColor,
    required this.gridColor,
    this.labelStyle,
    required this.bg,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(0, 0, size.width - 56, size.height - 22);
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);

    var minLow = double.infinity;
    var maxHigh = double.negativeInfinity;
    for (final c in candles) {
      minLow = math.min(minLow, c.low);
      maxHigh = math.max(maxHigh, c.high);
    }
    final pad = (maxHigh - minLow) * 0.08 + 1e-9;
    minLow -= pad;
    maxHigh += pad;

    double y(double price) =>
        plot.bottom - (price - minLow) / (maxHigh - minLow) * plot.height;

    final gridPaint = Paint()..color = gridColor..strokeWidth = 0.5;

    // Grid + label harga (5 garis)
    for (var i = 0; i <= 4; i++) {
      final price = minLow + (maxHigh - minLow) * i / 4;
      final yy = y(price);
      canvas.drawLine(Offset(plot.left, yy), Offset(plot.right, yy), gridPaint);
      if (labelStyle != null) {
        _text(
          canvas,
          price.toStringAsFixed(price > 1000 ? 0 : 2),
          Offset(plot.right + 4, yy - 6),
          labelStyle!,
        );
      }
    }

    // Candle
    final slot = plot.width / candles.length;
    final bodyWidth = math.max(1.0, slot * 0.62);
    for (var i = 0; i < candles.length; i++) {
      final c = candles[i];
      final x = plot.left + slot * (i + 0.5);
      final up = c.close >= c.open;
      final color = up ? upColor : downColor;
      final paint = Paint()..color = color;

      // High-low wick
      canvas.drawLine(
        Offset(x, y(c.high)),
        Offset(x, y(c.low)),
        Paint()
          ..color = color
          ..strokeWidth = math.max(0.8, bodyWidth * 0.12),
      );
      // Body
      final top = y(math.max(c.open, c.close));
      final bottom = y(math.min(c.open, c.close));
      final rect = Rect.fromCenter(
        center: Offset(x, (top + bottom) / 2),
        width: bodyWidth,
        height: math.max(1, bottom - top),
      );
      if (up) {
        canvas.drawRect(rect, paint..style = PaintingStyle.stroke..strokeWidth = 1);
      } else {
        canvas.drawRect(rect, paint..style = PaintingStyle.fill);
      }
    }

    // Label waktu (5 titik)
    if (labelStyle != null) {
      for (var i = 0; i < candles.length; i += math.max(1, candles.length ~/ 5)) {
        final c = candles[i];
        final dt = DateTime.fromMillisecondsSinceEpoch(c.time * 1000, isUtc: true).toLocal();
        final label =
            '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
        _text(
          canvas,
          label,
          Offset(plot.left + slot * (i + 0.5) - 22, plot.bottom + 4),
          labelStyle!,
        );
      }
    }
  }

  void _text(Canvas canvas, String s, Offset at, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(_CandlePainter old) =>
      old.candles != candles || old.bg != bg;
}
