import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../main.dart';
import '../screens/family_screen.dart' show FamilyPage;

/// ألوان مستويات العائلات (للتوهج والتمييز فقط؛ الشارات نفسها صور جاهزة).
Color famTierColor(String tier) {
  switch (tier) {
    case 'bronze':
      return const Color(0xFFCD7F32);
    case 'silver':
      return const Color(0xFF7FA8FF);
    case 'gold':
      return const Color(0xFFFFC83D);
    case 'platinum':
      return const Color(0xFF9FC5FF);
    case 'diamond':
      return const Color(0xFF3FA0FF);
    case 'king':
      return const Color(0xFFFF4B4B);
    case 'legend':
      return const Color(0xFFFF7A1A);
  }
  return const Color(0xFF9CA3AF);
}

const famTierNames = {
  'bronze': 'البرونز',
  'silver': 'الفضة',
  'gold': 'الذهب',
  'platinum': 'البلاتينيوم',
  'diamond': 'الماس',
  'king': 'الملك',
  'legend': 'الأسطورة',
};

/// رتبة العائلة (1..22) ← (المستوى، الرتبة الفرعية) كما في جدول family_levels.
(String, String) famTierSub(int rank) {
  const tiers = ['bronze', 'silver', 'gold', 'platinum', 'diamond', 'king', 'legend'];
  final r = rank.clamp(1, 22);
  if (r == 22) return ('legend', 'x');
  return (tiers[(r - 1) ~/ 3], '${(r - 1) % 3 + 1}');
}

String famAsset(String kind, String tier, String sub) => 'assets/family/$kind/${tier}_$sub.webp';

/// نبض توهج خفيف خلف شارات المستويات العليا.
class FamilyGlow extends StatefulWidget {
  final Widget child;
  final Color color;
  final bool on;
  final BorderRadius radius;
  const FamilyGlow({super.key, required this.child, required this.color, this.on = true, this.radius = const BorderRadius.all(Radius.circular(20))});
  @override
  State<FamilyGlow> createState() => _FamilyGlowState();
}

class _FamilyGlowState extends State<FamilyGlow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.on) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: widget.radius,
          boxShadow: [BoxShadow(color: widget.color.withValues(alpha: 0.18 + 0.30 * _c.value), blurRadius: 10 + 16 * _c.value, spreadRadius: 0.5)],
        ),
        child: child,
      ),
    );
  }
}

/// شارة مستوى العائلة (الدرع الكبير) — صور جاهزة من مجلد «شكل مستوى العائلة».
/// تتبدل بحركة خفيفة عند تغيّر المستوى.
class FamilyLevelBadge extends StatelessWidget {
  final String tier;
  final String sub;
  final double size;
  final bool glow;
  final bool animate;
  const FamilyLevelBadge({super.key, required this.tier, required this.sub, this.size = 120, this.glow = false, this.animate = true});

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(famAsset('level', tier, sub), height: size, fit: BoxFit.contain, filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => SizedBox(height: size, width: size));
    final body = glow
        ? Stack(alignment: Alignment.center, children: [
            FamilyGlow(color: famTierColor(tier), radius: BorderRadius.circular(size), child: SizedBox(width: size * 0.7, height: size * 0.7)),
            img,
          ])
        : img;
    if (!animate) return body;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 650),
      switchInCurve: Curves.easeOutBack,
      transitionBuilder: (child, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.7, end: 1.0).animate(a), child: child)),
      child: KeyedSubtree(key: ValueKey('$tier$sub'), child: body),
    );
  }
}

/// شارة العضو (الشريط الأفقي) مع اسم العائلة داخل الشريط — من مجلد «شارات العضو».
class FamilyMemberStrip extends StatelessWidget {
  final String tier;
  final String sub;
  final String familyName;
  final double height;
  final bool glow;
  const FamilyMemberStrip({super.key, required this.tier, required this.sub, required this.familyName, this.height = 34, this.glow = false});

