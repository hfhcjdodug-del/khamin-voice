import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../anim_frames.dart';
import '../main.dart';
import '../media.dart';
import '../svga.dart';
import '../theme.dart';
import 'anim_frames_screen.dart';
import 'frame_tune_screen.dart' show SampleFace;

/// استوديو الإطارات المتحركة.
class AnimFrameStudioScreen extends StatefulWidget {
  const AnimFrameStudioScreen({super.key});
  @override
  State<AnimFrameStudioScreen> createState() => _AnimFrameStudioScreenState();
}

class _AnimFrameStudioScreenState extends State<AnimFrameStudioScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await AnimFrames.load(force: true);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _edit(Map<String, dynamic>? f) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => _EditFrame(frame: f)));
    await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('استوديو الإطارات المتحركة')),
        floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(null), icon: const Icon(Icons.add), label: const Text('إطار جديد')),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: C.pink))
            : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
                if (AnimFrames.m.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Text('لا توجد إطارات بعد. اضغط «إطار جديد».', textAlign: TextAlign.center)),
                for (final f in AnimFrames.m.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      tileColor: C.glass,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      minVerticalPadding: 16,
                      leading: AnimFrameRing(size: 34, frame: f, child: const SampleFace()),
                      title: Text('${f['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text('${f['published'] == true ? (f['active'] == true ? 'منشور' : 'متوقف') : 'مسودة'} · ${List<String>.from(f['places'] as List).map((p) => kAnimPlaceNames[p] ?? p).join('، ')}'),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => _edit(f),
                    ),
                  ),
              ]),
      );
}

class _EditFrame extends StatefulWidget {
  final Map<String, dynamic>? frame;
  const _EditFrame({this.frame});
  @override
  State<_EditFrame> createState() => _EditFrameState();
}

class _EditFrameState extends State<_EditFrame> {
  late final Map<String, dynamic> _f = {
    'name': '',
    'intro_url': null,
    'loop_url': '',
    'cut_frame': 0,
    'places': ['store'],
    'vip_min': 1,
    'published': false,
    'active': true,
    'sort': 0,
    ...?widget.frame,
  };
  late final Map<String, List<double>> _tune = {
    for (final k in ['loop', 'intro']) k: animTune(widget.frame?['tune'] is Map ? Map<String, dynamic>.from(widget.frame!['tune'] as Map) : null, k)
  };
  late final List<Map<String, dynamic>> _prices = [
    for (final p in (widget.frame?['prices'] as List?) ?? [{'days': 0, 'price': 100, 'cur': 'gems'}]) Map<String, dynamic>.from(p as Map)
  ];
  late final _name = TextEditingController(text: '${_f['name']}');
  int _frames = 0, _replay = 0;
  String _edit = 'loop';
  double _s0 = 1;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _count();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _count() async {
    final u = '${_f['loop_url'] ?? ''}';
    if (u.isEmpty) return;
    try {
      final mv = await SvgaMovie.load(u);
      if (mounted) setState(() => _frames = mv.frames);
    } catch (_) {}
  }

