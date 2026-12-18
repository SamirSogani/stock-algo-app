import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import 'models.dart';
import 'theme.dart';

/// Candlestick + volume chart with a crosshair.
///
/// Hover (desktop/web) or touch-drag (mobile) to inspect a bar; the
/// inspected candle is reported through [onInspect] (null when released).
class CandleChart extends StatefulWidget {
  const CandleChart({
    super.key,
    required this.candles,
    required this.intraday,
    this.onInspect,
  });

  final List<Candle> candles;
  final bool intraday;
  final ValueChanged<Candle?>? onInspect;

  @override
  State<CandleChart> createState() => _CandleChartState();
}

class _CandleChartState extends State<CandleChart> {
  int? _index;
  Offset? _pointer;

  static const double axisWidth = 64;
  static const double timeAxisHeight = 22;

  void _inspect(Offset local, Size size) {
    final n = widget.candles.length;
    if (n == 0) return;
    final plotW = size.width - axisWidth;
    final x = local.dx.clamp(0.0, plotW - 0.01);
    final i = (x / plotW * n).floor().clamp(0, n - 1);
    setState(() {
      _index = i;
      _pointer = local;
    });
    widget.onInspect?.call(widget.candles[i]);
  }

  void _clear() {
    setState(() {
      _index = null;
      _pointer = null;
    });
    widget.onInspect?.call(null);
  }

