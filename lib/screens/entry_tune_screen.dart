import 'package:flutter/material.dart';

import '../entry_tune.dart';
import '../fx_slots.dart';
import '../main.dart';
import '../store_meta.dart';
import '../super_admin.dart';
import '../svga.dart';
import '../theme.dart';

class EntryTuneArgs {
  final String key, label, src;
  final String stage; // square | screen | tall
  final bool cover;
  final double? aspect;
  const EntryTuneArgs({required this.key, required this.label, required this.src, required this.stage, this.cover = false, this.aspect});
}

/// قائمة الدخوليات القابلة للضبط.
class EntryTuneListScreen extends StatefulWidget {
  const EntryTuneListScreen({super.key});
  @override
  State<EntryTuneListScreen> createState() => _EntryTuneListScreenState();
}

class _EntryTuneListScreenState extends State<EntryTuneListScreen> {
  Map<String, String> _names = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await EntryTune.load(force: true);
      final r = await supa.from('store_items').select('code,name').eq('kind', 'entry');
      _names = {for (final e in List<Map<String, dynamic>>.from(r)) '${e['code']}': '${e['name']}'};
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Widget _tile(EntryTuneArgs a) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: ListTile(
          tileColor: C.glass,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(a.label, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(EntryTune.isTuned(a.key) ? 'مضبوطة' : 'افتراضية', style: TextStyle(color: EntryTune.isTuned(a.key) ? const Color(0xFF15803D) : C.inkSoft)),
          trailing: const Icon(Icons.chevron_left_rounded),
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => EntryTuneScreen(args: a)));
            if (mounted) setState(() {});
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ضبط اسم الدخوليات (محاكاة)')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : ListView(padding: const EdgeInsets.all(12), children: [
              _tile(EntryTuneArgs(key: 'super', label: 'دخولية Super Admin', src: kSuperEntrySrc, stage: 'tall')),
              _tile(EntryTuneArgs(
                  key: 'namebadge:vip6',
                  label: 'شارة اسم VIP6 (مخصّصة من الاستوديو)',
                  src: FxSlots.src('namebadge:vip6', 'asset:vip6_badge.svga'),
                  stage: 'tall',
                  aspect: (FxSlots.active('namebadge:vip6')?.w ?? 310) / (FxSlots.active('namebadge:vip6')?.h ?? 68))),
              for (final l in [1, 2, 3, 4, 5, 6])
                if (FxSlots.has('entry:vip$l') || kVipEntrySvga.containsKey(l))
                  _tile(EntryTuneArgs(
                      key: 'vip:$l',
                      label: 'دخولية VIP $l',
                      src: FxSlots.src('entry:vip$l', kVipEntrySvga[l] ?? ''),
                      stage: 'screen',
                      cover: FxSlots.active('entry:vip$l')?.fullscreen ?? true)),
              for (final e in kStoreEntrySvga.entries)
                _tile(EntryTuneArgs(key: 'store:${e.key}', label: 'متجر · ${_names[e.key] ?? e.key}', src: e.value, stage: 'square')),
            ]),
    );
  }
}

/// المحاكاة: الدخولية تعمل بشكل متكرر وعليها الاسم، مع منزلقات الموضع والحجم واللون والخط.
class EntryTuneScreen extends StatefulWidget {
  final EntryTuneArgs args;
  const EntryTuneScreen({super.key, required this.args});
  @override
  State<EntryTuneScreen> createState() => _EntryTuneScreenState();
}

class _EntryTuneScreenState extends State<EntryTuneScreen> {
  late EntryTune _t;
  final _name = TextEditingController(text: 'مصطفى ايهاب');
  bool _busy = false;
  Rect? _canvas;
  EntryTune? _gs;

  void _gStart(ScaleStartDetails d) => _gs = _t;

