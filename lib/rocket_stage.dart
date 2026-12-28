import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'fx_slots.dart';
import 'main.dart';
import 'rocket.dart';
import 'svga.dart';
import 'theme.dart';

/// أسماء عناصر المسرح كما تظهر في المحاكي.
const kStageLabels = <String, String>{
  'stage:lv1': 'خانة المستوى 1',
  'stage:lv2': 'خانة المستوى 2',
  'stage:lv3': 'خانة المستوى 3',
  'stage:lv4': 'خانة المستوى 4',
  'stage:pad': 'الصاروخ على المنصة',
  'stage:tube': 'حشوة الأنبوب',
  'stage:pct': 'نسبة الامتلاء',
  'stage:help': 'زر ؟ (الشرح)',
  'stage:title': 'اسم الصاروخ',
  'stage:rem': 'المتبقي',
  'stage:av1': 'صورة المركز 1',
  'stage:av2': 'صورة المركز 2',
  'stage:av3': 'صورة المركز 3',
  'stage:nm1': 'اسم المركز 1',
  'stage:nm2': 'اسم المركز 2',
  'stage:nm3': 'اسم المركز 3',
  'stage:gm1': 'جواهر المركز 1',
  'stage:gm2': 'جواهر المركز 2',
  'stage:gm3': 'جواهر المركز 3',
};

/// مسرح الصاروخ: خلفية SVGA من الاستوديو (rocket:stage) وفوقها عناصر حيّة
/// تُوضع كلها بنسب من المسرح، فتبدو بنفس الشكل على كل الأجهزة.
class RocketStageView extends StatelessWidget {
  final int level, need, filled;
  final double progress;
  final List<Map<String, dynamic>> top;
  final Animation<double>? ignite;
  final RocketTune Function(String key) tune;
  final String? selected;
  final bool bounds, guides;
  final void Function(String key)? onSelect;
  final void Function(String key, Offset frac)? onDrag;
  final void Function(String key, double scale)? onScale;
  final void Function(String key)? onScaleBegin;
  final VoidCallback? onHelp;

  const RocketStageView({
    super.key,
    required this.level,
    required this.need,
    required this.filled,
    required this.progress,
    required this.top,
    required this.tune,
    this.ignite,
    this.selected,
    this.bounds = false,
    this.guides = false,
    this.onSelect,
    this.onDrag,
    this.onScale,
    this.onScaleBegin,
    this.onHelp,
  });

  bool get _edit => onSelect != null;

