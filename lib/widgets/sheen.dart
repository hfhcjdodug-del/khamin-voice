import 'package:flutter/material.dart';

/// لمعان متحرك يمرّ فوق الصورة (إطار/دخولية/شارة) ويحترم شفافيتها.
/// كلما ارتفع [level] زاد اللمعان قوةً وسرعةً.
class Sheen extends StatefulWidget {
  final Widget child;
  final int level; // 1..6
  const Sheen({super.key, required this.child, this.level = 1});

  @override
  State<Sheen> createState() => _SheenState();
}

class _SheenState extends State<Sheen> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  Duration get _dur => Duration(milliseconds: 3600 - widget.level.clamp(1, 6) * 280);

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: _dur)..repeat();
  }

  @override
  void didUpdateWidget(covariant Sheen old) {
    super.didUpdateWidget(old);
    if (old.level != widget.level) {
      _c.duration = _dur;
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.level.clamp(1, 6);
    final a = 0.30 + l * 0.08; // قوة اللمعان
    final tint = l >= 5 ? const Color(0xFFFFF3B0) : Colors.white;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) {
        // الشريط يعبر من خارج اليسار إلى خارج اليمين ثم يستريح قليلاً
        final t = (_c.value * 1.35).clamp(0.0, 1.0);
        final x = -0.6 + t * 2.2;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) => LinearGradient(
            begin: const Alignment(-1, -0.6),
            end: const Alignment(1, 0.6),
            colors: [
              tint.withValues(alpha: 0),
              tint.withValues(alpha: a),
              tint.withValues(alpha: 0),
            ],
            stops: [
              (x - 0.18).clamp(0.0, 1.0),
              x.clamp(0.0, 1.0),
              (x + 0.18).clamp(0.0, 1.0),
            ],
          ).createShader(r),
          child: child,
        );
      },
    );
  }
}
