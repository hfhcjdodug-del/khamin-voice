import 'package:flutter/material.dart';

import '../svga.dart';

/// شارة VIP6 المتحركة باسم المستخدم داخلها. لا تظهر لمن مستواه الفعلي أقل من 6.
/// الاسم يُرسم وقت العرض في خانة طبقة «Admin» الأصلية، فلا حاجة لملف لكل مستخدم.
/// نسبة الشارة 310×68 ثابتة؛ المستدعي يحدد الارتفاع فقط.
class VipNameBadge extends StatelessWidget {
  final int level;
  final String name;
  final double height;
  const VipNameBadge({super.key, required this.level, required this.name, this.height = 34});

  static const int minLevel = 6;
  static const double ratio = 310 / 68;

  @override
  Widget build(BuildContext context) {
    if (level < minLevel || name.trim().isEmpty) return const SizedBox.shrink();
    return SizedBox(
      width: height * ratio,
      height: height,
      child: SvgaView(
        src: 'asset:vip6_badge.svga',
        loop: true,
        slotKey: 'img_117',
        slotText: name,
        slotStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 15,
          shadows: [Shadow(color: Color(0xFF3A0000), blurRadius: 3), Shadow(color: Color(0xCC000000), blurRadius: 2, offset: Offset(0, 1))],
        ),
      ),
    );
  }
}