  @override
  Widget build(BuildContext context) {
    final bg = FxSlots.active('rocket:stage');
    final cw = (bg?.w ?? 720).toDouble(), ch = (bg?.h ?? 1561).toDouble();
    return LayoutBuilder(builder: (context, bc) {
      final sc = math.min(bc.maxWidth / cw, bc.maxHeight / ch);
      final W = cw * sc, H = ch * sc, k = W / 360;
      final col = kRocketColors[(level - 1).clamp(0, 3)];

      Widget el(String key, double wPx, double hPx, Widget child, {HitTestBehavior? hit}) {
        final t = tune(key);
        final sel = selected == key;
        final showBox = sel || (bounds && _edit);
        Widget body = Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
          child,
          if (showBox)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: sel ? const Color(0xFFFDE047) : Colors.white54, width: sel ? 2 : 1),
                    color: sel ? const Color(0x22FDE047) : null,
                  ),
                ),
              ),
            ),
          if (sel)
            Positioned(
              top: -16,
              left: 0,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  color: const Color(0xFFFDE047),
                  child: Text(kStageLabels[key] ?? key, style: const TextStyle(fontSize: 9, color: Colors.black, fontWeight: FontWeight.w900), maxLines: 1),
                ),
              ),
            ),
        ]);
        if (_edit) {
          body = GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => onSelect!(key),
            onScaleStart: (_) {
              onSelect!(key);
              onScaleBegin?.call(key);
            },
            onScaleUpdate: (d) {
              if (d.focalPointDelta != Offset.zero) onDrag?.call(key, Offset(d.focalPointDelta.dx / W, d.focalPointDelta.dy / H));
              if (d.pointerCount >= 2) onScale?.call(key, d.scale);
            },
            child: body,
          );
        } else if (hit != null) {
          body = GestureDetector(behavior: hit, onTap: key == 'stage:help' ? onHelp : null, child: body);
        }
        return Positioned(left: t.x * W - wPx / 2, top: t.y * H - hPx / 2, width: wPx, height: hPx, child: body);
      }

      Widget rocketImg(int lv, {int maxDim = 384}) {
        final s = FxSlots.active('rocket:icon$lv');
        if (s?.url != null) return SvgaView(key: ValueKey(s!.url), src: s.url!, loop: true, maxDim: maxDim);
        return FittedBox(child: Text('🚀', style: TextStyle(fontSize: 60, color: kRocketColors[(lv - 1).clamp(0, 3)])));
      }

      Widget txt(String s, double size, Color c, {double weight = 900}) => FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(s,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(color: c, fontWeight: FontWeight.values[(weight ~/ 100 - 1).clamp(0, 8)], fontSize: size * k, shadows: const [Shadow(color: Colors.black87, blurRadius: 4)])),
          );

      final children = <Widget>[];

      // الخلفية
      children.add(Positioned.fill(
        child: IgnorePointer(
          child: bg?.url != null
              ? SvgaView(key: ValueKey(bg!.url), src: bg.url!, loop: true, maxDim: 768)
              : Container(
                  decoration: const BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B1140), Color(0xFF4C1D95), Color(0xFF1B1140)])),
                  child: const Align(
                    alignment: Alignment(0, -0.9),
                    child: Text('ارفع خلفية المسرح من استوديو التأثيرات (rocket:stage)', style: TextStyle(color: Colors.white38, fontSize: 11)),
                  ),
                ),
        ),
      ));

      if (guides) children.add(Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _GuidePainter()))));

      // خانات المستويات
      for (var i = 1; i <= 4; i++) {
        final t = tune('stage:lv$i');
        final d = t.w * W;
        final cur = i == level;
        children.add(el(
            'stage:lv$i',
            d,
            d,
            Opacity(
              opacity: cur ? 1 : 0.55,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(d * 0.12),
                  boxShadow: cur ? [BoxShadow(color: kRocketColors[i - 1].withOpacity(0.7), blurRadius: 14, spreadRadius: 1)] : null,
                ),
                child: IgnorePointer(child: Padding(padding: EdgeInsets.all(d * 0.06), child: rocketImg(i, maxDim: 192))),
              ),
            )));
      }

      // الصاروخ على المنصة
      {
        final t = tune('stage:pad');
        final s = FxSlots.active('rocket:icon$level');
        final pw = t.w * W;
        final ph = pw * (s?.h ?? 450) / (s?.w ?? 400);
        children.add(el(
            'stage:pad',
            pw,
            ph,
            AnimatedBuilder(
              animation: ignite ?? const AlwaysStoppedAnimation<double>(0),
              builder: (_, __) {
                final g = ignite?.value ?? 0;
                final lit = g > 0 && g < 1;
                final shake = lit ? math.sin(g * 90) * 2.5 * k : 0.0;
                return Stack(clipBehavior: Clip.none, children: [
                  if (lit)
                    Positioned(
                      left: pw * 0.2,
                      right: pw * 0.2,
                      top: ph * 0.78,
                      height: ph * (0.25 + 0.55 * math.min(1.0, g * 3)),
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(pw),
                            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
                              Colors.white.withOpacity(0.95),
                              const Color(0xFFFDE047).withOpacity(0.9),
                              const Color(0xFFF97316).withOpacity(0.7),
                              Colors.transparent,
                            ]),
                            boxShadow: [BoxShadow(color: const Color(0xFFF97316).withOpacity(0.6), blurRadius: 30 * k)],
                          ),
                        ),
                      ),
                    ),
                  Positioned.fill(
                    child: Transform.translate(
                      offset: Offset(shake, 0),
                      child: Transform.scale(scale: 1 + (lit ? 0.04 * math.sin(g * math.pi) : 0), child: IgnorePointer(child: rocketImg(level, maxDim: 512))),
                    ),
                  ),
                ]);
              },
            )));
      }

      // اسم الصاروخ والمتبقي
      children.add(el('stage:title', tune('stage:title').w * W, tune('stage:title').size * k * 1.7,
          IgnorePointer(child: txt(Rockets.nameOf(level), tune('stage:title').size, Colors.white))));
      children.add(el('stage:rem', tune('stage:rem').w * W, tune('stage:rem').size * k * 1.7,
          IgnorePointer(child: txt('تبقّى ${(need - filled).clamp(0, need)} 💎', tune('stage:rem').size, const Color(0xFFFDE047)))));

      // الأنبوب
      {
        final t = tune('stage:tube');
        final tw = t.w * W, th = t.size / 100 * H;
        final p = progress.clamp(0.0, 1.0);
        children.add(el(
            'stage:tube',
            tw,
            th,
            IgnorePointer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(tw * 0.45),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    heightFactor: p,
                    widthFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [col, Color.lerp(col, Colors.white, 0.55)!]),
                        boxShadow: [BoxShadow(color: col.withOpacity(0.8), blurRadius: 10)],
                      ),
                    ),
                  ),
                ),
              ),
            )));
      }
      children.add(el('stage:pct', tune('stage:pct').w * W, tune('stage:pct').size * k * 1.7,
          IgnorePointer(child: txt('${(progress.clamp(0.0, 1.0) * 100).floor()}%', tune('stage:pct').size, Colors.white))));

      // زر الشرح
      {
        final t = tune('stage:help');
        final d = t.w * W;
        children.add(el('stage:help', d, d, const SizedBox.expand(), hit: HitTestBehavior.opaque));
      }

      // المراكز الثلاثة
      for (var i = 1; i <= 3; i++) {
        if (top.length < i) continue;
        final u = top[i - 1];
        final nm = '${u['name'] ?? ''}';
        final ta = tune('stage:av$i');
        final d = ta.w * W;
        children.add(el('stage:av$i', d, d, IgnorePointer(child: ClipOval(child: Avatar(name: nm, url: u['avatar_url'] as String?, size: d)))));
        final tn = tune('stage:nm$i');
        children.add(el('stage:nm$i', tn.w * W, tn.size * k * 1.7, IgnorePointer(child: txt(nm, tn.size, Colors.white))));
        final tg = tune('stage:gm$i');
        children.add(el('stage:gm$i', tg.w * W, tg.size * k * 1.7, IgnorePointer(child: txt('${u['gems'] ?? 0} 💎', tg.size, const Color(0xFFFDE047)))));
      }

      return Center(child: SizedBox(width: W, height: H, child: Stack(clipBehavior: Clip.none, children: children)));
    });
  }
}

