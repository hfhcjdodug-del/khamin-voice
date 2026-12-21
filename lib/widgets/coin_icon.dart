import 'dart:math' as math;

import 'package:flutter/material.dart';

/// عملة ذهبية مرسومة بالكود.
class CoinIcon extends StatelessWidget {
  final double size;
  const CoinIcon({super.key, this.size = 18});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _CoinPainter());
}

/// رقم مع عملة بجانبه.
class CoinAmount extends StatelessWidget {
  final Object amount;
  final double size;
  final TextStyle? style;
  const CoinAmount(this.amount, {super.key, this.size = 16, this.style});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        CoinIcon(size: size),
        const SizedBox(width: 4),
        Text('$amount', style: style),
      ]);
}

class _CoinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2;
    canvas.drawCircle(c + Offset(0, r * 0.08), r, Paint()..color = const Color(0x33B45309));
    canvas.drawCircle(c, r * 0.96, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFF1A8), Color(0xFFFFC53D), Color(0xFFD98A06)]).createShader(Offset.zero & s));
    canvas.drawCircle(c, r * 0.74, Paint()..style = PaintingStyle.stroke..strokeWidth = r * 0.12..color = const Color(0xFFB86E00).withValues(alpha: 0.55));
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r * 0.42 : r * 0.18;
      final p = c + Offset(rr * math.cos(a), rr * math.sin(a));
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    canvas.drawPath(star, Paint()..color = const Color(0xFFFFFBE0));
    canvas.drawArc(Rect.fromCircle(center: c, radius: r * 0.9), 3.4, 1.2, false, Paint()..style = PaintingStyle.stroke..strokeWidth = r * 0.1..strokeCap = StrokeCap.round..color = Colors.white.withValues(alpha: 0.7));
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}