  Future<void> _guard(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upload(String key) => _guard(() async {
        final r = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
        final file = r?.files.single;
        if (file == null || file.bytes == null) return;
        if (!file.name.toLowerCase().endsWith('.svga') || file.bytes!.length > 15 * 1024 * 1024) {
          if (mounted) toast(context, 'اختر ملف .svga لا يتجاوز 15 ميغا');
          return;
        }
        try {
          await SvgaMovie.decode(file.bytes!);
        } catch (_) {
          if (mounted) toast(context, 'ملف SVGA غير صالح');
          return;
        }
        final url = await uploadMedia(bucket: 'game-media', folder: 'anim_frames', bytes: file.bytes!, ext: 'svga', contentType: 'application/octet-stream');
        if (!mounted) return;
        setState(() {
          _f[key] = url;
          if (key == 'loop_url') _f['cut_frame'] = 0;
          _replay++;
        });
        await _count();
      });

  Future<void> _save(bool publish) => _guard(() async {
        if (_name.text.trim().isEmpty || '${_f['loop_url'] ?? ''}'.isEmpty) {
          toast(context, 'اكتب الاسم وارفع ملف الإطار');
          return;
        }
        final id = await supa.rpc('anim_frame_save', params: {
          'p': {..._f, 'name': _name.text.trim(), 'tune': _tune, 'prices': _prices, 'published': publish}
        });
        if (!mounted) return;
        setState(() {
          _f['id'] = id;
          _f['published'] = publish;
        });
        await AnimFrames.load(force: true);
        if (mounted) toast(context, publish ? 'نُشر للناس' : 'حُفظ كمسودة');
      });

  Future<void> _grant() async {
    final num = TextEditingController(), days = TextEditingController(text: '30');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('منح الإطار لمستخدم'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: num, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'آيدي المستخدم')),
          TextField(controller: days, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عدد الأيام (0 = دائم)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('منح')),
        ],
      ),
    );
    final n = int.tryParse(num.text.trim());
    if (ok != true || n == null) return;
    await _guard(() async {
      await supa.rpc('anim_frame_grant', params: {'p_num': n, 'p_id': _f['id'], 'p_days': int.tryParse(days.text.trim()) ?? 0});
      if (mounted) toast(context, 'وصل إلى حقيبته');
    });
  }

  Widget _h(String t) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 8), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w900)));

  @override
  Widget build(BuildContext context) {
    final hasIntro = '${_f['intro_url'] ?? ''}'.isNotEmpty;
    final hasLoop = '${_f['loop_url'] ?? ''}'.isNotEmpty;
    final cut = (_f['cut_frame'] as num).toInt();
    final editKey = hasIntro ? _edit : 'loop';
    final t = _tune[editKey]!;
    const av = 90.0;
    final preview = {..._f, 'tune': _tune};
    return Scaffold(
      appBar: AppBar(title: Text(widget.frame == null ? 'إطار جديد' : '${_f['name']}')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (_) => _s0 = t[0],
          onScaleUpdate: (u) => setState(() {
            t[1] = (t[1] + u.focalPointDelta.dx / av).clamp(-2.0, 2.0);
            t[2] = (t[2] + u.focalPointDelta.dy / av).clamp(-2.0, 2.0);
            if (u.pointerCount > 1) t[0] = (_s0 * u.scale).clamp(0.6, 4.0);
          }),
          child: Container(
            height: 280,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: const Color(0xFF0B1033), borderRadius: BorderRadius.circular(18)),
            child: AnimFrameRing(key: ValueKey('$_replay|${_f['loop_url']}|${_f['intro_url']}|$cut'), size: av, frame: preview, playIntro: true, child: const SampleFace()),
          ),
        ),
        Row(children: [
          TextButton.icon(onPressed: () => setState(() => _replay++), icon: const Icon(Icons.mic_rounded), label: const Text('جرّب الصعود على المايك')),
          const Spacer(),
          TextButton(onPressed: () => setState(() => _tune[editKey] = [1.7, 0, 0]), child: const Text('افتراضي')),
        ]),
        const Text('اسحب بإصبعك للتحريك، وبإصبعين للتكبير.', style: TextStyle(fontSize: 12)),
        if (hasIntro)
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'intro', label: Text('ضبط الدخولية')), ButtonSegment(value: 'loop', label: Text('ضبط الإطار'))],
            selected: {_edit},
            onSelectionChanged: (s) => setState(() => _edit = s.first),
          ),
        Row(children: [
          const Text('الحجم'),
          Expanded(child: Slider(value: t[0].clamp(0.6, 4.0), min: 0.6, max: 4, onChanged: (v) => setState(() => t[0] = v))),
        ]),
        _h('الملفات (SVGA)'),
        OutlinedButton.icon(onPressed: _busy ? null : () => _upload('loop_url'), icon: const Icon(Icons.upload_rounded), label: Text(hasLoop ? 'تغيير ملف الإطار ✓' : 'رفع ملف الإطار (أو الملف الكامل)')),
        OutlinedButton.icon(onPressed: _busy ? null : () => _upload('intro_url'), icon: const Icon(Icons.upload_rounded), label: Text(hasIntro ? 'تغيير ملف الدخولية ✓' : 'ملف دخولية منفصل (اختياري)')),
        if (hasIntro) TextButton(onPressed: () => setState(() => _f['intro_url'] = null), child: const Text('حذف ملف الدخولية المنفصل')),
        if (!hasIntro && _frames > 2) ...[
          _h('القص: أين ينتهي الالتفاف؟'),
          Text(cut == 0 ? 'بلا قص: يعمل الملف كله متكرراً' : 'الدخولية: اللقطات 1 - $cut ، ثم يبقى ويتكرر ${cut + 1} - $_frames'),
          Slider(
            value: cut.toDouble().clamp(0, (_frames - 1).toDouble()),
            min: 0,
            max: (_frames - 1).toDouble(),
            divisions: _frames - 1,
            label: '$cut',
            onChanged: (v) => setState(() => _f['cut_frame'] = v.round()),
          ),
          // اللقطة عند موضع القص
          Container(
            height: 130,
            decoration: BoxDecoration(color: const Color(0xFF0B1033), borderRadius: BorderRadius.circular(14)),
            child: SvgaView(key: ValueKey('cut$cut${_f['loop_url']}'), src: '${_f['loop_url']}', from: cut, to: cut + 1, status: true),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(onPressed: cut > 0 ? () => setState(() => _f['cut_frame'] = cut - 1) : null, icon: const Icon(Icons.remove_circle_outline)),
            const Text('لقطة بلقطة'),
            IconButton(onPressed: cut < _frames - 1 ? () => setState(() => _f['cut_frame'] = cut + 1) : null, icon: const Icon(Icons.add_circle_outline)),
          ]),
        ],
        _h('الاسم'),
        TextField(controller: _name, maxLength: 40),
        _h('أين يظهر؟'),
        Wrap(spacing: 8, children: [
          for (final e in kAnimPlaceNames.entries)
            FilterChip(
              label: Text(e.value),
              selected: (_f['places'] as List).contains(e.key),
              onSelected: (v) => setState(() {
                final l = List<String>.from(_f['places'] as List);
                v ? l.add(e.key) : l.remove(e.key);
                _f['places'] = l;
              }),
            ),
        ]),
        const Text('بلا أي اختيار = منح خاص منك فقط.', style: TextStyle(fontSize: 12)),
        if ((_f['places'] as List).contains('vip'))
          Row(children: [
            Text('أقل مستوى VIP: ${_f['vip_min']}'),
            Expanded(child: Slider(value: (_f['vip_min'] as num).toDouble(), min: 1, max: 6, divisions: 5, onChanged: (v) => setState(() => _f['vip_min'] = v.round()))),
          ]),
        _h('المدد والأسعار'),
        for (var i = 0; i < _prices.length; i++)
          Row(key: ObjectKey(_prices[i]), children: [
            Expanded(child: TextFormField(initialValue: '${_prices[i]['days']}', keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أيام (0 دائم)'), onChanged: (v) => _prices[i]['days'] = int.tryParse(v) ?? 0)),
            const SizedBox(width: 8),
            Expanded(child: TextFormField(initialValue: '${_prices[i]['price']}', keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر'), onChanged: (v) => _prices[i]['price'] = int.tryParse(v) ?? 0)),
            TextButton(onPressed: () => setState(() => _prices[i]['cur'] = _prices[i]['cur'] == 'gems' ? 'coins' : 'gems'), child: Text(_prices[i]['cur'] == 'gems' ? '💎' : '🪙', style: const TextStyle(fontSize: 22))),
            IconButton(onPressed: () => setState(() => _prices.removeAt(i)), icon: const Icon(Icons.close_rounded)),
          ]),
        TextButton.icon(onPressed: () => setState(() => _prices.add({'days': 30, 'price': 100, 'cur': 'gems'})), icon: const Icon(Icons.add), label: const Text('إضافة مدة')),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('مفعّل (معروض)'), value: _f['active'] == true, onChanged: (v) => setState(() => _f['active'] = v)),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: _busy ? null : () => _save(false), child: const Text('حفظ كمسودة (لا يراه الناس)')),
        FilledButton(onPressed: _busy ? null : () => _save(true), child: Text(_busy ? '...' : 'حفظ ونشر')),
        if (_f['id'] != null && _f['published'] == true) TextButton.icon(onPressed: _busy ? null : _grant, icon: const Icon(Icons.redeem_rounded), label: const Text('منحه لمستخدم')),
        const SizedBox(height: 30),
      ]),
    );
  }
}