  @override
  Widget build(BuildContext context) {
    final strip = SizedBox(
      height: height,
      child: Stack(children: [
        Image.asset(famAsset('member', tier, sub), height: height, fit: BoxFit.contain, filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => SizedBox(height: height, width: height * 2.66)),
        Positioned.fill(
          child: LayoutBuilder(
            builder: (_, c) => Padding(
              padding: EdgeInsets.only(left: c.maxWidth * 0.07, right: c.maxWidth * 0.31, top: height * 0.16, bottom: height * 0.16),
              child: Align(
                alignment: const Alignment(0, -0.12),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Stack(children: [
                    Text(familyName,
                        maxLines: 1,
                        textDirection: TextDirection.rtl,
                        strutStyle: const StrutStyle(height: 1.0, forceStrutHeight: true, leading: 0),
                        style: GoogleFonts.tajawal(
                          height: 1.0,
                          fontWeight: FontWeight.w900,
                          fontSize: height * 0.42,
                          foreground: Paint()
                            ..style = PaintingStyle.stroke
                            ..strokeWidth = height * 0.085
                            ..strokeJoin = StrokeJoin.round
                            ..color = const Color(0xE6240E00),
                        )),
                    Text(familyName,
                        maxLines: 1,
                        textDirection: TextDirection.rtl,
                        strutStyle: const StrutStyle(height: 1.0, forceStrutHeight: true, leading: 0),
                        style: GoogleFonts.tajawal(
                          height: 1.0,
                          fontWeight: FontWeight.w900,
                          fontSize: height * 0.42,
                          color: const Color(0xFFFFF6D8),
                        )),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
    if (!glow) return strip;
    return FamilyGlow(color: famTierColor(tier), radius: BorderRadius.circular(height / 2), child: strip);
  }
}

final Map<String, Map<String, dynamic>?> _famBadgeCache = {};

/// تحمّل شارة عائلة المستخدم الحالية (بحسب عضويته الآن) وتعرضها؛ لا تعرض شيئاً إن لم يكن في عائلة.
class UserFamilyStrip extends StatefulWidget {
  final String userId;
  final double height;
  const UserFamilyStrip({super.key, required this.userId, this.height = 38});
  @override
  State<UserFamilyStrip> createState() => _UserFamilyStripState();
}

class _UserFamilyStripState extends State<UserFamilyStrip> {
  Map<String, dynamic>? _b;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('user_family_badge', params: {'p_user': widget.userId});
      final m = r is Map ? Map<String, dynamic>.from(r) : null;
      _famBadgeCache[widget.userId] = m;
      if (mounted) setState(() {
        _b = m;
        _done = true;
      });
    } catch (_) {
      if (mounted) setState(() {
        _b = _famBadgeCache[widget.userId];
        _done = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _b ?? (_done ? null : _famBadgeCache[widget.userId]);
    if (b == null) return const SizedBox.shrink();
    final fid = b['family_id'] as String?;
    final strip = FamilyMemberStrip(
      tier: b['tier'] as String,
      sub: b['sub'] as String,
      familyName: b['name'] as String,
      height: widget.height,
      glow: b['glow'] == true,
    );
    if (fid == null) return strip;
    // النقر على شارة العائلة يفتح صفحة عائلة هذا المستخدم
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FamilyPage(familyId: fid))),
      child: strip,
    );
  }
}

/// شارة عائلة من بيانات صف الملف (fam_rank / fam_name) بدون استدعاء إضافي للخادم.
class FamilyStripFromRow extends StatelessWidget {
  final Map? row;
  final double height;
  const FamilyStripFromRow({super.key, required this.row, this.height = 24});
  @override
  Widget build(BuildContext context) {
    final r = (row?['fam_rank'] as num?)?.toInt();
    final n = row?['fam_name'] as String?;
    if (r == null || n == null || n.isEmpty) return const SizedBox.shrink();
    final (t, sub) = famTierSub(r);
    return FamilyMemberStrip(tier: t, sub: sub, familyName: n, height: height, glow: r >= 13);
  }
}
