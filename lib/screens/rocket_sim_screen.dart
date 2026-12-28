import 'package:flutter/material.dart';

import '../main.dart';
import '../rocket.dart';
import '../theme.dart';

/// محاكي الصواريخ: اسحب الصورة والاسم وزر «دخول» فوق الشارة، واضبط أيقونة الصاروخ، ثم احفظ لقاعدة البيانات.
class RocketSimScreen extends StatefulWidget {
  const RocketSimScreen({super.key});
  @override
  State<RocketSimScreen> createState() => _RocketSimScreenState();
}

class _RocketSimScreenState extends State<RocketSimScreen> {
  int _lv = 1;
  String _part = 'avatar'; // avatar | name | enter | icon:room | icon:home
  final Map<String, RocketTune> _t = {}; // مفاتيح كاملة: b1:name ...
  bool _busy = false;

  String _key(String part) => part.startsWith('icon:') ? part : 'b$_lv:$part';
  RocketTune _get(String part) => _t[_key(part)] ?? RocketTune.of(_key(part), fallback: part.startsWith('icon:') ? RocketTune(x: 0, y: 0, w: 0, size: part == 'icon:room' ? 36 : 34) : null);
  void _set(String part, RocketTune v) => setState(() => _t[_key(part)] = v);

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

  @override
  Widget build(BuildContext context) {
    final isIcon = _part.startsWith('icon:');
    final cur = _get(_part);
    final w = MediaQuery.sizeOf(context).width;
    Widget chip(String label, String part) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: ChoiceChip(label: Text(label), selected: _part == part, onSelected: (_) => setState(() => _part = part)),
        );
    Widget slider(String label, double v, double min, double max, ValueChanged<double> f) => Row(children: [
          SizedBox(width: 70, child: Text(label, style: const TextStyle(fontSize: 12))),
          Expanded(child: Slider(value: v.clamp(min, max), min: min, max: max, onChanged: f)),
          SizedBox(width: 44, child: Text(v.toStringAsFixed(2), style: const TextStyle(fontSize: 11))),
        ]);
    return Scaffold(
      appBar: AppBar(title: const Text('محاكي الصواريخ'), actions: [
        TextButton(onPressed: _busy ? null : _save, child: Text(_busy ? '...' : 'حفظ', style: const TextStyle(fontWeight: FontWeight.w900))),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Column(children: [
        SizedBox(
          height: 40,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var i = 1; i <= 4; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(label: Text(kRocketNames[i - 1]), selected: _lv == i, onSelected: (_) => setState(() => _lv = i)),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        const Text('الشارة التي تظهر للجميع عند الانطلاق (اسحب العناصر بإصبعك):', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        const SizedBox(height: 6),
        Container(
          color: const Color(0xFF2A2A3A),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: RocketBadge(
              level: _lv,
              width: w - 24,
              name: 'اسم الداعم',
              tuneOverride: {for (final p in ['avatar', 'name', 'enter']) p: _get(p)},
              selected: isIcon ? null : _part,
              onSelect: (part) => setState(() => _part = part),
              onDrag: (part, f) {
                setState(() => _part = part);
                final c = _get(part);
                _set(part, c.copy(x: (c.x + f.dx).clamp(0.0, 1.0), y: (c.y + f.dy).clamp(0.0, 1.0)));
              },
            ),
          ),
        ),
          ]),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(12), children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            chip('الصورة', 'avatar'),
            chip('الاسم', 'name'),
            chip('زر دخول', 'enter'),
            chip('أيقونة الروم', 'icon:room'),
            chip('أيقونة الواجهة', 'icon:home'),
          ]),
        ),
        if (!isIcon) ...[
          slider('الموضع X', cur.x, 0, 1, (v) => _set(_part, cur.copy(x: v))),
          slider('الموضع Y', cur.y, 0, 1, (v) => _set(_part, cur.copy(y: v))),
          slider(_part == 'avatar' ? 'القطر' : 'العرض', cur.w, 0.05, 0.9, (v) => _set(_part, cur.copy(w: v))),
          if (_part != 'avatar') slider('حجم الخط', cur.size, 8, 40, (v) => _set(_part, cur.copy(size: v))),
        ] else ...[
          const SizedBox(height: 8),
          Center(child: RocketIcon(where: _part.split(':').last, size: cur.size)),
          const SizedBox(height: 4),
          slider('الحجم', cur.size, 24, 72, (v) => _set(_part, cur.copy(size: v))),
          slider('إزاحة أفقية', cur.x, -60, 60, (v) => _set(_part, cur.copy(x: v))),
          slider('إزاحة رأسية', cur.y, -60, 60, (v) => _set(_part, cur.copy(y: v))),
          const Text('معاينة الأيقونة أعلاه تتبع مستوى الصاروخ الحالي في التطبيق، وتُحدَّث بعد الحفظ.', style: TextStyle(fontSize: 11, color: C.inkSoft)),
        ],
        const SizedBox(height: 14),
        const SizedBox(height: 8),
        if (!isIcon)
          OutlinedButton.icon(
            icon: const Icon(Icons.copy_all_rounded),
            label: const Text('طبّق هذا التنسيق على المستويات الأربعة'),
            onPressed: () => setState(() {
              for (final p in ['avatar', 'name', 'enter']) {
                final v = _get(p);
                for (var i = 1; i <= 4; i++) {
                  _t['b$i:$p'] = v;
                }
              }
              toast(context, 'نُسخ التنسيق للأربعة — اضغط «حفظ» لتثبيته');
            }),
          ),
        const SizedBox(height: 8),
        const Text('الملفات نفسها (أيقونة الصاروخ وشارة الانطلاق) ترفعها من استوديو التأثيرات ← قسم الصواريخ.', style: TextStyle(fontSize: 12, color: C.inkSoft, height: 1.5)),
          ]),
        ),
      ]),
    );
  }
}
