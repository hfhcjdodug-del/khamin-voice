import 'package:flutter/material.dart';

import '../entry_tune.dart';
import '../fx_slots.dart';
import '../svga.dart';

/// شارة VIP6 المتحركة باسم المستخدم داخلها. لا تظهر لمن مستواه الفعلي أقل من 6.
/// الملف المضمّن: الاسم يُرسم في خانة طبقة «Admin» الأصلية (بدون طبقة اللمعان الكريمية).
/// إن رُفعت شارة بديلة من الاستوديو فالاسم يوضع حسب ضبط المحاكاة (namebadge:vip6).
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
    final s = FxSlots.active('namebadge:vip6');
    if (s != null && (s.w ?? 0) > 0 && (s.h ?? 0) > 0) {
      return SizedBox(
        width: height * s.w! / s.h!,
        height: height,
        child: SvgaView(
          key: ValueKey(s.url),
          src: s.url!,
          loop: true,
          overlay: (r) => entryNameOverlay(r, EntryTune.of('namebadge:vip6'), name),
        ),
      );
    }
    return SizedBox(
      width: height * ratio,
      height: height,
      child: SvgaView(
        src: 'asset:vip6_badge.svga',
        loop: true,
        slotKey: 'img_117',
        hideKeys: const {'img_187'},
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