  /// سحب الاسم بإصبع وتكبيره/تصغيره بإصبعين مباشرة على المعاينة.
  void _gUpdate(ScaleUpdateDetails d) {
    final c = _canvas;
    final s = _gs;
    if (c == null || s == null) return;
    var x = _t.x + d.focalPointDelta.dx / c.width;
    var y = _t.y + d.focalPointDelta.dy / c.height;
    var w = _t.w, size = _t.size;
    if (d.pointerCount > 1) {
      size = (s.size * d.scale).clamp(0.01, 0.2);
      w = (s.w * d.scale).clamp(0.1, 1.0);
    }
    setState(() => _t = _t.copyWith(x: x.clamp(0.0, 1.0), y: y.clamp(0.0, 1.0), w: w, size: size));
  }

  @override
  void initState() {
    super.initState();
    _t = EntryTune.of(widget.args.key);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await EntryTune.save(widget.args.key, _t);
      if (mounted) toast(context, 'تم الحفظ');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _reset() async {
    setState(() => _busy = true);
    try {
      await EntryTune.reset(widget.args.key);
      _t = EntryTune.of(widget.args.key);
      if (mounted) toast(context, 'عاد للافتراضي');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _slider(String label, double v, double min, double max, ValueChanged<double> on) => Row(children: [
        SizedBox(width: 56, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800))),
        Expanded(child: Slider(value: v.clamp(min, max), min: min, max: max, divisions: ((max - min) * 400).round(), activeColor: C.pink, onChanged: on)),
        SizedBox(width: 46, child: Text(v.toStringAsFixed(3), style: const TextStyle(fontSize: 12))),
      ]);

  @override
  Widget build(BuildContext context) {
    final a = widget.args;
    final ms = MediaQuery.sizeOf(context);
    final ratio = a.aspect ?? (a.stage == 'square' ? 1.0 : a.stage == 'tall' ? 2 / 3 : ms.width / ms.height);
    final name = _name.text.trim().isEmpty ? 'الاسم' : _name.text.trim();
    return Scaffold(
      appBar: AppBar(title: Text(a.label)),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: ms.height * 0.52),
            child: AspectRatio(
              aspectRatio: ratio,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onScaleStart: _gStart,
                onScaleUpdate: _gUpdate,
                child: Container(
                  color: const Color(0xFF111827),
                  child: SvgaView(
                    key: ValueKey(a.src),
                    src: a.src,
                    loop: true,
                    cover: a.cover,
                    overlay: (r) {
                      _canvas = r;
                      return entryNameOverlay(r, _t, name);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text('اسحب الاسم بإصبعك وكبّره بإصبعين على المعاينة، أو استخدم المنزلقات.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
        const SizedBox(height: 6),
        TextField(controller: _name, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'اسم تجريبي', border: OutlineInputBorder())),
        _slider('أفقي', _t.x, 0, 1, (v) => setState(() => _t = _t.copyWith(x: v))),
        _slider('عمودي', _t.y, 0, 1, (v) => setState(() => _t = _t.copyWith(y: v))),
        _slider('العرض', _t.w, 0.1, 1, (v) => setState(() => _t = _t.copyWith(w: v))),
        _slider('الحجم', _t.size, 0.01, 0.2, (v) => setState(() => _t = _t.copyWith(size: v))),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final e in kEntryColors.entries)
            ChoiceChip(
              label: Text(e.key),
              avatar: CircleAvatar(backgroundColor: e.value[1], radius: 8),
              selected: _t.color == e.key,
              onSelected: (_) => setState(() => _t = _t.copyWith(color: e.key)),
            ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final f in kEntryFonts)
            ChoiceChip(
              label: Text(f.isEmpty ? 'الافتراضي' : f),
              selected: _t.font == f,
              onSelected: (_) => setState(() => _t = _t.copyWith(font: f)),
            ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: C.pink, minimumSize: const Size.fromHeight(48)),
                  onPressed: _busy ? null : _save,
                  child: const Text('حفظ', style: TextStyle(fontWeight: FontWeight.w900)))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)), onPressed: _busy ? null : _reset, child: const Text('افتراضي'))),
        ]),
      ]),
    );
  }
}
