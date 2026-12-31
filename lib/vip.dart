import 'flavor.dart';
import 'widgets/net_image.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'level.dart';
import 'main.dart';
import 'screens/vip_tools.dart';
import 'screens/family_affairs.dart';
import 'screens/vip_unban_screen.dart';
import 'shop_screen.dart';
import 'theme.dart';
import 'widgets/sheen.dart';
import 'widgets/gem_icon.dart';
import 'widgets/vip_name_badge.dart';
import 'widgets/vip_entry_preview.dart';
import 'store_meta.dart';
import 'fx_slots.dart';
import 'super_admin.dart';
import 'svga.dart';
import 'screens/anim_frames_screen.dart';

// ============================================================================
// مستويات VIP (تزداد تلقائياً بحسب الشحن خلال الشهر — لا تُشترى مباشرة)
// الألوان فاتحة فقط: فضي، برونزي، ذهبي، وردي، فيروزي، سيادة (ذهب + وردي)
// ============================================================================

class VipFeature {
  final String text;
  final bool soon; // لم تُفعّل بعد في التطبيق
  const VipFeature(this.text, {this.soon = true});
}

class VipTier {
  final int level;
  final String name;
  final String subtitle;
  final int need; // مجموع الشحن المطلوب خلال الشهر (جوهرة)
  final int? points; // null = مفتوحة
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color badgeBg;
  final Color badgeText;
  final List<VipFeature> features;

  const VipTier({
    required this.level,
    required this.name,
    required this.subtitle,
    required this.need,
    required this.points,
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.badgeBg,
    required this.badgeText,
    required this.features,
  });
}

const List<VipTier> kVipTiers = [
  VipTier(
    level: 1,
    name: 'الوسام الفضي',
    subtitle: 'بداية الامتيازات',
    need: 550,
    points: 200,
    primary: Color(0xFFB8C2D0),
    secondary: Color(0xFF8B97A8),
    accent: Color(0xFFFFFFFF),
    badgeBg: Color(0xFFEEF2F7),
    badgeText: Color(0xFF475569),
    features: [
      VipFeature('وضع صورة متحركة للملف الشخصي', soon: false),
      VipFeature('فك الحظر عن المستخدمين برقم الـ ID: 200 نقطة شهرياً، وكل حساب يُفتح بـ 30 نقطة', soon: false),
    ],
  ),
  VipTier(
    level: 2,
    name: 'الوسام البرونزي',
    subtitle: 'موسيقى في ملفك',
    need: 1000,
    points: 400,
    primary: Color(0xFFD9A066),
    secondary: Color(0xFFB07A3F),
    accent: Color(0xFFFBE3C0),
    badgeBg: Color(0xFFFFF3E3),
    badgeText: Color(0xFF8A5A1F),
    features: [
      VipFeature('400 نقطة شهرياً', soon: false),
      VipFeature('موسيقى خاصة بك يسمعها كل من يزور ملفك الشخصي', soon: false),
      VipFeature('لقب «إداري» يظهر مطبوعاً في ملفك', soon: false),
    ],
  ),
  VipTier(
    level: 3,
    name: 'التاج الذهبي',
    subtitle: 'الصور والهدايا',
    need: 1500,
    points: 600,
    primary: Color(0xFFF5C542),
    secondary: Color(0xFFD9A21B),
    accent: Color(0xFFFFF3B0),
    badgeBg: Color(0xFFFFF8DC),
    badgeText: Color(0xFF8A6508),
    features: [
      VipFeature('600 نقطة شهرياً', soon: false),
      VipFeature('إرسال الصور في المحادثات الخاصة ولعبة التخمين والغرف', soon: false),
      VipFeature('هدية 500 جوهرة', soon: false),
    ],
  ),
  VipTier(
    level: 4,
    name: 'الوردي الملكي',
    subtitle: 'متجر الإطارات والـ ID المميز',
    need: 2000,
    points: 700,
    primary: Color(0xFFFF6B9D),
    secondary: Color(0xFFFF3B7F),
    accent: Color(0xFFFFD1E3),
    badgeBg: Color(0xFFFFEAF2),
    badgeText: Color(0xFFD6336C),
    features: [
      VipFeature('700 نقطة شهرياً', soon: false),
      VipFeature('رفع الأغاني في الغرف', soon: false),
      VipFeature('خانة «عرض إطار»: صمّم إطارات وبعها في المتجر بالجواهر', soon: false),
      VipFeature('ID مميز من 4 أرقام (مثل 1122)', soon: false),
    ],
  ),
  VipTier(
    level: 5,
    name: 'الفيروز الملكي',
    subtitle: 'نقاط وتواصل مفتوح',
    need: 10000,
    points: null,
    primary: Color(0xFF2DD4BF),
    secondary: Color(0xFF0EA5A4),
    accent: Color(0xFFCCFBF1),
    badgeBg: Color(0xFFE6FBF7),
    badgeText: Color(0xFF0F766E),
    features: [
      VipFeature('نقاط مفتوحة: فك حظر بلا حدود', soon: false),
      VipFeature('مكافأة 1500 جوهرة', soon: false),
      VipFeature('لقب إداري فخم في الملف الشخصي', soon: false),
      VipFeature('ID مميز من 3 أرقام (مثل 113)', soon: false),
    ],
  ),
  VipTier(
    level: 6,
    name: 'السيادة المطلقة',
    subtitle: 'أعلى المستويات',
    need: 20000,
    points: null,
    primary: Color(0xFFF5C542),
    secondary: Color(0xFFFF3B7F),
    accent: Color(0xFFFFF3B0),
    badgeBg: Color(0xFFFFF1D6),
    badgeText: Color(0xFF9A5B00),
    features: [
      VipFeature('نقاط مفتوحة', soon: false),
      VipFeature('ID مميز من رقمين (مثل 16 أو 22)', soon: false),
      VipFeature('فتح حسابات المحظورين حظراً عاماً (باند عام)', soon: false),
      VipFeature('شارة VIP6 المتحركة باسمك تظهر في ملفك الشخصي بجانب شارة العائلة', soon: false),
    ],
  ),
];

