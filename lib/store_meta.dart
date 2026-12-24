import 'package:flutter/material.dart';

// مولّد من صور المتجر: أبعاد الدخوليات وثقوب الإطارات (لا تُعدَّل يدوياً)

const Map<String, double> kStoreFrameHole = {
  'f_c1': 0.591,
  'f_c2': 0.584,
  'f_c3': 0.582,
  'f_c4': 0.608,
  'f_c5': 0.529,
  'f_r1': 0.598,
  'f_r2': 0.565,
  'f_r3': 0.645,
  'f_r4': 0.583,
  'f_r5': 0.63,
  'f_r6': 0.622,
  'f_r7': 0.54,
  'f_r8': 0.553,
  'f_r9': 0.532,
  'f_r10': 0.571,
  'f_e1': 0.599,
  'f_e2': 0.603,
  'f_e3': 0.573,
  'f_e4': 0.537,
  'f_e5': 0.547,
  'f_e6': 0.595,
  'f_e7': 0.522,
  'f_e8': 0.56,
  'f_e9': 0.588,
  'f_e10': 0.561,
  'f_l1': 0.546,
  'f_l2': 0.586,
  'f_l3': 0.606,
  'f_l4': 0.539,
  'f_l5': 0.528,
};

/// (نسبة العرض/الارتفاع، يسار الاسم، يمين الاسم، أعلى الاسم، أسفل الاسم) كنسب
const Map<String, (double, double, double, double, double)> kStoreEntry = {
  'e_c1': (5.5278, 0.3468, 0.8023, 0.3658, 0.7176),
  'e_c2': (5.443, 0.3285, 0.7936, 0.3356, 0.6779),
  'e_c3': (5.4759, 0.3468, 0.8031, 0.3586, 0.7103),
  'e_c4': (5.4257, 0.3327, 0.8068, 0.3716, 0.7162),
  'e_c5': (5.6434, 0.3321, 0.8067, 0.3357, 0.6993),
  'e_c6': (5.5379, 0.3308, 0.7962, 0.3655, 0.7172),
  'e_c7': (5.0692, 0.34, 0.7965, 0.3836, 0.7044),
  'e_c8': (5.4863, 0.329, 0.7971, 0.3246, 0.6781),
  'e_c9': (5.6857, 0.3276, 0.7943, 0.3143, 0.6857),
  'e_c10': (5.1026, 0.3316, 0.7953, 0.3846, 0.7115),
  'e_e1': (3.8168, 0.32, 0.798, 0.2775, 0.6545),
  'e_e2': (3.9577, 0.3965, 0.7947, 0.254, 0.619),
  'e_e3': (3.9011, 0.3399, 0.7899, 0.3956, 0.7363),
  'e_e4': (4.0056, 0.3491, 0.7771, 0.2472, 0.6461),
  'e_l1': (4.0503, 0.3068, 0.7911, 0.3799, 0.648),
  'e_l2': (4.0442, 0.3032, 0.7866, 0.2652, 0.7072),
  'e_l3': (3.6029, 0.3186, 0.7984, 0.2941, 0.6422),
  'e_l4': (3.5949, 0.3361, 0.7609, 0.4615, 0.6769),
  'e_l5': (3.7394, 0.3066, 0.7775, 0.3085, 0.6853),
  'e_l6': (4.0, 0.3052, 0.7737, 0.2686, 0.6857),
};


/// دخوليات حركية (SVGA) تظهر بملء الشاشة: كود المتجر -> ملف SVGA داخل التطبيق
const Map<String, String> kStoreEntrySvga = {
  'e_fx_heart': 'asset:heartbeat.svga',
  'e_fx_rose': 'asset:rose.svga',
  'e_fx_pumpkin': 'asset:halloween.svga',
  'e_fx_rocket': 'asset:rocket.svga',
  'e_fx_angel': 'asset:angel.svga',
  'e_fx_car': 'asset:posche.svga',
  'e_fx_king': 'asset:kingset.svga',
};

/// دخوليات VIP4 وما فوق: حركية بملء الشاشة (مستوى VIP ← ملف SVGA داخل التطبيق)
const Map<int, String> kVipEntrySvga = {
  4: 'asset:vip4_entry.svga',
  5: 'asset:vip5_entry.svga',
  6: 'asset:vip6_entry.svga',
};

/// فقاعات الدردشة: (لون البداية، لون النهاية، لون النص، لون الإطار أو null)
const Map<String, (Color, Color, Color, Color?)> kBubbles = {
  'b_gold': (Color(0xFFF59E0B), Color(0xFFFDE68A), Color(0xFF1F2937), null),
  'b_rose': (Color(0xFFEC4899), Color(0xFFF9A8D4), Colors.white, null),
  'b_sea': (Color(0xFF0EA5E9), Color(0xFF67E8F9), Color(0xFF0B2545), null),
  'b_mint': (Color(0xFF10B981), Color(0xFF6EE7B7), Color(0xFF064E3B), null),
  'b_violet': (Color(0xFF7C3AED), Color(0xFFC4B5FD), Colors.white, null),
  'b_night': (Color(0xFF1E1B4B), Color(0xFF4338CA), Colors.white, null),
  'b_fire': (Color(0xFFEF4444), Color(0xFFF59E0B), Colors.white, null),
  'b_royal': (Color(0xFF3B0764), Color(0xFF6D28D9), Color(0xFFFDE68A), Color(0xFFFACC15)),
  'b_galaxy': (Color(0xFF0F172A), Color(0xFF7E22CE), Colors.white, Color(0xFF67E8F9)),
};

/// الفقاعة نفسها حول محتوى (نص الرسالة أو المعاينة).
Widget chatBubble(String? code, Widget child) {
  final b = code == null ? null : kBubbles[code];
  if (b == null) return child;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      gradient: LinearGradient(begin: Alignment.centerRight, end: Alignment.centerLeft, colors: [b.$1, b.$2]),
      borderRadius: BorderRadius.circular(16),
      border: b.$4 == null ? null : Border.all(color: b.$4!, width: 1.6),
    ),
    child: DefaultTextStyle.merge(style: TextStyle(color: b.$3), child: child),
  );
}
