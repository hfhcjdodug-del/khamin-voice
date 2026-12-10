import 'dart:async';

import 'package:flutter/material.dart';

import 'honor_frames_meta.dart';
import 'main.dart';

/// مستوى الشرف: 10 رتب × 4 درجات = 40 مستوى، تُحسب من نقاط الدعم والنشاط.
class HonorTier {
  final String key, name;
  final Color color;
  const HonorTier(this.key, this.name, this.color);
}

const kHonorTiers = <HonorTier>[
  HonorTier('iron', 'الحديدي', Color(0xFF64748B)),
  HonorTier('bronze', 'البرونزي', Color(0xFFEA580C)),
  HonorTier('silver', 'الفضي', Color(0xFF3B82F6)),
  HonorTier('gold', 'الذهبي', Color(0xFFF59E0B)),
  HonorTier('goldpurple', 'الذهبي البنفسجي', Color(0xFF8B5CF6)),
  HonorTier('platinum', 'البلاتيني', Color(0xFF06B6D4)),
  HonorTier('diamond', 'الألماسي', Color(0xFF2563EB)),
  HonorTier('royal', 'الملكي', Color(0xFFD97706)),
  HonorTier('legend', 'الأسطوري', Color(0xFFEF4444)),
  HonorTier('united', 'الأسطوري المتحد', Color(0xFFDC2626)),
];

const kHonorPeak = 1000000;
const _roman = ['I', 'II', 'III', 'IV'];

/// النقاط المطلوبة للوصول إلى المستوى i (0..39).
int honorThreshold(int i) => i == 0 ? 5000 : 25000 * i;

String fmtNum(num n) {
  final s = n.toInt().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

class HonorInfo {
  final int pts;
  final int idx; // -1 = غير مصنّف
  const HonorInfo(this.pts, this.idx);

  bool get ranked => idx >= 0;
  bool get isTop => idx >= 39;
  int get tier => idx < 0 ? 0 : idx ~/ 4;
  int get sub => idx < 0 ? 0 : idx % 4;
  String get name => idx < 0 ? 'غير مصنّف' : '${kHonorTiers[tier].name} ${_roman[sub]}';
  Color get color => kHonorTiers[tier].color;
  int get curAt => idx < 0 ? 0 : honorThreshold(idx);
  int get nextAt => isTop ? kHonorPeak : honorThreshold(idx + 1);
  int get remaining => (nextAt - pts).clamp(0, kHonorPeak);
  double get progress => pts >= kHonorPeak ? 1 : ((pts - curAt) / (nextAt - curAt)).clamp(0.0, 1.0);
  String get nextName => isTop ? 'القمة النهائية' : _nameOf(idx + 1);
}

String _nameOf(int i) => '${kHonorTiers[i ~/ 4].name} ${_roman[i % 4]}';

HonorInfo honorOf(int pts) {
  var idx = -1;
  for (var i = 0; i < 40; i++) {
    if (pts >= honorThreshold(i)) idx = i;
  }
  return HonorInfo(pts, idx);
}

Future<int> fetchHonor(String uid) async {
  try {
    final r = await supa.rpc('honor_of', params: {'p_id': uid});
    return (r as num?)?.toInt() ?? 0;
  } catch (_) {
    return 0;
  }
}

/// عدّاد النشاط: دقيقة فعلية داخل التطبيق = نداء للخادم (الحد 10 نقاط يومياً).
class HonorTicker {
  static Timer? _t;
  static void start() {
    if (_t != null) return;
    _t = Timer.periodic(const Duration(minutes: 1), (_) async {
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
      try {
        await supa.rpc('honor_tick');
      } catch (_) {}
    });
  }

  static void stop() {
    _t?.cancel();
    _t = null;
  }
}

class HonorBadge extends StatelessWidget {
  final int idx;
  final double size;
  final bool locked;
  const HonorBadge({super.key, required this.idx, this.size = 64, this.locked = false});

  @override
  Widget build(BuildContext context) {
    final i = idx < 0 ? 0 : idx;
    Widget img = Image.asset('assets/honor/${kHonorTiers[i ~/ 4].key}${i % 4 + 1}.png',
        width: size * 1.25, height: size, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
    if (idx < 0 || locked) {
      img = Opacity(
        opacity: idx < 0 ? 0.35 : 0.45,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            0.2126, 0.7152, 0.0722, 0, 0, //
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0, 0, 0, 1, 0,
          ]),
          child: img,
        ),
      );
    }
    return SizedBox(width: size * 1.25, height: size, child: img);
  }
}