VipTier? vipTierOf(int level) =>
    level <= 0 ? null : kVipTiers[(level - 1).clamp(0, kVipTiers.length - 1)];

/// مستوى الـ VIP الفعّال لمستخدم (0 إذا انتهى اشتراكه)
int activeVipLevel(Map<String, dynamic> p, int level) {
  if (vipState(p) != 'active') return 0;
  return level <= 0 ? 1 : level;
}

String _n(int v) {
  final s = v.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

// ============================================================================
// الشارة الفخمة (مرسومة بالكود): درع معدني + تاج + أجنحة تزداد مع المستوى
// ============================================================================

class VipBadge extends StatefulWidget {
  final int level;
  final double height;
  final bool wings; // الأجنحة للمستوى 3 فأعلى
  final bool animate; // لمعان المستوى 6
  final bool tappable; // النقر يفتح صفحة VIP
  const VipBadge({super.key, required this.level, this.height = 30, this.wings = true, this.animate = false, this.tappable = false});

  @override
  State<VipBadge> createState() => _VipBadgeState();
}

class _VipBadgeState extends State<VipBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  bool get _anim => widget.animate && widget.level >= 5;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
    if (_anim) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant VipBadge old) {
    super.didUpdateWidget(old);
    if (_anim && !_c.isAnimating) {
      _c.repeat();
    } else if (!_anim && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.level < 1 || widget.level > 6) return const SizedBox.shrink();
    final s = FxSlots.active('badge:vip${widget.level}');
    final Widget w = (s != null && (s.w ?? 0) > 0 && (s.h ?? 0) > 0)
        ? SizedBox(width: widget.height * s.w! / s.h!, height: widget.height, child: IgnorePointer(child: SvgaView(src: s.url!, loop: true)))
        : Image.asset('assets/vip/badge_${widget.level}.png', height: widget.height, fit: BoxFit.contain);
    if (!widget.tappable) return w;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VipScreen())),
      child: w,
    );
  }
}

class _BadgePainter extends CustomPainter {
  final VipTier t;
  final bool wings;
  final double anim;
  final bool shimmer;
  _BadgePainter(this.t, this.wings, this.anim, this.shimmer);

  Path _shield(double cx, double top, double bot, double sw) {
    final l = cx - sw / 2, r = cx + sw / 2;
    final mid = top + (bot - top) * 0.52;
    final k = sw * 0.14;
    return Path()
      ..moveTo(l + k, top)
      ..lineTo(r - k, top)
      ..quadraticBezierTo(r, top, r, top + k)
      ..lineTo(r, mid)
      ..quadraticBezierTo(r, mid + (bot - mid) * 0.62, cx, bot)
      ..quadraticBezierTo(l, mid + (bot - mid) * 0.62, l, mid)
      ..lineTo(l, top + k)
      ..quadraticBezierTo(l, top, l + k, top)
      ..close();
  }

  void _star(Canvas c, Offset o, double r, Paint p) {
    final path = Path()
      ..moveTo(o.dx, o.dy - r)
      ..quadraticBezierTo(o.dx, o.dy, o.dx + r, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + r)
      ..quadraticBezierTo(o.dx, o.dy, o.dx - r, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - r)
      ..close();
    c.drawPath(path, p);
  }

