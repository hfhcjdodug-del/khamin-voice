import 'package:flutter/material.dart';

import 'main.dart';
import 'screens/vip_tools.dart' show FramedAvatar;
import 'svga.dart';
import 'theme.dart';

/// Super Admin: حالة الاشتراك لكل المستخدمين (مجموعة صغيرة) + عناصر العرض.
class SuperAdmins {
  static final Map<String, DateTime> _m = {};
  static final ValueNotifier<int> rev = ValueNotifier(0);

  static Future<void> load() async {
    try {
      final rows = await supa
          .from('super_admins')
          .select('user_id, expires_at')
          .gt('expires_at', DateTime.now().toUtc().toIso8601String());
      _m
        ..clear()
        ..addEntries(rows.map((r) =>
            MapEntry(r['user_id'] as String, DateTime.parse(r['expires_at'].toString()))));
      rev.value++;
      if (_m.isNotEmpty) {
        // تحميل مسبق صامت للتأثيرات الخفيفة كي تظهر فوراً
        () async {
          for (final u in [kSuperBadgeSrc, kSuperTitleSrc, kSuperFrameSrc, kSuperHonorSrc, kSuperLogoSrc]) {
            try {
              await SvgaMovie.prefetch(u);
            } catch (_) {}
          }
        }();
      }
    } catch (_) {}
  }

  static bool has(String? id) {
    if (id == null || id.isEmpty) return false;
    final e = _m[id];
    return e != null && e.isAfter(DateTime.now().toUtc());
  }

  static DateTime? expiry(String id) => _m[id];
  static bool get me => has(myId);
}

const kFxBase = 'https://raw.githubusercontent.com/hfhcjdodug-del/khamin-voice/main/fx/';
const kSuperFrameSrc = '${kFxBase}sa_frame.svga';
const kSuperEntrySrc = '${kFxBase}sa_entry.svga';
const kSuperBombSrc = '${kFxBase}sa_bomb.svga';
const kSuperHonorSrc = '${kFxBase}sa_honor.svga';
const kSuperLogoSrc = '${kFxBase}sa_logo.svga';
const kSuperBadgeSrc = '${kFxBase}sa_badge.svga';
const kSuperTitleSrc = '${kFxBase}sa_title.svga';
const kSuperTitleText = 'صاحب هذا اللقب يملك سلطة داخل عالم هاي عرب';

// ---------------------------------------------------------------- عناصر العرض

/// شارة Super Admin النارية بجانب شارة VIP. النقر يفتح شاشة الشراء.
class SuperBadge extends StatelessWidget {
  final double height;
  const SuperBadge({super.key, this.height = 30});

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SuperAdminScreen())),
        child: SizedBox(
          width: height * 400 / 129,
          height: height,
          child: const IgnorePointer(child: SvgaView(src: kSuperBadgeSrc, loop: true)),
        ),
      );
}

/// لقب Super Admin المتحرك؛ النقر يعرض عبارة السلطة.
class SuperTitle extends StatelessWidget {
  final double height;
  const SuperTitle({super.key, this.height = 38});

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showDialog(
          context: context,
          builder: (_) => Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A0A12), Color(0xFF1B0509)]),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFF5C76A), width: 1.6),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                    width: 110,
                    height: 132,
                    child: const SvgaView(src: kSuperTitleSrc, loop: true)),
                const SizedBox(height: 8),
                const Text(kSuperTitleText,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFFFFE9A8), fontWeight: FontWeight.w900, fontSize: 17, height: 1.5)),
              ]),
            ),
          ),
        ),
        child: SizedBox(
          width: height * 277 / 334,
          height: height,
          child: const IgnorePointer(child: SvgaView(src: kSuperTitleSrc, loop: true)),
        ),
      );
}

/// بديل شارة الشرف لصاحب Super Admin (تأثير الجناحين).
class SuperHonor extends StatelessWidget {
  final double size;
  const SuperHonor({super.key, this.size = 34});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size * 400 / 296 * 1.15,
        height: size * 1.15,
        child: const IgnorePointer(child: SvgaView(src: kSuperHonorSrc, loop: true)),
      );
}

// ---------------------------------------------------------------- الدخولية

/// دخولية Super Admin: ملء الشاشة (2:3) مع اسم المستخدم داخل اللوحة السفلية.
Future<void> showSuperEntrance(BuildContext context, {required String name}) async {
  final ov = Overlay.maybeOf(context, rootOverlay: true);
  if (ov == null) return;
  final sz = MediaQuery.sizeOf(context);
  final w = (sz.height * 2 / 3) < sz.width ? sz.height * 2 / 3 : sz.width;
  final h = w * 1.5;
  late OverlayEntry fx;
  var closed = false;
  void close() {
    if (closed) return;
    closed = true;
    fx.remove();
  }

  fx = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: Center(
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(children: [
            Positioned.fill(
                child: SvgaView(
                    src: kSuperEntrySrc,
                    sound: true,
                    onDone: close,
                    onFail: (_) => Future<void>.delayed(const Duration(seconds: 2), close))),
            Positioned(
              left: w * 0.24,
              right: w * 0.24,
              top: h * 0.805,
              height: h * 0.075,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(name,
                      maxLines: 1,
                      style: const TextStyle(
                          color: Color(0xFFFFE9A8),
                          fontWeight: FontWeight.w900,
                          fontSize: 22,
                          decoration: TextDecoration.none,
                          shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
                ),
              ),
            ),
          ]),
        ),
      ),
    ),
  );
  ov.insert(fx);
  await Future<void>.delayed(const Duration(seconds: 9));
  close();
}

