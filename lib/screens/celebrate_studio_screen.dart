import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../celebrate.dart';
import '../main.dart';
import '../media.dart';
import '../svga.dart';
import '../theme.dart';

/// استوديو مستقل لرسائل التهنئة والإعلانات العامة وإعلان فوز المزرعة.
class CelebrateStudioScreen extends StatefulWidget {
  const CelebrateStudioScreen({super.key});
  @override
  State<CelebrateStudioScreen> createState() => _CelebrateStudioScreenState();
}

class _CelebrateStudioScreenState extends State<CelebrateStudioScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await CelebrateStyles.load();
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = CelebrateStyles.m.values.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('استوديو التهنئة والإعلانات')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : ListView(padding: const EdgeInsets.all(12), children: [
              for (final s in l)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    tileColor: C.glass,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    title: Text('${s['label']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(
                        '${s['is_enabled'] == true ? (s['is_public'] == true ? 'للجميع' : 'خاصة') : 'متوقفة'} · ${s['anim_url'] != null ? 'إطار متحرك ✓' : s['draft_url'] != null ? 'مسودة' : 'التصميم المدمج'}',
                        style: const TextStyle(fontSize: 11)),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => _KindScreen(kind: '${s['kind']}')));
                      await _load();
                    },
                  ),
                ),
            ]),
    );
  }
}

class _KindScreen extends StatefulWidget {
  final String kind;
  const _KindScreen({required this.kind});
  @override
  State<_KindScreen> createState() => _KindScreenState();
}

class _KindScreenState extends State<_KindScreen> {
  late Map<String, dynamic> _s = Map<String, dynamic>.from(CelebrateStyles.m[widget.kind]!);
  late final Map<String, dynamic> _tune = {for (final k in kCelebrateDefaults.keys) k: List<double>.from(celebrateTune(_s['tune'] is Map ? Map<String, dynamic>.from(_s['tune'] as Map) : null, k))};
  late final _priv = TextEditingController(text: '${_s['private_text']}');
  late final _pub = TextEditingController(text: '${_s['public_text']}');
  late final _min = TextEditingController(text: '${_s['min_amount']}');
  String _sel = 'av';
  bool _private = false, _busy = false;
  Rect? _canvas;
  double _s0 = 0;
  Map<String, dynamic> _me = {};

  bool get _farm => widget.kind == 'farm';