  @override
  void paint(Canvas c, Size s) {
    final h = s.height;
    final cx = s.width / 2;
    final sw = h * 0.7;
    final top = h * 0.24;
    final bot = h * 0.98;
    final lv = t.level;
    final rect = Rect.fromLTWH(cx - sw / 2, top, sw, bot - top);

    // الأجنحة: عدد الريش يزداد مع المستوى
    if (wings) {
      final n = lv - 1; // 2..5
      for (final side in [1, -1]) {
        c.save();
        if (side < 0) {
          c.translate(2 * cx, 0);
          c.scale(-1, 1);
        }
        for (var i = 0; i < n; i++) {
          final a = -1.0 + i * (1.15 / math.max(1, n - 1));
          final len = h * (0.30 + 0.035 * lv) * (1 - 0.07 * i);
          final fw = h * 0.13;
          c.save();
          c.translate(cx + sw * 0.34, top + (bot - top) * 0.34);
          c.rotate(a);
          final fr = RRect.fromRectAndRadius(
              Rect.fromLTWH(0, -fw / 2, len, fw), Radius.circular(fw / 2));
          c.drawRRect(
              fr,
              Paint()
                ..shader = LinearGradient(colors: [t.secondary, t.primary, t.accent])
                    .createShader(Rect.fromLTWH(0, -fw, len, fw * 2)));
          c.drawRRect(
              fr,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = h * 0.012
                ..color = Colors.white.withValues(alpha: 0.7));
          c.restore();
        }
        c.restore();
      }
    }

    final path = _shield(cx, top, bot, sw);
    // ظل ناعم
    c.drawPath(
        path.shift(Offset(0, h * 0.03)),
        Paint()
          ..color = t.secondary.withValues(alpha: 0.35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * 0.05));
    // الإطار المعدني
    c.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [t.accent, t.primary, t.secondary, t.primary])
              .createShader(rect));
    // وجه الدرع (أصغر)
    final m = Matrix4.identity()
      ..translate(cx, (top + bot) / 2)
      ..scale(0.80, 0.82)
      ..translate(-cx, -(top + bot) / 2);
    final face = path.transform(m.storage);
    c.drawPath(
        face,
        Paint()
          ..shader = LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white, t.badgeBg, t.accent.withValues(alpha: 0.9)])
              .createShader(rect));
    c.drawPath(
        face,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = h * 0.014
          ..color = t.primary.withValues(alpha: 0.9));

    // الرقم
    final tp = TextPainter(
      text: TextSpan(
          text: '$lv',
          style: TextStyle(
              fontSize: h * 0.40,
              fontWeight: FontWeight.w900,
              color: t.badgeText,
              height: 1.0,
              shadows: [Shadow(color: Colors.white.withValues(alpha: 0.9), blurRadius: h * 0.02)])),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(cx - tp.width / 2, top + (bot - top) * 0.36 - tp.height / 2));
    if (h >= 44) {
      final vp = TextPainter(
        text: TextSpan(
            text: 'VIP',
            style: TextStyle(
                fontSize: h * 0.12, fontWeight: FontWeight.w900, letterSpacing: 1, color: t.badgeText)),
        textDirection: TextDirection.ltr,
      )..layout();
      vp.paint(c, Offset(cx - vp.width / 2, top + (bot - top) * 0.62));
    }

    // التاج (من المستوى 2)
    if (lv >= 2) {
      final cw = sw * 0.78;
      final cl = cx - cw / 2;
      final ch = h * 0.27;
      final cp = Path()
        ..moveTo(cl + cw * 0.06, ch * 0.92)
        ..lineTo(cl, ch * 0.30)
        ..lineTo(cl + cw * 0.27, ch * 0.62)
        ..lineTo(cx, ch * 0.05)
        ..lineTo(cl + cw * 0.73, ch * 0.62)
        ..lineTo(cl + cw, ch * 0.30)
        ..lineTo(cl + cw * 0.94, ch * 0.92)
        ..close();
      c.drawPath(
          cp,
          Paint()
            ..shader = LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [t.accent, t.primary, t.secondary])
                .createShader(Rect.fromLTWH(cl, 0, cw, ch)));
      c.drawPath(
          cp,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = h * 0.014
            ..strokeJoin = StrokeJoin.round
            ..color = Colors.white.withValues(alpha: 0.85));
      if (lv >= 4) {
        final g = Paint()..color = Colors.white;
        c.drawCircle(Offset(cx, ch * 0.10), h * 0.025, g);
        c.drawCircle(Offset(cl, ch * 0.32), h * 0.02, g);
        c.drawCircle(Offset(cl + cw, ch * 0.32), h * 0.02, g);
      }
    }

    // جوهرة أسفل الدرع من المستوى 4
    if (lv >= 4) {
      final gp = Path()
        ..moveTo(cx, bot - h * 0.20)
        ..lineTo(cx + h * 0.05, bot - h * 0.14)
        ..lineTo(cx, bot - h * 0.08)
        ..lineTo(cx - h * 0.05, bot - h * 0.14)
        ..close();
      c.drawPath(gp, Paint()..color = t.primary);
      c.drawPath(
          gp,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = h * 0.01
            ..color = Colors.white);
    }

    // لمعان متحرك + نجوم (المستويان 5 و6)
    if (lv >= 5) {
      c.save();
      c.clipPath(path);
      final dx = (anim * 2 - 1) * sw * 1.3;
      c.translate(cx + dx, (top + bot) / 2);
      c.rotate(0.5);
      c.drawRect(
          Rect.fromCenter(center: Offset.zero, width: sw * 0.22, height: h * 1.4),
          Paint()
            ..shader = LinearGradient(colors: [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: 0.6),
              Colors.white.withValues(alpha: 0),
            ]).createShader(Rect.fromCenter(center: Offset.zero, width: sw * 0.22, height: h * 1.4)));
      c.restore();
      final pulse = 0.55 + 0.45 * math.sin(anim * 2 * math.pi);
      final sp = Paint()..color = Colors.white.withValues(alpha: pulse);
      _star(c, Offset(cx - sw * 0.62, h * 0.30), h * 0.07 * pulse, sp);
      _star(c, Offset(cx + sw * 0.64, h * 0.62), h * 0.06 * (1.1 - pulse * 0.5), sp);
    }
  }

  @override
  bool shouldRepaint(covariant _BadgePainter old) => old.anim != anim || old.t != t || old.wings != wings;
}

// ============================================================================
// شاشة VIP: التقدم بحسب الشحن الشهري + شرح كل مستوى
// ============================================================================

class VipScreen extends StatefulWidget {
  const VipScreen({super.key});

  @override
  State<VipScreen> createState() => _VipScreenState();
}

class _VipScreenState extends State<VipScreen> {
  Map<String, dynamic>? _me;
  Map<String, dynamic> _st = {};
  int _sel = 1;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  int _int(Object? v) => (v as num?)?.toInt() ?? 0;