/// تأثير القصف/الطيور فوق الغرفة.
Future<void> showSuperBomb(BuildContext context, {required String name}) async {
  final ov = Overlay.maybeOf(context, rootOverlay: true);
  if (ov == null) return;
  final sz = MediaQuery.sizeOf(context);
  final w = (sz.height * 2 / 3) < sz.width ? sz.height * 2 / 3 : sz.width;
  final h = w * 1.5;
  late OverlayEntry fx;
  var closed = false;
  void close() {
    if (closed) return;
    closed = true;
    fx.remove();
  }

  fx = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: Center(
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(children: [
            Positioned.fill(
                child: SvgaView(
                    src: kSuperBombSrc,
                    sound: true,
                    onDone: close,
                    onFail: (_) => Future<void>.delayed(const Duration(seconds: 2), close))),
            Positioned(
              left: w * 0.24,
              right: w * 0.24,
              top: h * 0.805,
              height: h * 0.075,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(name,
                      maxLines: 1,
                      style: const TextStyle(
                          color: Color(0xFFFFE9A8),
                          fontWeight: FontWeight.w900,
                          fontSize: 22,
                          decoration: TextDecoration.none,
                          shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
                ),
              ),
            ),
          ]),
        ),
      ),
    ),
  );
  ov.insert(fx);
  await Future<void>.delayed(const Duration(seconds: 9));
  close();
}

/// قائمة «قصف الروم والمايكات» لصاحب Super Admin.
Future<void> showSuperBombSheet(BuildContext context, String roomId) {
  Future<void> run(String kind) async {
    Navigator.pop(context);
    try {
      await supa.rpc('super_room_fx', params: {'p_room': roomId, 'p_kind': kind});
    } catch (e) {
      if (context.mounted) toast(context, friendlyError(e));
    }
  }

  return showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF1B0509),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('سلطة Super Admin',
              style: TextStyle(color: Color(0xFFFFE9A8), fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 14),
          _sheetBtn('قصف المايكات', 'يظهر التأثير ويُنزَل الجميع عن المايكات وتُقفل كلها', Icons.local_fire_department_rounded,
              const Color(0xFFE11D48), () => run('bomb')),
          const SizedBox(height: 10),
          _sheetBtn('إطلاق الطيور', 'التأثير فقط، دون إنزال أحد عن المايك', Icons.flight_rounded,
              const Color(0xFFF59E0B), () => run('birds')),
        ]),
      ),
    ),
  );
}

Widget _sheetBtn(String t, String s, IconData ic, Color c, VoidCallback f) => InkWell(
      onTap: f,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(16), border: Border.all(color: c)),
        child: Row(children: [
          Icon(ic, color: c, size: 30),
          const SizedBox(width: 12),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
            Text(s, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ])),
        ]),
      ),
    );

// ---------------------------------------------------------------- شاشة الشراء