/// الشارة مع شريط التقدم (رمادي + برتقالي) — تفتح قائمة الرتب عند الضغط.
class HonorStrip extends StatelessWidget {
  final int pts;
  const HonorStrip({super.key, required this.pts});

  @override
  Widget build(BuildContext context) {
    final h = honorOf(pts);
    return GestureDetector(
      onTap: () => showHonorSheet(context, pts),
      child: SizedBox(
        width: 92,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          HonorBadge(idx: h.idx, size: 60),
          const SizedBox(height: 3),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Stack(children: [
              Container(height: 5, color: const Color(0xFFD9DCE3)),
              FractionallySizedBox(
                widthFactor: h.progress == 0 ? 0.02 : h.progress,
                child: Container(height: 5, color: const Color(0xFFF59E0B)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

const _ink = Color(0xFF1F2937);
const _soft = Color(0xFF6B7280);

Future<void> showHonorSheet(BuildContext context, int pts) {
  final h = honorOf(pts);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: Colors.black54,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (c) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (c, sc) => DefaultTextStyle.merge(
        style: const TextStyle(color: _ink),
        child: ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16, 10, 16, 28), children: [
          Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: const Color(0xFFD1D5DB), borderRadius: BorderRadius.circular(3)))),
          const SizedBox(height: 14),
          _headerCard(h),
          const SizedBox(height: 16),
          for (var t = 0; t < kHonorTiers.length; t++) _tierCard(t, h),
          const SizedBox(height: 6),
          _howCard(),
        ]),
      ),
    ),
  );
}

Widget _headerCard(HonorInfo h) {
  final col = h.color;
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [col.withValues(alpha: 0.95), col.withValues(alpha: 0.55)]),
      boxShadow: [BoxShadow(color: col.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6))],
    ),
    child: Column(children: [
      Row(children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(18)),
          child: HonorBadge(idx: h.idx, size: 86),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('مستوى الشرف', style: TextStyle(color: Colors.white70, fontSize: 12)),
            Text(h.name, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text('نقاطك: ${fmtNum(h.pts)}', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
          ]),
        ),
      ]),
      const SizedBox(height: 14),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Stack(children: [
          Container(height: 10, color: Colors.white.withValues(alpha: 0.3)),
          FractionallySizedBox(widthFactor: h.progress == 0 ? 0.02 : h.progress, child: Container(height: 10, color: Colors.white)),
        ]),
      ),
      const SizedBox(height: 8),
      Text(
        h.isTop && h.pts >= kHonorPeak
            ? 'وصلت إلى القمة النهائية 👑'
            : (h.ranked
                ? 'تبقّى ${fmtNum(h.remaining)} نقطة للوصول إلى ${h.nextName}'
                : 'تبقّى ${fmtNum(h.remaining)} نقطة لتدخل أول رتبة (${h.nextName})'),
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
      ),
    ]),
  );
}

Widget _tierCard(int t, HonorInfo h) {
  final tier = kHonorTiers[t];
  final current = h.ranked && h.tier == t;
  return Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
    decoration: BoxDecoration(
      color: tier.color.withValues(alpha: current ? 0.12 : 0.06),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: tier.color.withValues(alpha: current ? 0.9 : 0.25), width: current ? 2 : 1),
    ),
    child: Column(children: [
      Row(children: [
        Container(width: 6, height: 20, decoration: BoxDecoration(color: tier.color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 8),
        Text('الرتبة ${tier.name}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: tier.color)),
        const Spacer(),
        if (current)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(color: tier.color, borderRadius: BorderRadius.circular(10)),
            child: const Text('رتبتك', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
          ),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        for (var s = 0; s < 4; s++) Expanded(child: _levelCell(t * 4 + s, h)),
      ]),
    ]),
  );
}