  Future<void> _load() async {
    try {
      final r = await supa
          .from('profiles')
          .select('name, avatar_url, vip_start, vip_end, vip_level')
          .eq('id', myId)
          .single();
      _me = Map<String, dynamic>.from(r);
    } catch (_) {}
    try {
      final s = await supa.rpc('vip_status');
      _st = Map<String, dynamic>.from(s as Map);
    } catch (_) {}
    if (!_loaded) {
      final act = _int(_st['level']);
      final nx = _st['next_level'];
      _sel = nx != null ? _int(nx) : (act > 0 ? act : 1);
      _sel = _sel.clamp(1, 6);
      _loaded = true;
    }
    if (mounted) setState(() {});
  }

  VipTier _tier(int lv) {
    final base = kVipTiers[lv - 1];
    for (final x in (_st['tiers'] as List? ?? const [])) {
      if (_int((x as Map)['level']) == lv) {
        return VipTier(
          level: base.level,
          name: base.name,
          subtitle: base.subtitle,
          need: _int(x['need']) > 0 ? _int(x['need']) : base.need,
          points: x['points'] == null ? null : _int(x['points']),
          primary: base.primary,
          secondary: base.secondary,
          accent: base.accent,
          badgeBg: base.badgeBg,
          badgeText: base.badgeText,
          features: base.features,
        );
      }
    }
    return base;
  }

