import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'level.dart';
import 'main.dart';
import 'theme.dart';
import 'widgets/gem_icon.dart';

// ============================================================================
// مستويات VIP (ألوان فاتحة: فضي، برونزي، ذهبي، وردي، فيروزي، سيادة)
// ============================================================================

class VipTier {
  final int level;
  final String name;
  final String subtitle;
  final int price;
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color badgeBg;
  final Color badgeText;
  final bool halo;

  const VipTier({
    required this.level,
    required this.name,
    required this.subtitle,
    required this.price,
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.badgeBg,
    required this.badgeText,
    this.halo = false,
  });
}

const List<VipTier> kVipTiers = [
  VipTier(
    level: 1,
    name: 'الوسام الفضي',
    subtitle: 'إطار فضي ناعم بلمعان هادئ',
    price: 150,
    primary: Color(0xFFB8C2D0),
    secondary: Color(0xFF8B97A8),
    accent: Color(0xFFFFFFFF),
    badgeBg: Color(0xFFEEF2F7),
    badgeText: Color(0xFF475569),
  ),
  VipTier(
    level: 2,
    name: 'الوسام البرونزي',
    subtitle: 'إطار برونزي دافئ بحواف مصقولة',
    price: 450,
    primary: Color(0xFFD9A066),
    secondary: Color(0xFFB07A3F),
    accent: Color(0xFFFBE3C0),
    badgeBg: Color(0xFFFFF3E3),
    badgeText: Color(0xFF8A5A1F),
  ),
  VipTier(
    level: 3,
    name: 'التاج الذهبي',
    subtitle: 'ذهب لامع بهالة دوّارة',
    price: 1200,
    primary: Color(0xFFF5C542),
    secondary: Color(0xFFD9A21B),
    accent: Color(0xFFFFF3B0),
    badgeBg: Color(0xFFFFF8DC),
    badgeText: Color(0xFF8A6508),
    halo: true,
  ),
  VipTier(
    level: 4,
    name: 'الوردي الملكي',
    subtitle: 'وردي متوهج بلمسات ذهبية',
    price: 2800,
    primary: Color(0xFFFF6B9D),
    secondary: Color(0xFFFF3B7F),
    accent: Color(0xFFFFD1E3),
    badgeBg: Color(0xFFFFEAF2),
    badgeText: Color(0xFFD6336C),
    halo: true,
  ),
  VipTier(
    level: 5,
    name: 'الفيروز الملكي',
    subtitle: 'فيروزي صافٍ بهالة متحركة',
    price: 5500,
    primary: Color(0xFF2DD4BF),
    secondary: Color(0xFF0EA5A4),
    accent: Color(0xFFCCFBF1),
    badgeBg: Color(0xFFE6FBF7),
    badgeText: Color(0xFF0F766E),
    halo: true,
  ),
  VipTier(
    level: 6,
    name: 'السيادة المطلقة',
    subtitle: 'ذهب ووردي بهالة سيادية',
    price: 12000,
    primary: Color(0xFFF5C542),
    secondary: Color(0xFFFF3B7F),
    accent: Color(0xFFFFF3B0),
    badgeBg: Color(0xFFFFF1D6),
    badgeText: Color(0xFF9A5B00),
    halo: true,
  ),
];

VipTier? vipTierOf(int level) =>
    level <= 0 ? null : kVipTiers[(level - 1).clamp(0, kVipTiers.length - 1)];

/// مستوى الـ VIP الفعّال لمستخدم (0 إذا انتهى اشتراكه)
int activeVipLevel(Map<String, dynamic> p, int level) {
  if (vipState(p) != 'active') return 0;
  return level <= 0 ? 1 : level;
}

// ============================================================================
// التاج (مرسوم بالكود)
// ============================================================================

class RoyalCrownPainter extends CustomPainter {
  final Color fill;
  final Color stroke;
  const RoyalCrownPainter({required this.fill, required this.stroke});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.12, h * 0.82)
      ..lineTo(w * 0.06, h * 0.30)
      ..lineTo(w * 0.28, h * 0.56)
      ..lineTo(w * 0.50, h * 0.14)
      ..lineTo(w * 0.72, h * 0.56)
      ..lineTo(w * 0.94, h * 0.30)
      ..lineTo(w * 0.88, h * 0.82)
      ..close();
    final f = Paint()..color = fill;
    final s = Paint()
      ..color = stroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, f);
    canvas.drawPath(path, s);
    final base = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.12, h * 0.80, w * 0.76, h * 0.14), const Radius.circular(3));
    canvas.drawRRect(base, f);
    canvas.drawRRect(base, s);
    final gem = Paint()..color = stroke;
    canvas.drawCircle(Offset(w * 0.50, h * 0.12), w * 0.055, gem);
    canvas.drawCircle(Offset(w * 0.06, h * 0.28), w * 0.045, gem);
    canvas.drawCircle(Offset(w * 0.94, h * 0.28), w * 0.045, gem);
  }

  @override
  bool shouldRepaint(covariant RoyalCrownPainter old) => old.fill != fill || old.stroke != stroke;
}

// ============================================================================
// إطار الصورة الشخصية لـ VIP
// ============================================================================

class VipAvatarFrame extends StatefulWidget {
  final String name;
  final String? url;
  final double size;
  final int level;
  const VipAvatarFrame({
    super.key,
    required this.name,
    this.url,
    this.size = 84,
    required this.level,
  });

  @override
  State<VipAvatarFrame> createState() => _VipAvatarFrameState();
}

