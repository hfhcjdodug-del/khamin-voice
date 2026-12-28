import 'package:flutter/material.dart';

import '../fx_slots.dart';
import '../main.dart';
import '../rocket.dart';
import '../theme.dart';
import 'rocket_stage_sim.dart';

/// محاكي الصواريخ:
/// ١) «داخل الشارة»: مكان صورة الداعم واسمه فوق الشارة المتحركة (لكل مستوى).
/// ٢) «مكان الشارة بالشاشة»: حجم الشارة ومكانها في واجهة التطبيق وفي الروم.
/// ٣) أيقونة الصاروخ المربعة في الروم وفي الواجهة.
class RocketSimScreen extends StatefulWidget {
  const RocketSimScreen({super.key});
  @override
  State<RocketSimScreen> createState() => _RocketSimScreenState();
}

class _RocketSimScreenState extends State<RocketSimScreen> {
  int _mode = 0; // 0 المسرح، 1 داخل الشارة، 2 مكان الشارة، 3 الأيقونة
  int _lv = 1;
  String _part = 'avatar'; // avatar | name
  String _scr = 'home'; // home | room
  String _icon = 'room';
  final Map<String, RocketTune> _t = {};
  bool _busy = false;

  RocketTune _get(String key, {RocketTune? fallback}) => _t[key] ?? RocketTune.of(key, fallback: fallback);
  void _set(String key, RocketTune v) => setState(() => _t[key] = v);

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      for (final e in _t.entries) {
        await supa.rpc('rocket_tune_set', params: {'p_key': e.key, 'p_x': e.value.x, 'p_y': e.value.y, 'p_w': e.value.w, 'p_size': e.value.size});
      }
      await RocketTune.load();
      _t.clear();
      if (mounted) toast(context, 'تم الحفظ وطُبّق على الجميع');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _slider(String label, double v, double min, double max, ValueChanged<double> f) => Row(children: [
        SizedBox(width: 78, child: Text(label, style: const TextStyle(fontSize: 12))),
        Expanded(child: Slider(value: v.clamp(min, max), min: min, max: max, onChanged: f)),
        SizedBox(width: 44, child: Text(v.toStringAsFixed(2), style: const TextStyle(fontSize: 11))),
      ]);