class _GuidePainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      c.drawLine(Offset(s.width * i / 4, 0), Offset(s.width * i / 4, s.height), p);
      c.drawLine(Offset(0, s.height * i / 4), Offset(s.width, s.height * i / 4), p);
    }
    final m = Paint()
      ..color = const Color(0x66FDE047)
      ..strokeWidth = 1;
    c.drawLine(Offset(s.width / 2, 0), Offset(s.width / 2, s.height), m);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

void showRocketHelp(BuildContext context) => showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5B21B6), Color(0xFF1B1140)]),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFFDE047), width: 1.4),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Center(child: Text('🚀 كيف يعمل الصاروخ؟', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18))),
            const SizedBox(height: 12),
            for (final t in const [
              'كل هدية بالجواهر ترسلها في أي روم تُملأ بها حشوة الصاروخ العالمي.',
              'عندما يمتلئ الأنبوب ينطلق الصاروخ أمام الجميع، وتظهر شارة أكثر ثلاثة داعمين.',
              'يعود إلى كل داعم ربع ما دعم به من جواهر.',
              'أصحاب المراكز الثلاثة الأولى تزداد نقاط شرفهم، ومعها رسالة تهنئة.',
              'بعد الانطلاق يأتي الصاروخ التالي مباشرة ويبدأ من جديد، والمستويات الأعلى تحتاج جواهر أكثر.',
              'اضغط على شارة الانطلاق لتدخل روم الداعم.',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('✦ ', style: TextStyle(color: Color(0xFFFDE047))),
                  Expanded(child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.6))),
                ]),
              ),
            const SizedBox(height: 6),
            Center(child: FilledButton(onPressed: () => Navigator.pop(c), child: const Text('فهمت'))),
          ]),
        ),
      ),
    );

class RocketStagePage extends StatefulWidget {
  const RocketStagePage({super.key});
  @override
  State<RocketStagePage> createState() => _RocketStagePageState();
}

class _RocketStagePageState extends State<RocketStagePage> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _s;
  Timer? _t;
  late final AnimationController _ig;
  int? _frozen; // مستوى الصاروخ أثناء الانطلاق
  Map<String, dynamic>? _seen;

  @override
  void initState() {
    super.initState();
    _ig = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));
    _seen = Rockets.launched.value;
    Rockets.launched.addListener(_onLaunch);
    _load();
    _t = Timer.periodic(const Duration(seconds: 3), (_) => _load());
  }

  void _onLaunch() {
    final l = Rockets.launched.value;
    if (l == null || identical(l, _seen) || !mounted) return;
    _seen = l;
    setState(() => _frozen = (l['level'] as num).toInt());
    _ig.forward(from: 0).whenComplete(() {
      if (mounted) setState(() => _frozen = null);
    });
  }

  @override
  void dispose() {
    Rockets.launched.removeListener(_onLaunch);
    _t?.cancel();
    _ig.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = Map<String, dynamic>.from(await supa.rpc('rocket_state') as Map);
      if (mounted) setState(() => _s = s);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final lv = _frozen ?? (s == null ? Rockets.level : (s['level'] as num).toInt());
    final need = s == null ? Rockets.need : (s['need'] as num).toInt();
    final filled = s == null ? Rockets.filled : (s['filled'] as num).toInt();
    final top = List<Map<String, dynamic>>.from((s?['top'] as List?) ?? const []);
    return Scaffold(
      backgroundColor: const Color(0xFF12082B),
      body: AnimatedBuilder(
        animation: Listenable.merge([FxSlots.rev, RocketTune.rev, Rockets.rev]),
        builder: (_, __) => Stack(fit: StackFit.expand, children: [
          Positioned.fill(
            child: SafeArea(
              child: RocketStageView(
                level: lv,
                need: need,
                filled: filled,
                progress: _frozen != null ? 1 : (need <= 0 ? 0 : filled / need),
                top: top,
                ignite: _ig,
                tune: (k) => RocketTune.of(k),
                onHelp: () => showRocketHelp(context),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.black45),
                icon: const Icon(Icons.arrow_forward_rounded, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
