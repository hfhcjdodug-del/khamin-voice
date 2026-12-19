import 'dart:math' as math;
import 'package:flutter/material.dart';

const _actColors = [
  Color(0xFF9CA3AF), Color(0xFF60A5FA), Color(0xFF34D399), Color(0xFFFBBF24), Color(0xFFF97316),
  Color(0xFFEF4444), Color(0xFFA855F7), Color(0xFFEC4899), Color(0xFF22D3EE), Color(0xFFFFD700),
];

Color actColor(int lvl) => _actColors[(lvl.clamp(1, 10)) - 1];

/// شارة مستوى النشاط. إذا وُجد الملف assets/family/activity/lvN.webp يُستخدم
/// بدل الشكل المرسوم (بدون تغيير كود).
class ActivityLevelBadge extends StatelessWidget {
  final int lvl;
  final double size;
  const ActivityLevelBadge({super.key, required this.lvl, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final l = lvl.clamp(1, 10);
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        'assets/family/activity/lv$l.webp',
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => CustomPaint(painter: _HexPainter(l), child: Center(
          child: Text('$l', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: size * 0.38,
              shadows: const [Shadow(color: Colors.black38, blurRadius: 2)])),
        )),
      ),
    );
  }
}

class _HexPainter extends CustomPainter {
  final int l;
  _HexPainter(this.l);

  Path _hex(Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 6; i++) {
      final a = math.pi / 6 + i * math.pi / 3;
      final pt = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final r = s.width / 2 * 0.95;
    final col = actColor(l);
    canvas.drawPath(_hex(c, r), Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color.lerp(col, Colors.white, .45)!, col, Color.lerp(col, Colors.black, .35)!]).createShader(Offset.zero & s));
    canvas.drawPath(_hex(c, r * .82), Paint()..style = PaintingStyle.stroke..strokeWidth = s.width * .04..color = Colors.white.withOpacity(.75));
    if (l >= 6) {
      for (var i = 0; i < (l - 5); i++) {
        final x = c.dx + (i - (l - 6) / 2) * s.width * .13;
        canvas.drawCircle(Offset(x, s.height * .86), s.width * .035, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(_HexPainter o) => o.l != l;
}