class _VipAvatarFrameState extends State<VipAvatarFrame> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _fallback() {
    final t = widget.name.trim();
    return Container(
      color: C.pink,
      alignment: Alignment.center,
      child: Text(t.isEmpty ? '?' : t.characters.first,
          style: TextStyle(fontSize: widget.size * 0.42, fontWeight: FontWeight.w800, color: Colors.white)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tier = vipTierOf(widget.level);
    final s = widget.size;
    final total = s + 14;
    final url = widget.url;
    final photo = (url == null || url.isEmpty)
        ? _fallback()
        : Image.network(url, width: s, height: s, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _fallback());
    if (tier == null) {
      return SizedBox(width: s, height: s, child: ClipOval(child: photo));
    }
    return SizedBox(
      width: total,
      height: total + 12,
      child: Stack(alignment: Alignment.center, children: [
        if (tier.halo)
          AnimatedBuilder(
            animation: _c,
            builder: (_, __) => Transform.rotate(
              angle: _c.value * 2 * math.pi,
              child: Container(
                width: total,
                height: total,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                      colors: [tier.primary, tier.accent, tier.secondary, tier.primary]),
                ),
              ),
            ),
          ),
        Container(
          width: s + 8,
          height: s + 8,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [tier.accent, tier.primary, tier.secondary]),
            boxShadow: [BoxShadow(color: tier.primary.withValues(alpha: 0.45), blurRadius: 10)],
          ),
          child: ClipOval(child: photo),
        ),
        Positioned(
          top: 0,
          child: SizedBox(
            width: s * 0.42,
            height: s * 0.28,
            child: CustomPaint(painter: RoyalCrownPainter(fill: tier.primary, stroke: tier.secondary)),
          ),
        ),
        Positioned(
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
            decoration: BoxDecoration(
              color: tier.badgeBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: tier.primary),
            ),
            child: Text('VIP ${tier.level}',
                style: TextStyle(color: tier.badgeText, fontSize: 10, fontWeight: FontWeight.w800)),
          ),
        ),
      ]),
    );
  }
}

// ============================================================================
// شاشة VIP: اختيار المستوى وشراؤه بالجواهر
// ============================================================================

class VipScreen extends StatefulWidget {
  const VipScreen({super.key});

  @override
  State<VipScreen> createState() => _VipScreenState();
}

class _VipScreenState extends State<VipScreen> {
  Map<String, dynamic>? _me;
  int _gems = 0;
  int _level = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa
          .from('profiles')
          .select('name, avatar_url, vip_start, vip_end, vip_level')
          .eq('id', myId)
          .single();
      _me = Map<String, dynamic>.from(r);
      _level = (_me!['vip_level'] as num?)?.toInt() ?? 0;
    } catch (_) {}
    try {
      final w = await supa.from('wallets').select('gems').eq('user_id', myId).maybeSingle();
      _gems = (w?['gems'] as num?)?.toInt() ?? 0;
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _buy(VipTier t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('شراء ${t.name}'),
        content: Text('السعر ${t.price} جوهرة لمدة 30 يوماً. هل تريد المتابعة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('شراء')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await supa.rpc('buy_vip', params: {'p_level': t.level});
      if (mounted) toast(context, 'تم تفعيل ${t.name} 🎉');
      await _load();
    } catch (e) {
      final s = e.toString();
      if (mounted) {
        toast(context, s.contains('lower vip') ? 'لديك مستوى أعلى فعّال حالياً' : friendlyError(e));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    final active = me != null && vipState(me) == 'active';
    final activeLv = active ? (_level <= 0 ? 1 : _level) : 0;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('VIP', style: TextStyle(fontWeight: FontWeight.w800))),
      body: me == null
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: C.glass, borderRadius: BorderRadius.circular(18)),
                child: Row(children: [
                  VipAvatarFrame(
                      name: '${me['name']}',
                      url: me['avatar_url'] as String?,
                      size: 56,
                      level: activeLv),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(active ? (vipTierOf(activeLv)?.name ?? 'VIP') : 'لا يوجد VIP فعّال',
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(
                          active
                              ? 'ينتهي ${fmtDate(me['vip_end'])} (باقي ${vipDaysLeft(me)} يوم)'
                              : 'اختر مستوى لتظهر الصورة بإطار وتاج',
                          style: const TextStyle(color: C.inkSoft, fontSize: 12)),
                    ]),
                  ),
                  GemAmount(_gems, style: const TextStyle(fontWeight: FontWeight.w800)),
                ]),
              ),
              const SizedBox(height: 14),
              for (final t in kVipTiers) _tierCard(t, me, activeLv),
            ]),
    );
  }

  Widget _tierCard(VipTier t, Map<String, dynamic> me, int activeLv) {
    final current = activeLv == t.level;
    final lower = activeLv > t.level;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: current ? t.primary : C.line, width: current ? 2 : 1),
        boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 8, offset: Offset(0, 3))],
      ),
      child: Row(children: [
        VipAvatarFrame(
            name: '${me['name']}', url: me['avatar_url'] as String?, size: 56, level: t.level),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            const SizedBox(height: 2),
            Text(t.subtitle, style: const TextStyle(color: C.inkSoft, fontSize: 12)),
            const SizedBox(height: 6),
            GemAmount(t.price, size: 15, style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 82,
          child: GradButton(
            label: current ? 'تمديد' : (lower ? 'أدنى' : 'شراء'),
            dense: true,
            onPressed: (_busy || lower) ? null : () => _buy(t),
          ),
        ),
      ]),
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
            : Image.network(url, fit: BoxFit.cover, width: 66, height: 66),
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