  void _rules() => showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('كيف يعمل VIP؟', style: TextStyle(fontWeight: FontWeight.w800)),
          content: const Text(
            '• لا يمكن شراء VIP مباشرة، بل يرتفع مستواك تلقائياً بحسب ما تشحنه من الجواهر خلال الشهر.\n'
            '• عندما تبلغ مجموع الشحن المطلوب لمستوى معيّن يُفعَّل لك فوراً ويبقى حتى نهاية الشهر التالي.\n'
            '• تتجدد المستويات والنقاط كل شهر، ولا تُرحَّل النقاط غير المستخدمة.\n'
            '• الأرقام المميزة تختفي عند انتهاء صلاحية VIP.',
            style: TextStyle(height: 1.7),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('حسناً'))],
        ),
      );

  // ---------- الواجهة الداكنة الذهبية ----------
  static const _bg = Color(0xFF14100C);
  static const _card = Color(0xFF231B13);
  static const _gold = Color(0xFFEAC56E);
  static const _goldD = Color(0xFFB8862B);
  static const _line = Color(0xFF5A4425);
  int _tabI = 0;

  Widget _accountDark() {
    final me = _me;
    final act = _int(_st['level']);
    final total = _int(_st['month_recharge']);
    final nx = _st['next_level'];
    final need = _int(_st['next_need']);
    final remaining = _int(_st['remaining']);
    final vend = _st['vip_end'];
    final bar = nx == null || need <= 0 ? 1.0 : (total / need).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF3A2C1B), Color(0xFF1F1812)]),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Column(children: [
        Row(children: [
          Container(
            width: 58,
            height: 58,
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [_gold, _goldD])),
            child: ClipOval(
              child: (me?['avatar_url'] as String?)?.isNotEmpty == true
                  ? NetImage(me!['avatar_url'] as String, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.person_rounded, color: C.inkSoft))
                  : Container(color: Colors.white, child: const Icon(Icons.person_rounded, color: C.inkSoft)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${me?['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: _gold)),
              const SizedBox(height: 3),
              Text(act > 0 ? 'مستوى VIP لهذا الشهر: VIP $act${vend != null ? ' · ينتهي ${fmtDate(vend)}' : ''}' : 'مستوى VIP لهذا الشهر: غير مفعّل',
                  style: const TextStyle(color: Color(0xFFD9C9A8), fontSize: 12)),
            ]),
          ),
          if (act > 0) VipBadge(level: act, height: 50, animate: true),
        ]),
        const SizedBox(height: 14),
        Align(alignment: Alignment.centerRight, child: Text(nx == null ? 'مستوى VIP للشهر القادم: الأعلى 🎉' : 'مستوى VIP للشهر القادم: VIP $nx عند بلوغ الشحن', style: const TextStyle(color: Color(0xFFD9C9A8), fontSize: 12))),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(value: bar, minHeight: 7, backgroundColor: const Color(0xFF4A3C2A), valueColor: const AlwaysStoppedAnimation<Color>(_gold)),
        ),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('VIP $act', style: const TextStyle(color: _gold, fontWeight: FontWeight.w900, fontSize: 12.5)),
          Row(children: [
            Text(nx == null ? 'الشحن: ${_n(total)}' : 'تحتاج شحن ${_n(remaining)}', style: const TextStyle(color: Color(0xFFD9C9A8), fontSize: 12)),
            const SizedBox(width: 4),
            const GemIcon(size: 14),
          ]),
          Text(nx == null ? 'VIP $act' : 'VIP $nx', style: const TextStyle(color: _gold, fontWeight: FontWeight.w900, fontSize: 12.5)),
        ]),
        const SizedBox(height: 12),
        if (!kPlay) SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: const Color(0xFF3A2400), padding: const EdgeInsets.symmetric(vertical: 11)),
            icon: const Icon(Icons.add_circle_rounded, size: 20),
            label: const Text('شحن الجواهر', style: TextStyle(fontWeight: FontWeight.w900)),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopScreen()));
              _load();
            },
          ),
        ),
      ]),
    );
  }

  Widget _tabsBar() {
    const names = ['الامتيازات', 'متجر VIP', 'VIP PLUS'];
    return Container(
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: const Color(0xFF1E1812), borderRadius: BorderRadius.circular(22), border: Border.all(color: _goldD, width: 1.4)),
      child: Row(children: [
        for (var i = 0; i < 3; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _tabI = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: _tabI == i ? const LinearGradient(colors: [Color(0xFFF6D98A), Color(0xFFD9A441)]) : null,
                ),
                child: Text(names[i], style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: _tabI == i ? const Color(0xFF3A2400) : const Color(0xFFD9C9A8))),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _cell(String t, {bool head = false, int flex = 1, Color? color}) => Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
          child: Text(t, textAlign: TextAlign.center, style: TextStyle(fontSize: head ? 11.5 : 12, fontWeight: head ? FontWeight.w900 : FontWeight.w700, color: color ?? (head ? _gold : const Color(0xFFEBDDBF)))),
        ),
      );

  Widget _policyTable() {
    final act = _int(_st['level']);
    return Container(
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16), border: Border.all(color: _line)),
      child: Column(children: [
        const Padding(padding: EdgeInsets.only(top: 12, bottom: 4), child: Text('سياسة VIP الشهرية', style: TextStyle(color: _gold, fontWeight: FontWeight.w900, fontSize: 15))),
        Container(color: const Color(0xFF33281A), child: Row(children: [_cell('المستوى', head: true), _cell('شحن الشهر', head: true, flex: 2), _cell('النقاط', head: true)])),
        for (var lv = 6; lv >= 1; lv--)
          Container(
            decoration: BoxDecoration(color: act == lv ? const Color(0x33EAC56E) : null, border: const Border(top: BorderSide(color: Color(0xFF3A2E1E)))),
            child: Row(children: [
              _cell('VIP $lv', color: _gold),
              _cell(_n(_tier(lv).need), flex: 2),
              _cell(_tier(lv).points == null ? 'مفتوحة' : '${_tier(lv).points}'),
            ]),
          ),
        const Padding(
          padding: EdgeInsets.all(12),
          child: Text('يرتفع مستواك تلقائياً عند بلوغ الشحن المطلوب خلال الشهر ويبقى فعّالاً حتى نهاية الشهر التالي.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFBFAE8A), fontSize: 11.5, height: 1.6)),
        ),
      ]),
    );
  }

  Widget _levelRows() {
    final act = _int(_st['level']);
    return Container(
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16), border: Border.all(color: _line)),
      child: Column(children: [
        const Padding(padding: EdgeInsets.only(top: 12, bottom: 6), child: Text('امتيازات كل مستوى', style: TextStyle(color: _gold, fontWeight: FontWeight.w900, fontSize: 15))),
        for (var lv = 6; lv >= 1; lv--)
          InkWell(
            onTap: () {
              setState(() => _sel = lv);
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => DraggableScrollableSheet(
                  expand: false,
                  initialChildSize: 0.88,
                  maxChildSize: 0.95,
                  builder: (_, sc) => Container(
                    decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                    child: ListView(controller: sc, padding: const EdgeInsets.all(14), children: [_detail()]),
                  ),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: act == lv ? const Color(0x22EAC56E) : null, border: const Border(top: BorderSide(color: Color(0xFF3A2E1E)))),
              child: Row(children: [
                SizedBox(width: 56, height: 56, child: Center(child: FramedAvatar(size: 38, vipLevel: lv, child: const CircleAvatar(radius: 19, backgroundColor: Color(0xFF3A2E1E), child: Icon(Icons.person_rounded, color: Color(0xFFBFAE8A), size: 22))))),
                const SizedBox(width: 6),
                VipBadge(level: lv, height: 40),
                if (lv >= 3) ...[
                  const SizedBox(width: 10),
                  VipTitleImage(level: lv, height: 34),
                ],
                const Spacer(),
                Text('VIP $lv', style: const TextStyle(color: _gold, fontWeight: FontWeight.w900, fontSize: 15)),
                const Icon(Icons.chevron_left_rounded, color: _goldD),
              ]),
            ),
          ),
        const SizedBox(height: 6),
      ]),
    );
  }

  Widget _storeTab() {
    final act = _int(_st['level']);
    Widget card(IconData ic, String t, String sub, VoidCallback on) => GestureDetector(
          onTap: on,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF3A2C1B), Color(0xFF1F1812)]),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _line),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFF6D98A), Color(0xFFD9A441)])),
                child: Icon(ic, color: const Color(0xFF3A2400), size: 28),
              ),
              const SizedBox(height: 10),
              Text(t, textAlign: TextAlign.center, style: const TextStyle(color: _gold, fontWeight: FontWeight.w900, fontSize: 14)),
              const SizedBox(height: 4),
              Text(sub, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFBFAE8A), fontSize: 11.5)),
            ]),
          ),
        );
    void go(Widget w) async {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
      _load();
    }

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.0,
      children: [
        card(Icons.tag_rounded, 'ID مميز', 'بطاقتان، اختر واحدة (VIP 4+)', () => maybeShowVipIdOffer(context, manual: true)),
        card(Icons.auto_awesome_rounded, 'ملفي المميز', 'صورة متحركة وأغنية لملفك', () => go(const VipMediaScreen())),
        card(Icons.lock_open_rounded, 'فك الحظر', act > 0 ? 'افتح حساباً محظوراً بنقاطك' : 'يتطلب VIP فعّال', () => go(const VipUnbanScreen())),
      ],
    );
  }

  Widget _plusTab() => Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16), border: Border.all(color: _line)),
        child: const Column(children: [
          Icon(Icons.workspace_premium_rounded, color: _gold, size: 54),
          SizedBox(height: 10),
          Text('VIP PLUS', style: TextStyle(color: _gold, fontWeight: FontWeight.w900, fontSize: 20)),
          SizedBox(height: 6),
          Text('امتيازات إضافية قادمة قريباً', style: TextStyle(color: Color(0xFFD9C9A8), fontSize: 13)),
        ]),
      );

  Widget _look(VipTier t) {
    final name = '${_me?['name'] ?? 'اسمك'}';
    final av = _me?['avatar_url'] as String?;
    Widget label(String x) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(x, style: const TextStyle(fontSize: 11, color: C.inkSoft, fontWeight: FontWeight.w700)),
        );
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: t.badgeBg.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        const Text('مظهر هذا المستوى', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: C.ink)),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Column(children: [
            SizedBox(
              height: 112,
              width: 112,
              child: Center(
                  child: FramedAvatar(
                      size: 64,
                      vipLevel: t.level,
                      child: const CircleAvatar(radius: 32, backgroundColor: Color(0xFFF1F3F9), child: Icon(Icons.person_rounded, color: Color(0xFFB8BECC), size: 34)))),
            ),
            label('الإطار'),
          ]),
          Column(children: [
            VipBadge(level: t.level, height: 56),
            const SizedBox(height: 8),
            label('الشارة بجانب الاسم'),
          ]),
          if (t.level >= 3)
            Column(children: [
              VipTitleImage(level: t.level, height: 56),
              const SizedBox(height: 8),
              label('اللقب'),
            ]),
        ]),
        const SizedBox(height: 14),
        if (kVipEntrySvga.containsKey(t.level) || FxSlots.has('entry:vip${t.level}')) ...[
          Center(child: VipEntryPreview(level: t.level)),
          label('الدخولية: تملأ شاشة الغرفة لكل الموجودين عند دخولك'),
        ] else ...[
          LayoutBuilder(
            builder: (_, c) => EntryBanner(level: t.level, name: name, avatarUrl: av, width: c.maxWidth),
          ),
          label('الدخولية: تظهر لكل اللاعبين عند دخولك اللعبة'),
        ],
      ]),
    );
  }

  Widget _detail() {
    final t = _tier(_sel);
    final act = _int(_st['level']);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: t.primary, width: 1.5),
        boxShadow: [BoxShadow(color: t.primary.withValues(alpha: 0.18), blurRadius: 14, offset: const Offset(0, 5))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: VipBadge(level: t.level, height: 110, animate: true)),
        const SizedBox(height: 10),
        Center(
          child: Text('${t.name} · VIP ${t.level}',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: t.badgeText)),
        ),
        Center(child: Text(t.subtitle, style: const TextStyle(color: C.inkSoft, fontSize: 12.5))),
        const SizedBox(height: 14),
        _look(t),
        if (t.level >= VipNameBadge.minLevel) ...[
          const SizedBox(height: 14),
          const Center(child: Text('شارتك المتحركة في الملف الشخصي', style: TextStyle(color: C.inkSoft, fontSize: 12.5, fontWeight: FontWeight.w700))),
          const SizedBox(height: 8),
          const Center(child: VipNameBadge(level: 6, name: 'اسمك هنا', height: 52)),
        ],
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _chip(Row(mainAxisSize: MainAxisSize.min, children: [
            const Text('الشحن المطلوب خلال الشهر: ', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            GemAmount(_n(t.need), size: 15, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
          ]), t.badgeBg),
          _chip(
              Text(t.points == null ? 'نقاط مفتوحة' : '${t.points} نقطة شهرياً',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
              const Color(0xFFEAF3FF)),
          if (act >= t.level)
            _chip(const Text('✓ مستواك الحالي أو أقل', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                const Color(0xFFE6F7EE)),
        ]),
        const SizedBox(height: 14),
        if (t.level > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('يشمل كل مزايا VIP ${t.level - 1} إضافة إلى:',
                style: const TextStyle(color: C.inkSoft, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ),
        for (final f in t.features)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.check_circle_rounded, size: 19, color: t.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(f.text, style: const TextStyle(fontSize: 13.5, height: 1.5, color: C.ink))),
              if (f.soon) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(8)),
                  child: const Text('قريباً', style: TextStyle(fontSize: 10.5, color: C.inkSoft, fontWeight: FontWeight.w700)),
                ),
              ],
            ]),
          ),
      ]),
    );
  }

  Widget _chip(Widget child, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: const Color(0xFF1B1510),
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text('امتيازات VIP', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
        actions: [IconButton(icon: const Icon(Icons.help_outline_rounded), onPressed: _rules)],
      ),
      body: _me == null
          ? const Center(child: CircularProgressIndicator(color: _gold))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 30), children: [
                _accountDark(),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: _gold, side: const BorderSide(color: _gold), minimumSize: const Size.fromHeight(48)),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AnimFramesScreen(place: 'vip'))),
                  icon: const Icon(Icons.auto_awesome_motion_rounded),
                  label: const Text('إطارات VIP المتحركة', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
                const SizedBox(height: 14),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SuperAdminScreen())),
                  child: Container(
                    height: 84,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF4A0A12), Color(0xFF1B0509)]),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _gold.withValues(alpha: 0.7)),
                    ),
                    child: Row(children: [
                      SizedBox(width: 72, height: 72, child: IgnorePointer(child: SvgaView(src: kSuperLogoSrc, loop: true))),
                      const SizedBox(width: 10),
                      const Expanded(
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Super Admin', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
                        Text('أعلى سلطة: لا يُطرد ولا يُنزل عن المايك', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      ])),
                      const Icon(Icons.chevron_left_rounded, color: Colors.white70),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                _tabsBar(),
                const SizedBox(height: 14),
                if (_tabI == 0) ...[_policyTable(), const SizedBox(height: 14), _levelRows()],
                if (_tabI == 1) _storeTab(),
                if (_tabI == 2) _plusTab(),
              ]),
            ),
    );
  }
}