/// معاينة إطار درجة محددة حول صورة رمزية (لعرض الرتب بإطاراتها).
class HonorFramePreview extends StatelessWidget {
  final int idx;
  final double size;
  const HonorFramePreview({super.key, required this.idx, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final key = '${kHonorTiers[idx ~/ 4].key}${idx % 4 + 1}';
    final m = kHonorFrame[key];
    final photo = Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE5E7EB)),
      child: Icon(Icons.person_rounded, size: size * 0.7, color: const Color(0xFF9CA3AF)),
    );
    if (m == null) return SizedBox(width: size, height: size, child: photo);
    final side = size / (m[0] * 1.06);
    final h = side * m[3];
    return SizedBox(
      width: side,
      height: h,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(left: m[1] * side - size / 2, top: m[2] * h - size / 2, child: photo),
        Positioned.fill(child: Image.asset('assets/honor_frames/$key.png', fit: BoxFit.fill)),
      ]),
    );
  }
}

Widget _levelCell(int i, HonorInfo h) {
  final reached = h.idx >= i;
  final here = h.idx == i;
  final col = kHonorTiers[i ~/ 4].color;
  return Column(mainAxisSize: MainAxisSize.min, children: [
    Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
      Container(
        padding: const EdgeInsets.all(2),
        decoration: here ? BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: col.withValues(alpha: 0.6), blurRadius: 18)]) : null,
        child: HonorBadge(idx: i, size: 40),
      ),
      if (reached && !here)
        const PositionedDirectional(
            end: -2, top: -2, child: CircleAvatar(radius: 8, backgroundColor: Color(0xFF16A34A), child: Icon(Icons.check_rounded, size: 11, color: Colors.white))),
    ]),
    const SizedBox(height: 6),
    SizedBox(height: 66, child: Center(child: HonorFramePreview(idx: i, size: 30))),
    const SizedBox(height: 2),
    Text(_roman[i % 4], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
    Text(fmtNum(honorThreshold(i)), style: const TextStyle(fontSize: 10.5, color: _soft, fontWeight: FontWeight.w700)),
  ]);
}

Widget _howCard() {
  Widget row(IconData i, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, size: 20, color: const Color(0xFF7C3AED)),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: const TextStyle(fontSize: 13, height: 1.5))),
        ]),
      );
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: const Color(0xFFF4F6FB), borderRadius: BorderRadius.circular(18)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('كيف أجمع النقاط؟', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
      const SizedBox(height: 6),
      row(Icons.card_giftcard_rounded, 'دعم المستخدمين بالهدايا: كل ماسة تدعم بها = نقطة (100 ماسة = 100 نقطة).'),
      row(Icons.timer_outlined, 'التفاعل داخل التطبيق: كل ساعة = نقطة، وحتى 10 نقاط يومياً (10 ساعات).'),
      row(Icons.task_alt_rounded, 'المهام: ستُضاف قريباً وتمنح نقاطاً إضافية.'),
    ]),
  );
}

/// بطاقة الشرف داخل تبويب الشرف في الملف الشخصي.
class HonorSummary extends StatelessWidget {
  final int pts;
  const HonorSummary({super.key, required this.pts});

  @override
  Widget build(BuildContext context) {
    final h = honorOf(pts);
    return GestureDetector(
      onTap: () => showHonorSheet(context, pts),
      child: Stack(children: [
        _headerCard(h),
        PositionedDirectional(
          end: 12,
          top: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(10)),
            child: const Text('كل الرتب ›', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        ),
      ]),
    );
  }
}