class SuperAdminScreen extends StatefulWidget {
  const SuperAdminScreen({super.key});
  @override
  State<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends State<SuperAdminScreen> {
  int _gems = 0;
  bool _busy = false;
  DateTime? _exp;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await SuperAdmins.load();
      final w = await supa.from('wallets').select('gems').eq('user_id', myId).maybeSingle();
      if (!mounted) return;
      setState(() {
        _gems = (w?['gems'] as num?)?.toInt() ?? 0;
        _exp = SuperAdmins.expiry(myId);
      });
    } catch (_) {}
  }

  String _fmt(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

  Future<void> _buy(int months, int price) async {
    if (_busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تأكيد الشراء'),
        content: Text('شراء Super Admin لمدة $months أشهر مقابل ${_fmt(price)} ماسة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('شراء')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await supa.rpc('super_admin_buy', params: {'p_months': months});
      await _load();
      if (mounted) toast(context, 'تم تفعيل Super Admin 👑');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  void _offers() => Navigator.push(context, MaterialPageRoute(builder: (_) => const _SuperOffersScreen()));

  @override
  Widget build(BuildContext context) {
    final active = _exp != null && _exp!.isAfter(DateTime.now().toUtc());
    const gold = Color(0xFFF5C76A);
    return Scaffold(
      backgroundColor: const Color(0xFF1B0509),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2A070D),
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Text('Super Admin', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
        GestureDetector(
        behavior: HitTestBehavior.opaque,
          onTap: _offers,
          child: SizedBox(
              height: 230,
              child: const SvgaView(src: kSuperLogoSrc, loop: true)),
        ),
        const Center(
            child: Text('اضغط على الشعار لمشاهدة العروض والتأثيرات',
                style: TextStyle(color: Colors.white54, fontSize: 12))),
        const SizedBox(height: 14),
        if (active)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFF14532D), borderRadius: BorderRadius.circular(14)),
            child: Text('اشتراكك فعّال حتى ${_exp!.toLocal().toString().substring(0, 10)}',
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
          ),
        const SizedBox(height: 14),
        const SuperSuitShowcase(),
        const SizedBox(height: 14),
        _perk('لا يمكن لأحد طردك من أي غرفة، حتى صاحب الغرفة'),
        _perk('لا يمكن إنزالك عن المايك أو إغلاقه أو كتمه، حتى من صاحب الغرفة'),
        _perk('تطرد أي شخص من أي غرفة ما عدا صاحب الغرفة'),
        _perk('أدمن تلقائي في كل غرفة ولا يمكن إزالته'),
        _perk('دخولية متحركة، لقب، شارة نارية بجانب VIP، إطار، وتأثير شارة الشرف'),
        _perk('تأثير «قصف الروم والمايكات» و«إطلاق الطيور» داخل أي غرفة'),
        const SizedBox(height: 16),
        Center(child: Text('رصيدك: ${_fmt(_gems)} ماسة', style: const TextStyle(color: gold, fontWeight: FontWeight.w800))),
        const SizedBox(height: 10),
        _buyBtn('4 أشهر', 300000, () => _buy(4, 300000)),
        const SizedBox(height: 10),
        _buyBtn('6 أشهر', 600000, () => _buy(6, 600000)),
        if (active) const Padding(padding: EdgeInsets.only(top: 10), child: Center(child: Text('الشراء مجدداً يمدّ المدة الحالية', style: TextStyle(color: Colors.white54, fontSize: 12)))),
      ]),
    );
  }

  Widget _perk(String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.verified_rounded, color: Color(0xFFF5C76A), size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: const TextStyle(color: Colors.white, height: 1.4, fontWeight: FontWeight.w600))),
        ]),
      );

  Widget _buyBtn(String label, int price, VoidCallback f) => SizedBox(
        height: 54,
        child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB91C1C), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          onPressed: _busy ? null : f,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
            const SizedBox(width: 14),
            Text('${_fmt(price)} 💎', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: Color(0xFFFFE9A8))),
          ]),
        ),
      );
}

/// عروض Super Admin: صورتا العرض + زر تشغيل التأثيرات.
class _SuperOffersScreen extends StatelessWidget {
  const _SuperOffersScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1B0509),
      appBar: AppBar(
          backgroundColor: const Color(0xFF2A070D),
          foregroundColor: Colors.white,
          title: const Text('عروض Super Admin', style: TextStyle(fontWeight: FontWeight.w900))),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        for (final i in [1, 2])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset('assets/super/offer_$i.webp', fit: BoxFit.fitWidth)),
          ),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB91C1C)),
            onPressed: () => showSuperEntrance(context, name: 'Super Admin'),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('تشغيل الدخولية', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB45309)),
            onPressed: () => showSuperBomb(context, name: 'Super Admin'),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('تشغيل تأثير القصف', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ),
      ]),
    );
  }
}


/// عرض «بدلة Super Admin»: كل العناصر متحركة، ويمكن لأي مستخدم مشاهدتها.
class SuperSuitShowcase extends StatelessWidget {
  final bool dark;
  const SuperSuitShowcase({super.key, this.dark = true});

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : const Color(0xFF1F2937);
    Widget card(String title, Widget child, {double h = 96}) => Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: dark ? const Color(0x33FFFFFF) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x66F5C76A)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(height: h, child: Center(child: child)),
            const SizedBox(height: 6),
            Text(title, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 12.5)),
          ]),
        );
    Widget play(String t, VoidCallback f, Color c) => SizedBox(
          height: 46,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: c),
            onPressed: f,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(t, style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.25,
        children: [
          card('الشارة', const SuperBadge(height: 34)),
          card('اللقب', const SuperTitle(height: 70)),
          card(
              'الإطار',
              FramedAvatar(
                size: 52,
                forceSuper: true,
                child: const CircleAvatar(radius: 26, backgroundColor: Color(0xFF3A2E1E), child: Icon(Icons.person_rounded, color: Color(0xFFBFAE8A))),
              ),
              h: 110),
          card('شارة الشرف', const SuperHonor(size: 52)),
        ],
      ),
      const SizedBox(height: 12),
      play('تشغيل الدخولية', () => showSuperEntrance(context, name: 'Super Admin'), const Color(0xFFB91C1C)),
      const SizedBox(height: 8),
      play('تشغيل قصف المايكات', () => showSuperBomb(context, name: 'Super Admin'), const Color(0xFFB45309)),
    ]);
  }
}