// ============================================================================
// الكابلز
// ============================================================================

class CoupleSeal {
  final String title;
  final String subtitle;
  final int fromDays;
  final Color primary;
  final Color secondary;
  final Color glow;
  const CoupleSeal({
    required this.title,
    required this.subtitle,
    required this.fromDays,
    required this.primary,
    required this.secondary,
    required this.glow,
  });
}

/// يُفتح الوسام تلقائياً بحسب عدد الأيام معاً
const List<CoupleSeal> kCoupleSeals = [
  CoupleSeal(
      title: 'ميثاق الورد',
      subtitle: 'بداية الحكاية',
      fromDays: 0,
      primary: Color(0xFFFF6B9D),
      secondary: Color(0xFFF5C542),
      glow: Color(0xFFFFD1E3)),
  CoupleSeal(
      title: 'تاج العشاق',
      subtitle: 'شهر من الود',
      fromDays: 30,
      primary: Color(0xFFF5A524),
      secondary: Color(0xFFFF6B9D),
      glow: Color(0xFFFFF3B0)),
  CoupleSeal(
      title: 'جناحا القدر',
      subtitle: 'ثلاثة أشهر معاً',
      fromDays: 90,
      primary: Color(0xFF60A5FA),
      secondary: Color(0xFFFF6B9D),
      glow: Color(0xFFDBEAFE)),
  CoupleSeal(
      title: 'قلب واحد',
      subtitle: 'نصف سنة',
      fromDays: 180,
      primary: Color(0xFFFF3B7F),
      secondary: Color(0xFFF5C542),
      glow: Color(0xFFFFD1E3)),
  CoupleSeal(
      title: 'عرش القمر',
      subtitle: 'سنة كاملة',
      fromDays: 365,
      primary: Color(0xFF2DD4BF),
      secondary: Color(0xFFF5C542),
      glow: Color(0xFFCCFBF1)),
  CoupleSeal(
      title: 'أسطورة الخلود',
      subtitle: 'أعلى وسام',
      fromDays: 500,
      primary: Color(0xFFF5C542),
      secondary: Color(0xFFFF3B7F),
      glow: Color(0xFFFFF3B0)),
];