  @override
  void initState() {
    super.initState();
    _private = !_farm && _s['is_public'] != true;
    supa.from('profiles').select('name,avatar_url').eq('id', myId).maybeSingle().then((p) {
      if (mounted && p != null) setState(() => _me = p);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _priv.dispose();
    _pub.dispose();
    _min.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _data => {
        'kind': widget.kind,
        'user_id': myId,
        'user_name': _me['name'] ?? 'أحمد',
        'avatar_url': _me['avatar_url'],
        'value': {'level': 20, 'honor': 12, 'vip': 2, 'vip4': 4, 'vip5': 5, 'vip6': 6, 'farm': 25000}[widget.kind] ?? 1,
        'label': 'لقب جديد',
      };

  Map<String, dynamic> get _style => {..._s, 'private_text': _priv.text, 'public_text': _pub.text, 'tune': _tune};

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

  Future<void> _persist([Map<String, dynamic> extra = const {}]) async {
    await supa.rpc('celebrate_style_save', params: {
      'p': {
        'kind': widget.kind,
        'private_text': _priv.text.trim(),
        'public_text': _pub.text.trim(),
        'is_enabled': _s['is_enabled'],
        'is_public': _s['is_public'],
        'color': _s['color'],
        'seconds': _s['seconds'],
        'min_amount': int.tryParse(_min.text.trim()) ?? _s['min_amount'],
        'tune': _tune,
        ...extra,
      }
    });
    await CelebrateStyles.load();
    if (mounted) setState(() => _s = Map<String, dynamic>.from(CelebrateStyles.m[widget.kind]!));
  }

  Future<void> _upload() => _guard(() async {
        final r = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
        final f = r?.files.single;
        if (f == null || f.bytes == null) return;
        if (!f.name.toLowerCase().endsWith('.svga') || f.bytes!.length > 15 * 1024 * 1024) {
          if (mounted) toast(context, 'اختر ملف .svga لا يتجاوز 15 ميغا');
          return;
        }
        try {
          await SvgaMovie.decode(f.bytes!);
        } catch (_) {
          if (mounted) toast(context, 'ملف SVGA غير صالح');
          return;
        }
        final url = await uploadMedia(bucket: 'game-media', folder: 'celebrate', bytes: f.bytes!, ext: 'svga', contentType: 'application/octet-stream');
        await _persist({'draft_url': url});
        if (mounted) toast(context, 'حُفظ كمسودة. اضبطه ثم انشره');
      });

  Future<void> _publish(bool on) => _guard(() async {
        await supa.rpc('celebrate_anim_set', params: {'p_kind': widget.kind, 'p_publish': on});
        await CelebrateStyles.load();
        if (mounted) {
          setState(() => _s = Map<String, dynamic>.from(CelebrateStyles.m[widget.kind]!));
          toast(context, on ? 'نُشر الإطار المتحرك' : 'أُلغي النشر وبقي مسودة');
        }
      });

  @override
  Widget build(BuildContext context) {
    final url = (_s['draft_url'] ?? _s['anim_url']) as String?;
    final p = _tune[_sel] as List<double>;
    final isFont = _sel == 'nm' || _sel == 'tx';
    final w = MediaQuery.sizeOf(context).width - 28;
    return Scaffold(
      appBar: AppBar(title: Text('${_s['label']}')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        if (!_farm) ...[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: (_) => _s0 = (_tune[_sel] as List<double>)[2],
            onScaleUpdate: (u) => setState(() {
              final t = _tune[_sel] as List<double>;
              final c = _canvas ?? Rect.fromLTWH(0, 0, w, w * 0.8);
              t[0] = (t[0] + u.focalPointDelta.dx / c.width).clamp(-0.2, 1.2);
              t[1] = (t[1] + u.focalPointDelta.dy / c.height).clamp(-0.2, 1.2);
              if (u.pointerCount > 1) t[2] = (_s0 * u.scale).clamp(isFont ? 0.025 : 0.06, isFont ? 0.14 : 0.7);
            }),
            child: Container(
              height: w * (_private ? 0.95 : 0.7),
              decoration: BoxDecoration(color: const Color(0xFF0B1033), borderRadius: BorderRadius.circular(16)),
              child: CelebrationView(style: _style, data: _data, private: _private, animUrl: url, tune: _tune, selected: _sel, onCanvas: (r) => _canvas = r),
            ),
          ),
          const SizedBox(height: 6),
          const Text('اختر عنصراً، اسحبه بإصبعك وكبّره بإصبعين.', style: TextStyle(fontSize: 12)),
          Wrap(spacing: 8, children: [
            for (final e in kCelebrateLabels.entries) ChoiceChip(label: Text(e.value), selected: _sel == e.key, onSelected: (_) => setState(() => _sel = e.key)),
          ]),
          Row(children: [
            const Text('الحجم'),
            Expanded(
              child: Slider(
                value: p[2].clamp(isFont ? 0.025 : 0.06, isFont ? 0.14 : 0.7),
                min: isFont ? 0.025 : 0.06,
                max: isFont ? 0.14 : 0.7,
                onChanged: (v) => setState(() => p[2] = v),
              ),
            ),
            TextButton(onPressed: () => setState(() => _tune[_sel] = List<double>.from(kCelebrateDefaults[_sel]!)), child: const Text('افتراضي')),
          ]),
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: true, label: Text('رسالة صاحبها')), ButtonSegment(value: false, label: Text('الإعلان العام'))],
            selected: {_private},
            onSelectionChanged: (s) => setState(() => _private = s.first),
          ),
          const SizedBox(height: 10),
          TextField(controller: _priv, maxLength: 120, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'رسالة التهنئة لصاحبها')),
        ],
        TextField(controller: _pub, maxLength: 120, maxLines: 2, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'نص الإعلان للجميع', helperText: '{name} = الاسم ، {value} = المستوى أو المبلغ')),
        if (_farm) TextField(controller: _min, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أقل ربح يُعلن عنه')),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('مفعّلة'), value: _s['is_enabled'] == true, onChanged: (v) => setState(() => _s['is_enabled'] = v)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(_farm ? 'تظهر في محادثة الرومات' : 'إعلان عام يراه الجميع'), value: _s['is_public'] == true, onChanged: (v) => setState(() => _s['is_public'] = v)),
        if (!_farm) ...[
          Row(children: [
            const Text('لون الخط  '),
            for (final c in const ['#FFFFFF', '#FFE9A8', '#FACC15', '#7DD3FC', '#F9A8D4', '#FB923C'])
              GestureDetector(
                onTap: () => setState(() => _s['color'] = c),
                child: Container(
                  width: 30,
                  height: 30,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF000000 | int.parse(c.substring(1), radix: 16)),
                    border: Border.all(color: _s['color'] == c ? C.pink : Colors.black26, width: _s['color'] == c ? 3 : 1),
                  ),
                ),
              ),
          ]),
          Row(children: [
            Text('مدة الظهور ${_s['seconds']} ث'),
            Expanded(child: Slider(value: (_s['seconds'] as num).toDouble(), min: 2, max: 20, divisions: 18, onChanged: (v) => setState(() => _s['seconds'] = v.round()))),
          ]),
        ],
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _busy
              ? null
              : () => _guard(() async {
                    await _persist();
                    if (mounted) toast(context, 'تم الحفظ');
                  }),
          child: const Text('حفظ'),
        ),
        if (!_farm) ...[
          const Divider(height: 28),
          const Text('الإطار المتحرك (SVGA)', style: TextStyle(fontWeight: FontWeight.w900)),
          OutlinedButton.icon(onPressed: _busy ? null : _upload, icon: const Icon(Icons.upload_rounded), label: Text(_busy ? '...' : 'رفع إطار')),
          if (_s['draft_url'] != null) FilledButton.icon(onPressed: _busy ? null : () => _publish(true), icon: const Icon(Icons.publish_rounded), label: const Text('نشر')),
          if (_s['anim_url'] != null) TextButton(onPressed: _busy ? null : () => _publish(false), child: const Text('إلغاء النشر')),
          OutlinedButton.icon(
            onPressed: () => CelebrationOverlay.test.value = (style: {..._style, 'anim_url': url}, data: _data, private: _private),
            icon: const Icon(Icons.play_circle_rounded),
            label: const Text('تجربة على الشاشة (لي وحدي)'),
          ),
        ],
        const SizedBox(height: 30),
      ]),
    );
  }
}
