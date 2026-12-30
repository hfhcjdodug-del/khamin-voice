import 'package:flutter/material.dart';

import 'anim_frame_studio_screen.dart';
import 'celebrate_studio_screen.dart';
import 'emoji_studio_screen.dart';
import 'entry_tune_screen.dart';
import 'farm_admin_screen.dart';
import 'frame_tune_screen.dart';
import 'fx_studio_screen.dart';
import 'gift_sim_screen.dart';
import 'rocket_sim_screen.dart';

typedef _S = (IconData, String, String, Widget Function());

/// مركز الاستوديوهات: خريطة كل أدوات التصميم في مكان واحد.
class StudiosHubScreen extends StatelessWidget {
  const StudiosHubScreen({super.key});

  static final List<(String, Color, List<_S>)> _map = [
    ('🖼️ الإطارات', const Color(0xFF7C3AED), [
      (Icons.auto_awesome_motion_rounded, 'الإطارات المتحركة', 'رفع وقص ونشر، أماكن الظهور والمدد والأسعار والمنح', () => const AnimFrameStudioScreen()),
      (Icons.tune_rounded, 'ضبط الإطارات الحالية', 'المتجر وVIP والشرف وSuper Admin وموجات الصوت', () => const FrameTuneListScreen()),
    ]),
    ('🎁 الهدايا', const Color(0xFFDB2777), [
      (Icons.card_giftcard_rounded, 'استوديو الهدايا', 'الأغلفة والأسعار ورفع الحركة المجسمة وضبطها', () => const GiftSimListScreen()),
    ]),
    ('🎬 الدخوليات والتأثيرات', const Color(0xFF0891B2), [
      (Icons.movie_creation_rounded, 'استوديو التأثيرات', 'دخوليات ومظاهر SVGA', () => const FxStudioScreen()),
      (Icons.badge_rounded, 'اسم الدخوليات', 'مكان الاسم وحجمه ولونه داخل الدخولية', () => const EntryTuneListScreen()),
      (Icons.rocket_launch_rounded, 'الصواريخ', 'محاكي الصواريخ ومواضعها', () => const RocketSimScreen()),
    ]),
    ('🎉 الإيموجي والألعاب', const Color(0xFFD97706), [
      (Icons.emoji_emotions_rounded, 'الإيموجي والألعاب والسحر', 'الخانات المتحركة والنرد وحجر ورقة مقص مع التسعير', () => const EmojiStudioScreen()),
      (Icons.agriculture_rounded, 'المزرعة', 'إعدادات اللعبة ووضع المضيف', () => Scaffold(appBar: AppBar(title: const Text('المزرعة')), body: const FarmAdminTab())),
    ]),
    ('📣 التهنئة والإعلانات', const Color(0xFF16A34A), [
      (Icons.celebration_rounded, 'استوديو التهنئة', 'المستوى والشرف وVIP وSuper Admin وفوز المزرعة', () => const CelebrateStudioScreen()),
    ]),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('مركز الاستوديوهات', style: TextStyle(fontWeight: FontWeight.w900))),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          for (final (title, color, items) in _map) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
              child: Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: color)),
            ),
            for (final (icon, name, desc, open) in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: color.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(16),
                  child: ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: color.withValues(alpha: 0.35))),
                    leading: CircleAvatar(backgroundColor: color, child: Icon(icon, color: Colors.white)),
                    title: Text(name, style: const TextStyle(fontWeight: FontWeight.w900)),
                    subtitle: Text(desc, style: const TextStyle(fontSize: 12)),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => open())),
                  ),
                ),
              ),
          ],
          const SizedBox(height: 20),
        ]),
      );
}