CoupleSeal sealForDays(int days) {
  var s = kCoupleSeals.first;
  for (final x in kCoupleSeals) {
    if (days >= x.fromDays) s = x;
  }
  return s;
}

/// الارتباط الفعّال لمستخدم، أو null: {id, partner_id, partner_name, partner_avatar, days}
Future<Map<String, dynamic>?> fetchActiveCouple(String userId) async {
  try {
    final r = await supa
        .from('couples')
        .select()
        .eq('status', 'active')
        .or('a.eq.$userId,b.eq.$userId')
        .limit(1);
    if (r.isEmpty) return null;
    final c = Map<String, dynamic>.from(r.first as Map);
    final pid = (c['a'] == userId ? c['b'] : c['a']) as String;
    final pr = await supa.from('profiles').select('name, avatar_url').eq('id', pid).single();
    final since = DateTime.tryParse('${c['since']}')?.toLocal() ?? DateTime.now();
    return {
      'id': c['id'],
      'partner_id': pid,
      'partner_name': pr['name'],
      'partner_avatar': pr['avatar_url'],
      'days': DateTime.now().difference(since).inDays,
    };
  } catch (_) {
    return null;
  }
}

class CoupleScreen extends StatefulWidget {
  const CoupleScreen({super.key});

  @override
  State<CoupleScreen> createState() => _CoupleScreenState();
}

