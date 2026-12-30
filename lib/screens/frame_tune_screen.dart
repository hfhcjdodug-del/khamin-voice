import 'package:flutter/material.dart';

import '../frame_tune.dart';
import '../honor_frames_meta.dart';
import '../main.dart';
import '../theme.dart';
import 'entry_tune_screen.dart';
import 'fx_studio_screen.dart';
import 'emoji_studio_screen.dart';
import 'celebrate_studio_screen.dart';
import 'vip_tools.dart';

/// قائمة كل الإطارات القابلة للضبط: إطارات المتجر، إطارات VIP، إطارات مستوى الشرف.
class FrameTuneListScreen extends StatefulWidget {
  const FrameTuneListScreen({super.key});
  @override
  State<FrameTuneListScreen> createState() => _FrameTuneListScreenState();
}

class _FrameTuneListScreenState extends State<FrameTuneListScreen> {
  List<Map<String, dynamic>> _store = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await FrameTune.load(force: true);
      final r = await supa.from('store_items').select('code,name,num').eq('kind', 'frame').order('sort');
      _store = List<Map<String, dynamic>>.from(r);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Widget _tile(String title, String key, FrameTuneScreenArgs a) {
    final t = FrameTune.of(key);
    final tuned = t.scale != 1 || t.dx != 0 || t.dy != 0;
    return ListTile(
      tileColor: C.glass,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(tuned ? 'مضبوط · حجم ${t.scale.toStringAsFixed(2)}' : 'بلا ضبط (الافتراضي)', style: TextStyle(color: tuned ? const Color(0xFF15803D) : C.inkSoft)),
      trailing: SizedBox(width: 56, height: 56, child: Center(child: _sample(a, 36))),
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => FrameTuneScreen(args: a)));
        if (mounted) setState(() {});
      },
    );
  }

  Widget _sample(FrameTuneScreenArgs a, double size) => FramedAvatar(
        size: size,
        selFrame: a.selFrame,
        vipLevel: a.vipLevel,
        honorKey: a.honorKey,
        forceSuper: a.forceSuper,
        child: const SampleFace(),
      );

  Widget _h(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: C.ink)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ضبط الإطارات (محاكاة)')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : ListView(padding: const EdgeInsets.all(12), children: [
              ListTile(
                tileColor: const Color(0xFFDCFCE7),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                leading: const Icon(Icons.movie_creation_rounded),
                title: const Text('استوديو التأثيرات', style: TextStyle(fontWeight: FontWeight.w900)),
                subtitle: const Text('رفع دخوليات ومظاهر SVGA ونشرها مباشرة'),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FxStudioScreen())),
              ),
              const SizedBox(height: 8),
              ListTile(
                tileColor: const Color(0xFFFCE7F3),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                leading: const Icon(Icons.celebration_rounded),
                title: const Text('استوديو التهنئة والإعلانات', style: TextStyle(fontWeight: FontWeight.w900)),
                subtitle: const Text('تهنئة المستوى والشرف وVIP وSuper Admin، وإعلان فوز المزرعة'),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CelebrateStudioScreen())),
              ),
              const SizedBox(height: 8),
              ListTile(
                tileColor: const Color(0xFFE0E7FF),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                leading: const Icon(Icons.emoji_emotions_rounded),
                title: const Text('استوديو الإيموجي والألعاب', style: TextStyle(fontWeight: FontWeight.w900)),
                subtitle: const Text('خانات إيموجي متحرك، نرد/زار/حجر ورقة مقص، سحر مضحك، مع التسعير'),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EmojiStudioScreen())),
              ),
              const SizedBox(height: 8),
              ListTile(
                tileColor: const Color(0xFFFEF3C7),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                leading: const Icon(Icons.badge_rounded),
                title: const Text('ضبط اسم الدخوليات', style: TextStyle(fontWeight: FontWeight.w900)),
                subtitle: const Text('مكان الاسم وحجمه ولونه وخطه داخل كل دخولية'),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EntryTuneListScreen())),
              ),
              _h('إطار Super Admin'),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _tile('إطار Super Admin', 'super', const FrameTuneScreenArgs(key: 'super', label: 'Super Admin', forceSuper: true)),
              ),
              _h('موجات الصوت حول المايك'),
              for (final w in ['2', '3', '4', '5', '6', 'super'])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _tile(w == 'super' ? 'موجات Super Admin' : 'موجات VIP $w', 'wave:$w',
                      FrameTuneScreenArgs(key: 'wave:$w', label: w == 'super' ? 'موجات Super Admin' : 'موجات VIP $w', selFrame: 'none', waveKey: w)),
                ),
              _h('إطارات المتجر'),
              for (final it in _store)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _tile('إطار رقم ${it['num'] ?? '-'} · ${it['name']}', '${it['code']}',
                      FrameTuneScreenArgs(key: '${it['code']}', label: '${it['name']}', selFrame: '${it['code']}')),
                ),
              _h('إطارات VIP'),
              for (var l = 1; l <= 6; l++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _tile('إطار VIP $l', 'vip:$l', FrameTuneScreenArgs(key: 'vip:$l', label: 'VIP $l', selFrame: 'auto', vipLevel: l)),
                ),
              _h('إطارات مستوى الشرف'),
              for (final k in kHonorFrame.keys)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _tile('شرف · $k', 'hon:$k', FrameTuneScreenArgs(key: 'hon:$k', label: k, selFrame: 'auto', honorKey: k)),
                ),
            ]),
    );
  }
}