  @override
  void didUpdateWidget(CandleChart old) {
    super.didUpdateWidget(old);
    if (!identical(old.candles, widget.candles)) {
      _index = null;
      _pointer = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        return MouseRegion(
          cursor: SystemMouseCursors.precise,
          onHover: (e) => _inspect(e.localPosition, size),
          onExit: (_) => _clear(),
          child: GestureDetector(
            onPanStart: (d) => _inspect(d.localPosition, size),
            onPanUpdate: (d) => _inspect(d.localPosition, size),
            onPanEnd: (_) => _clear(),
            onTapDown: (d) => _inspect(d.localPosition, size),
            child: CustomPaint(
              size: size,
              painter: _CandlePainter(
                candles: widget.candles,
                intraday: widget.intraday,
                index: _index,
                pointer: _pointer,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CandlePainter extends CustomPainter {
  _CandlePainter({
    required this.candles,
    required this.intraday,
    this.index,
    this.pointer,
  });

  final List<Candle> candles;
  final bool intraday;
  final int? index;
  final Offset? pointer;

  static const axisW = _CandleChartState.axisWidth;
  static const timeH = _CandleChartState.timeAxisHeight;
  static const volumeFrac = 0.18; // share of plot height used by volume bars
  static const gap = 8.0; // space between price and volume panes

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty || size.width <= axisW || size.height <= timeH) return;

    final plotW = size.width - axisW;
    final plotH = size.height - timeH;
    final volH = plotH * volumeFrac;
    final priceH = plotH - volH - gap;

    // Price scale with 4% padding so wicks never touch the edges.
    var lo = candles.map((c) => c.low).reduce(math.min);
    var hi = candles.map((c) => c.high).reduce(math.max);
    if (hi == lo) {
      hi += 1;
      lo -= 1;
    }
    final pad = (hi - lo) * 0.04;
    lo -= pad;
    hi += pad;
    double y(double p) => (hi - p) / (hi - lo) * priceH;

    final maxVol = candles.map((c) => c.volume).reduce(math.max).toDouble();
    final slot = plotW / candles.length;
    final bodyW = math.max(1.0, slot * 0.7);

    _drawGrid(canvas, plotW, priceH, lo, hi, y);

    final wick = Paint()..strokeWidth = math.max(1.0, slot * 0.1);
    final body = Paint();
    final vol = Paint();
    for (var i = 0; i < candles.length; i++) {
      final c = candles[i];
      final cx = slot * i + slot / 2;
      final color = c.isUp ? AppColors.up : AppColors.down;
      final dim = index != null && index != i;

      wick.color = dim ? color.withValues(alpha: 0.55) : color;
      canvas.drawLine(Offset(cx, y(c.high)), Offset(cx, y(c.low)), wick);

      final top = y(math.max(c.open, c.close));
      final bot = y(math.min(c.open, c.close));
      body.color = wick.color;
      canvas.drawRect(
        Rect.fromLTRB(
          cx - bodyW / 2,
          top,
          cx + bodyW / 2,
          math.max(bot, top + 1),
        ),
        body,
      );

      if (maxVol > 0) {
        final h = c.volume / maxVol * volH;
        vol.color = color.withValues(alpha: dim ? 0.25 : 0.45);
        canvas.drawRect(
          Rect.fromLTWH(cx - bodyW / 2, plotH - h, bodyW, h),
          vol,
        );
      }
    }

    _drawTimeAxis(canvas, size, plotW, plotH, slot);
    _drawLastPrice(canvas, size, plotW, y);
    if (index != null && pointer != null) {
      _drawCrosshair(canvas, size, plotW, priceH, plotH, slot, lo, hi);
    }
  }

  void _drawGrid(
    Canvas canvas,
    double plotW,
    double priceH,
    double lo,
    double hi,
    double Function(double) y,
  ) {
    final grid = Paint()
      ..color = AppColors.grid
      ..strokeWidth = 1;
    final step = _niceStep((hi - lo) / 5);
    for (var p = (lo / step).ceil() * step; p <= hi; p += step) {
      final py = y(p);
      canvas.drawLine(Offset(0, py), Offset(plotW, py), grid);
      _text(
        canvas,
        fmtPrice(p),
        Offset(plotW + 6, py - 7),
        AppColors.textMuted,
      );
    }
  }

  void _drawTimeAxis(
    Canvas canvas,
    Size size,
    double plotW,
    double plotH,
    double slot,
  ) {
    final fmt = intraday ? DateFormat('MMM d HH:mm') : DateFormat('MMM d, yy');
    const labelW = 90.0;
    final every = math.max(1, (labelW / slot).ceil());
    for (var i = 0; i < candles.length; i += every) {
      final x = slot * i + slot / 2;
      if (x + labelW / 2 > plotW) break;
      _text(
        canvas,
        fmt.format(candles[i].time),
        Offset(x - 4, plotH + 5),
        AppColors.textMuted,
      );
    }
    canvas.drawLine(
      Offset(0, plotH),
      Offset(plotW, plotH),
      Paint()..color = AppColors.border,
    );
    canvas.drawLine(
      Offset(plotW, 0),
      Offset(plotW, plotH),
      Paint()..color = AppColors.border,
    );
  }

  void _drawLastPrice(
    Canvas canvas,
    Size size,
    double plotW,
    double Function(double) y,
  ) {
    final last = candles.last;
    final color = last.isUp ? AppColors.up : AppColors.down;
    final py = y(last.close);
    _dashed(
      canvas,
      Offset(0, py),
      Offset(plotW, py),
      color.withValues(alpha: 0.6),
    );
    _tag(canvas, fmtPrice(last.close), Offset(plotW, py), color, Colors.black);
  }

  void _drawCrosshair(
    Canvas canvas,
    Size size,
    double plotW,
    double priceH,
    double plotH,
    double slot,
    double lo,
    double hi,
  ) {
    final cx = slot * index! + slot / 2;
    final py = pointer!.dy.clamp(0.0, priceH);
    const color = Color(0xFF6B6B6B);
    _dashed(canvas, Offset(cx, 0), Offset(cx, plotH), color);
    _dashed(canvas, Offset(0, py), Offset(plotW, py), color);
    final price = hi - py / priceH * (hi - lo);
    _tag(
      canvas,
      fmtPrice(price),
      Offset(plotW, py),
      const Color(0xFF333333),
      AppColors.textPrimary,
    );
  }

  // --- drawing helpers -----------------------------------------------------

  static double _niceStep(double raw) {
    if (raw <= 0) return 1;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final n = raw / mag;
    final nice = n < 1.5
        ? 1
        : n < 3
        ? 2
        : n < 7
        ? 5
        : 10;
    return nice * mag;
  }

  void _text(Canvas canvas, String s, Offset at, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(color: color, fontSize: 11).merge(tabular),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  void _tag(Canvas canvas, String s, Offset leftMid, Color bg, Color fg) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ).merge(tabular),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final r = Rect.fromLTWH(
      leftMid.dx,
      leftMid.dy - tp.height / 2 - 3,
      axisW,
      tp.height + 6,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, const Radius.circular(3)),
      Paint()..color = bg,
    );
    tp.paint(canvas, Offset(r.left + 6, r.top + 3));
  }

  void _dashed(Canvas canvas, Offset a, Offset b, Color color) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dash = 4.0, space = 4.0;
    final total = (b - a).distance;
    final dir = (b - a) / total;
    for (var d = 0.0; d < total; d += dash + space) {
      canvas.drawLine(a + dir * d, a + dir * math.min(d + dash, total), p);
    }
  }

  @override
  bool shouldRepaint(_CandlePainter old) =>
      !identical(old.candles, candles) ||
      old.index != index ||
      old.pointer != pointer;
}