class _CoupleScreenState extends State<CoupleScreen> {
  Map<String, dynamic>? _active;
  List<Map<String, dynamic>> _incoming = [];
  List<Map<String, dynamic>> _sent = [];
  Map<String, dynamic>? _me;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _me = Map<String, dynamic>.from(
          await supa.from('profiles').select('name, avatar_url').eq('id', myId).single());
    } catch (_) {}
    _active = await fetchActiveCouple(myId);
    try {
      final rows = List<Map<String, dynamic>>.from(await supa
          .from('couples')
          .select()
          .eq('status', 'pending')
          .or('a.eq.$myId,b.eq.$myId'));
      final inc = <Map<String, dynamic>>[];
      final snt = <Map<String, dynamic>>[];
      for (final c in rows) {
        final mine = c['a'] == myId;
        final pid = (mine ? c['b'] : c['a']) as String;
        final pr = await supa.from('profiles').select('name, avatar_url').eq('id', pid).single();
        final item = {...c, 'peer_name': pr['name'], 'peer_avatar': pr['avatar_url']};
        (mine ? snt : inc).add(item);
      }
      _incoming = inc;
      _sent = snt;
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _respond(Map<String, dynamic> c, bool ok) async {
    try {
      await supa.rpc('couple_respond', params: {'p_id': c['id'], 'p_accept': ok});
      if (mounted) toast(context, ok ? 'تم قبول الكابلز' : 'تم الرفض');
    } catch (e) {
      if (mounted) toast(context, _err(e));
    }
    await _load();
  }

  Future<void> _end(String id, String msg) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(msg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('تراجع')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('تأكيد')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('couple_end', params: {'p_id': id});
    } catch (e) {
      if (mounted) toast(context, _err(e));
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('كابلز', style: TextStyle(fontWeight: FontWeight.w800))),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
              if (_active != null) _activeCard(_active!) else _emptyCard(),
              if (_incoming.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text('طلبات وصلتك', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                const SizedBox(height: 8),
                for (final c in _incoming)
                  _requestRow(c, [
                    OutlinedButton(onPressed: () => _respond(c, false), child: const Text('رفض')),
                    const SizedBox(width: 8),
                    FilledButton(onPressed: () => _respond(c, true), child: const Text('قبول')),
                  ]),
              ],
              if (_sent.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text('طلبات أرسلتها', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                const SizedBox(height: 8),
                for (final c in _sent)
                  _requestRow(c, [
                    OutlinedButton(
                        onPressed: () => _end('${c['id']}', 'إلغاء الطلب؟'), child: const Text('إلغاء')),
                  ]),
              ],
              const SizedBox(height: 22),
              const Text('الأوسمة', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              const SizedBox(height: 8),
              for (final s in kCoupleSeals) _sealRow(s, (_active?['days'] as int?) ?? -1),
            ]),
    );
  }

  String _err(Object e) {
    final s = e.toString();
    if (s.contains('you already have a couple')) return 'أنت مرتبط بالفعل';
    if (s.contains('peer already has a couple')) return 'هذا الشخص مرتبط بالفعل';
    if (s.contains('request exists')) return 'يوجد طلب سابق بينكما';
    if (s.contains('already in a couple')) return 'أحدكما أصبح مرتبطاً بشخص آخر';
    return friendlyError(e);
  }

  Widget _activeCard(Map<String, dynamic> a) {
    final days = a['days'] as int;
    final seal = sealForDays(days);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
            colors: [seal.glow.withValues(alpha: 0.6), Colors.white],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter),
        border: Border.all(color: seal.primary, width: 2),
      ),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _sealAvatar(_me?['name'] as String? ?? '', _me?['avatar_url'] as String?, seal),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Icon(Icons.favorite_rounded, color: seal.primary, size: 34),
          ),
          _sealAvatar('${a['partner_name']}', a['partner_avatar'] as String?, seal),
        ]),
        const SizedBox(height: 12),
        Text(seal.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        const SizedBox(height: 2),
        Text('${a['partner_name']} · ${days == 0 ? 'منذ اليوم' : 'منذ $days يوم'}',
            style: const TextStyle(color: C.inkSoft)),
        const SizedBox(height: 12),
        TextButton(
            onPressed: () => _end('${a['id']}', 'إنهاء الارتباط؟'),
            child: const Text('إنهاء الارتباط', style: TextStyle(color: C.inkSoft))),
      ]),
    );
  }

  Widget _sealAvatar(String name, String? url, CoupleSeal s) {
    final t = name.trim();
    return Container(
      width: 72,
      height: 72,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [s.primary, s.secondary]),
        boxShadow: [BoxShadow(color: s.primary.withValues(alpha: 0.4), blurRadius: 10)],
      ),
      child: ClipOval(
        child: (url == null || url.isEmpty)
            ? Container(
                color: C.pink,
                alignment: Alignment.center,
                child: Text(t.isEmpty ? '?' : t.characters.first,
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)))
            : NetImage(url, fit: BoxFit.cover, width: 66, height: 66),
      ),
    );
  }

  Widget _emptyCard() => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: C.glass, borderRadius: BorderRadius.circular(22)),
        child: const Column(children: [
          Icon(Icons.favorite_border_rounded, size: 44, color: C.pink),
          SizedBox(height: 10),
          Text('لا يوجد ارتباط', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          SizedBox(height: 6),
          Text(
            'افتح ملف شخص تحبه، واضغط ⋯ في الأعلى ثم «طلب كابلز». وإذا وافق تظهر أوسمتكما في الملف.',
            textAlign: TextAlign.center,
            style: TextStyle(color: C.inkSoft, height: 1.5),
          ),
        ]),
      );

  Widget _requestRow(Map<String, dynamic> c, List<Widget> actions) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
        child: Row(children: [
          Avatar(name: '${c['peer_name']}', url: c['peer_avatar'] as String?, size: 36),
          const SizedBox(width: 10),
          Expanded(child: Text('${c['peer_name']}', style: const TextStyle(fontWeight: FontWeight.w800))),
          ...actions,
        ]),
      );

  Widget _sealRow(CoupleSeal s, int days) {
    final open = days >= s.fromDays;
    return Opacity(
      opacity: open ? 1 : 0.55,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                shape: BoxShape.circle, gradient: LinearGradient(colors: [s.primary, s.secondary])),
            child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.title, style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(s.subtitle, style: const TextStyle(color: C.inkSoft, fontSize: 12)),
            ]),
          ),
          Text(s.fromDays == 0 ? 'من البداية' : 'بعد ${s.fromDays} يوم',
              style: const TextStyle(color: C.inkSoft, fontSize: 12)),
        ]),
      ),
    );
  }
}