class FrameTuneScreenArgs {
  final String key, label;
  final String? selFrame;
  final int vipLevel;
  final String? honorKey;
  final bool forceSuper;
  final String? waveKey;
  const FrameTuneScreenArgs({required this.key, required this.label, this.selFrame, this.vipLevel = 0, this.honorKey, this.forceSuper = false, this.waveKey});
}

/// وجه تجريبي بدل صورة شخصية حقيقية.
class SampleFace extends StatelessWidget {
  const SampleFace({super.key});
  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFF8EC5FC), Color(0xFFE0C3FC)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: Center(child: Icon(Icons.person_rounded, color: Colors.white, size: 22)),
      );
}

/// المحاكاة: الإطار فوق صورة تجريبية بأحجام الأماكن الفعلية في التطبيق، مع منزلقات الحجم والإزاحة.
class FrameTuneScreen extends StatefulWidget {
  final FrameTuneScreenArgs args;
  const FrameTuneScreen({super.key, required this.args});
  @override
  State<FrameTuneScreen> createState() => _FrameTuneScreenState();
}

class _FrameTuneScreenState extends State<FrameTuneScreen> {
  late double _s, _dx, _dy;
  bool _dark = false, _busy = false;
  double _s0 = 1;

  // (الاسم، الحجم) كما في التطبيق
  static const _places = [
    ('مقعد في الغرفة', kSeatAvatar),
    ('قائمة المتحدثين', 38.0),
    ('إشعار / عائلة', 44.0),
    ('بطاقة مستخدم', 72.0),
    ('ملفي الشخصي', 98.0),
  ];

  @override
  void initState() {
    super.initState();
    final t = FrameTune.of(widget.args.key);
    _s = t.scale;
    _dx = t.dx;
    _dy = t.dy;
  }

  FrameTune get _t => FrameTune(_s, _dx, _dy);

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await FrameTune.save(widget.args.key, _t);
      if (mounted) toast(context, 'تم الحفظ');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _reset() async {
    setState(() => _busy = true);
    try {
      await FrameTune.reset(widget.args.key);
      setState(() {
        _s = 1;
        _dx = 0;
        _dy = 0;
      });
      if (mounted) toast(context, 'عاد للافتراضي');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _slider(String label, double v, double min, double max, ValueChanged<double> on) => Row(children: [
        SizedBox(width: 64, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800))),
        Expanded(child: Slider(value: v.clamp(min, max), min: min, max: max, divisions: ((max - min) * 200).round(), activeColor: C.pink, onChanged: on)),
        SizedBox(width: 48, child: Text(v.toStringAsFixed(3), style: const TextStyle(fontSize: 12))),
      ]);

  @override
  Widget build(BuildContext context) {
    final a = widget.args;
    return Scaffold(
      appBar: AppBar(title: Text('ضبط: ${a.label}'), actions: [
        IconButton(tooltip: 'خلفية داكنة/فاتحة', icon: Icon(_dark ? Icons.light_mode : Icons.dark_mode), onPressed: () => setState(() => _dark = !_dark)),
      ]),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (_) => _s0 = _s,
          onScaleUpdate: (d) => setState(() {
            _dx = (_dx + d.focalPointDelta.dx / 98).clamp(-0.3, 0.3);
            _dy = (_dy + d.focalPointDelta.dy / 98).clamp(-0.3, 0.3);
            if (d.pointerCount > 1) _s = (_s0 * d.scale).clamp(0.6, 1.6);
          }),
          child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          decoration: BoxDecoration(color: _dark ? const Color(0xFF1B1530) : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.glassBorder)),
          child: Wrap(alignment: WrapAlignment.center, spacing: 22, runSpacing: 22, children: [
            for (final p in _places)
              Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  width: p.$2 * 1.9,
                  height: p.$2 * 1.9,
                  child: Center(
                    child: FramedAvatar(
                      size: p.$2,
                      selFrame: a.selFrame,
                      vipLevel: a.vipLevel,
                      honorKey: a.honorKey,
                      forceSuper: a.forceSuper,
                      forceWave: a.waveKey != null,
                      waveKey: a.waveKey,
                      tune: _t,
                      child: const SampleFace(),
                    ),
                  ),
                ),
                Text('${p.$1} (${p.$2.toStringAsFixed(0)})', style: TextStyle(fontSize: 11, color: _dark ? Colors.white70 : C.inkSoft)),
              ]),
          ]),
        ),
        ),
        const SizedBox(height: 14),
        const Text('اسحب الإطار بإصبعك لتحريكه وكبّره بإصبعين على المعاينة.', style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
        _slider('الحجم', _s, 0.6, 1.6, (v) => setState(() => _s = v)),
        _slider('أفقي', _dx, -0.3, 0.3, (v) => setState(() => _dx = v)),
        _slider('عمودي', _dy, -0.3, 0.3, (v) => setState(() => _dy = v)),
        const SizedBox(height: 10),
        const Text('القيم نسب من حجم الصورة، فتنطبق على كل الأماكن معًا. الصورة التجريبية دائرة ثابتة؛ اجعل الإطار يحيط بها بإحكام في الأحجام كلها.',
            style: TextStyle(fontSize: 12, color: C.inkSoft)),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: _busy ? null : _reset, child: const Text('إعادة الافتراضي'))),
          const SizedBox(width: 10),
          Expanded(child: FilledButton(onPressed: _busy ? null : _save, child: const Text('حفظ'))),
        ]),
      ]),
    );
  }
}
