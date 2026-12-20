import 'package:flutter/material.dart';

/// ماسة مرسومة بالكود (أوجه ولمعان) بدل الصور الباهتة.
class GemArt extends StatelessWidget {
  final double size;
  const GemArt({super.key, this.size = 40});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _Facet(const [Color(0xFFE4D9FF), Color(0xFF9C74FF), Color(0xFF4B22C9)], false));
}

/// ياقوتة مرسومة بالكود.
class RubyArt extends StatelessWidget {
  final double size;
  const RubyArt({super.key, this.size = 40});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _Facet(const [Color(0xFFFFC2D0), Color(0xFFFF4B72), Color(0xFFB30A33)], true));
}

class _Facet extends CustomPainter {
  final List<Color> c;
  final bool ruby;
  _Facet(this.c, this.ruby);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    Offset p(double x, double y) => Offset(x / 64 * w, y / 64 * h);
    final shadow = Paint()..color = c[2].withValues(alpha: 0.25);
    canvas.drawOval(Rect.fromCenter(center: p(32, 58), width: w * 0.5, height: h * 0.1), shadow);
    final body = Path();
    if (ruby) {
      body..moveTo(p(32, 4).dx, p(32, 4).dy)..lineTo(p(56, 18).dx, p(56, 18).dy)..lineTo(p(56, 46).dx, p(56, 46).dy)
        ..lineTo(p(32, 60).dx, p(32, 60).dy)..lineTo(p(8, 46).dx, p(8, 46).dy)..lineTo(p(8, 18).dx, p(8, 18).dy)..close();
    } else {
      body..moveTo(p(16, 8).dx, p(16, 8).dy)..lineTo(p(48, 8).dx, p(48, 8).dy)..lineTo(p(60, 24).dx, p(60, 24).dy)
        ..lineTo(p(32, 56).dx, p(32, 56).dy)..lineTo(p(4, 24).dx, p(4, 24).dy)..close();
    }
    canvas.drawPath(
        body,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c, stops: const [0, .45, 1])
              .createShader(Offset.zero & s));
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.03
      ..strokeJoin = StrokeJoin.round;
    final f = Path();
    if (ruby) {
      f..moveTo(p(8, 18).dx, p(8, 18).dy)..lineTo(p(32, 32).dx, p(32, 32).dy)..lineTo(p(56, 18).dx, p(56, 18).dy)
        ..moveTo(p(32, 32).dx, p(32, 32).dy)..lineTo(p(32, 60).dx, p(32, 60).dy);
    } else {
      f..moveTo(p(4, 24).dx, p(4, 24).dy)..lineTo(p(60, 24).dx, p(60, 24).dy)
        ..moveTo(p(22, 8).dx, p(22, 8).dy)..lineTo(p(16, 24).dx, p(16, 24).dy)..lineTo(p(32, 56).dx, p(32, 56).dy)
        ..moveTo(p(42, 8).dx, p(42, 8).dy)..lineTo(p(48, 24).dx, p(48, 24).dy)..lineTo(p(32, 56).dx, p(32, 56).dy);
    }
    canvas.drawPath(f, line);
    final top = Path();
    if (ruby) {
      top..moveTo(p(32, 4).dx, p(32, 4).dy)..lineTo(p(56, 18).dx, p(56, 18).dy)..lineTo(p(32, 32).dx, p(32, 32).dy)..lineTo(p(8, 18).dx, p(8, 18).dy)..close();
    } else {
      top..moveTo(p(16, 8).dx, p(16, 8).dy)..lineTo(p(48, 8).dx, p(48, 8).dy)..lineTo(p(42, 24).dx, p(42, 24).dy)..lineTo(p(22, 24).dx, p(22, 24).dy)..close();
    }
    canvas.drawPath(top, Paint()..color = Colors.white.withValues(alpha: 0.32));
    canvas.drawLine(p(13, 21), p(18, 13), Paint()..color = Colors.white..strokeWidth = w * 0.04..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _Facet o) => false;
}