  Widget _chips<T>(List<(String, T)> items, T cur, ValueChanged<T> f) => SizedBox(
        height: 40,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final it in items)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: ChoiceChip(label: Text(it.$1), selected: cur == it.$2, onSelected: (_) => f(it.$2)),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('محاكي الصواريخ'), actions: [
        if (_mode != 0) TextButton(onPressed: _busy ? null : _save, child: Text(_busy ? '...' : 'حفظ', style: const TextStyle(fontWeight: FontWeight.w900))),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: _chips<int>(const [('المسرح', 0), ('داخل الشارة', 1), ('مكان الشارة بالشاشة', 2), ('أيقونة الصاروخ', 3)], _mode, (v) => setState(() => _mode = v)),
        ),
        if (_mode == 1 || _mode == 2)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
            child: _chips<int>([for (var i = 1; i <= 4; i++) (kRocketNames[i - 1], i)], _lv, (v) => setState(() => _lv = v)),
          ),
        if (_mode == 0)
          Expanded(
            child: RocketStageSim(
              get: (k) => _get(k),
              set: (k, v) => setState(() => _t[k] = v),
              dirty: _t.length,
              busy: _busy,
              onSave: _save,
            ),
          ),
        if (_mode == 1) ..._insideBadge(size),
        if (_mode == 2) ..._onScreen(size),
        if (_mode == 3) ..._iconMode(),
      ]),
    );
  }

  // ---------- ١) داخل الشارة ----------
  List<Widget> _insideBadge(Size size) {
    final key = 'b$_lv:$_part';
    final cur = _get(key);
    return [
      const Padding(
        padding: EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Text('انقر على الصورة أو الاسم ثم اسحبه فوق الشارة، أو استعمل الأشرطة.', style: TextStyle(fontSize: 12, color: C.inkSoft)),
      ),
      Container(
        color: const Color(0xFF2A2A3A),
        padding: const EdgeInsets.symmetric(vertical: 8),
        width: double.infinity,
        child: Center(
          child: RocketBadge(
            level: _lv,
            width: size.width - 24,
            name: 'اسم الداعم',
            tuneOverride: {for (final p in ['avatar', 'name']) p: _get('b$_lv:$p')},
            selected: _part,
            onSelect: (part) => setState(() => _part = part),
            onDrag: (part, f) {
              final k = 'b$_lv:$part';
              final c = _get(k);
              setState(() {
                _part = part;
                _t[k] = c.copy(x: (c.x + f.dx).clamp(0.0, 1.0), y: (c.y + f.dy).clamp(0.0, 1.0));
              });
            },
          ),
        ),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          _chips<String>(const [('الصورة', 'avatar'), ('الاسم', 'name')], _part, (v) => setState(() => _part = v)),
          _slider('الموضع X', cur.x, 0, 1, (v) => _set(key, cur.copy(x: v))),
          _slider('الموضع Y', cur.y, 0, 1, (v) => _set(key, cur.copy(y: v))),
          _slider(_part == 'avatar' ? 'القطر' : 'العرض', cur.w, 0.05, 0.9, (v) => _set(key, cur.copy(w: v))),
          if (_part == 'name') _slider('حجم الخط', cur.size, 6, 40, (v) => _set(key, cur.copy(size: v))),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.copy_all_rounded),
            label: const Text('طبّق تنسيق الصورة والاسم على المستويات الأربعة'),
            onPressed: () => setState(() {
              for (final p in ['avatar', 'name']) {
                final v = _get('b$_lv:$p');
                for (var i = 1; i <= 4; i++) {
                  _t['b$i:$p'] = v;
                }
              }
              toast(context, 'نُسخ التنسيق للأربعة — اضغط «حفظ» لتثبيته');
            }),
          ),
          const SizedBox(height: 6),
          const Text('كلمة «دخول» جزء من تصميم الشارة نفسها، والنقر على الشارة كلها يُدخل المستخدم إلى روم الداعم.',
              style: TextStyle(fontSize: 11, color: C.inkSoft, height: 1.5)),
        ]),
      ),
    ];
  }

  // ---------- ٢) مكان الشارة بالشاشة ----------
  List<Widget> _onScreen(Size size) {
    final key = 'banner:$_scr';
    final cur = _get(key);
    final mockH = (size.height * 0.45).clamp(260.0, 420.0);
    final mockW = mockH * 360 / 806;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
        child: _chips<String>(const [('واجهة التطبيق', 'home'), ('داخل الروم', 'room')], _scr, (v) => setState(() => _scr = v)),
      ),
      Center(
        child: Container(
          width: mockW,
          height: mockH,
          decoration: BoxDecoration(border: Border.all(color: Colors.black26), borderRadius: BorderRadius.circular(8)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(children: [
              Positioned.fill(child: Image.asset('assets/rocket_sim/$_scr.jpg', fit: BoxFit.fill)),
              Builder(builder: (_) {
                final slot = FxSlots.active('rocket:badge$_lv');
                final bw = cur.w * mockW;
                final bh = bw * (slot?.h ?? 200) / (slot?.w ?? 400);
                return Positioned(
                  left: cur.x * mockW - bw / 2,
                  top: cur.y * mockH - bh / 2,
                  width: bw,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (d) => _set(key, cur.copy(x: (cur.x + d.delta.dx / mockW).clamp(0.0, 1.0), y: (cur.y + d.delta.dy / mockH).clamp(0.0, 1.0))),
                    child: IgnorePointer(
                      child: RocketBadge(level: _lv, width: bw, name: 'اسم الداعم'),
                    ),
                  ),
                );
              }),
            ]),
          ),
        ),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          const Text('اسحب الشارة فوق صورة الشاشة لتحديد مكانها، وصغّرها أو كبّرها بشريط الحجم.', style: TextStyle(fontSize: 12, color: C.inkSoft)),
          _slider('الحجم', cur.w, 0.15, 1.2, (v) => _set(key, cur.copy(w: v))),
          _slider('الموضع X', cur.x, 0, 1, (v) => _set(key, cur.copy(x: v))),
          _slider('الموضع Y', cur.y, 0, 1, (v) => _set(key, cur.copy(y: v))),
          const SizedBox(height: 6),
          FilledButton.icon(
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('جرّب الانطلاق على شاشتي الآن'),
            onPressed: () async {
              if (_t.isNotEmpty) {
                await _save();
              }
              Rockets.preview(_lv);
            },
          ),
          const Text('زر التجربة يحفظ ما عدّلته أولاً، ثم يعرض الشارة بالموضع الحقيقي (بيانات وهمية، لا تؤثر على أحد). للتجربة داخل روم ادخل روماً ثم ارجع لهذه الصفحة بزر الرجوع.',
              style: TextStyle(fontSize: 11, color: C.inkSoft, height: 1.5)),
        ]),
      ),
    ];
  }

  // ---------- ٣) الأيقونة ----------
  List<Widget> _iconMode() {
    final key = 'icon:$_icon';
    final cur = _get(key, fallback: RocketTune(x: 0, y: 0, w: 0, size: _icon == 'room' ? 36 : 34));
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
        child: _chips<String>(const [('أيقونة الروم', 'room'), ('أيقونة الواجهة', 'home')], _icon, (v) => setState(() => _icon = v)),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          const SizedBox(height: 8),
          Center(child: RocketIcon(where: _icon, size: cur.size)),
          const SizedBox(height: 8),
          _slider('الحجم', cur.size, 24, 72, (v) => _set(key, cur.copy(size: v))),
          _slider('إزاحة أفقية', cur.x, -60, 60, (v) => _set(key, cur.copy(x: v))),
          _slider('إزاحة رأسية', cur.y, -60, 60, (v) => _set(key, cur.copy(y: v))),
          const Text('معاينة الأيقونة تتبع مستوى الصاروخ الحالي، وتتحدث بعد الحفظ.', style: TextStyle(fontSize: 11, color: C.inkSoft)),
        ]),
      ),
    ];
  }
}
