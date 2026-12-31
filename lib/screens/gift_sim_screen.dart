import 'package:flutter/material.dart';

import '../gift_image.dart';
import '../gift_stage.dart';
import 'gift_edit_screen.dart';
import '../main.dart';
import '../rocket.dart' show RocketTune;
import '../theme.dart';

/// قائمة الهدايا لضبط غلافها.
class GiftSimListScreen extends StatefulWidget {
  const GiftSimListScreen({super.key});
  @override
  State<GiftSimListScreen> createState() => _GiftSimListScreenState();
}

class _GiftSimListScreenState extends State<GiftSimListScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await GiftCatalog.load(force: true);
    await GiftTune.load();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _open(Map<String, dynamic>? g) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => GiftEditScreen(gift: g)));
    await GiftCatalog.load(force: true);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final gifts = GiftCatalog.all
      ..sort((a, b) => ((a['sort'] as num?) ?? 0).compareTo((b['sort'] as num?) ?? 0));
    String state(Map<String, dynamic> g) {
      if (g['active'] != true) return 'متوقفة';
      if (g['show_room'] == false) return 'تطير';
      if ('${g['svga_url'] ?? ''}'.isNotEmpty) return 'مجسمة ✓';
      if ('${g['draft_svga'] ?? ''}'.isNotEmpty) return 'مسودة';
      return 'بلا حركة';
    }

    return Scaffold(
      appBar: AppBar(title: const Text('استوديو الهدايا')),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _open(null), icon: const Icon(Icons.add), label: const Text('هدية جديدة')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
              const Text('اضغط على غلاف لتعديله ورفع هديته المتحركة.', style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
              const SizedBox(height: 10),
              LayoutBuilder(builder: (context, bc) {
                final w = (bc.maxWidth - 16) / 3;
                return Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final g in gifts)
                    SizedBox(
                      width: w,
                      child: Material(
                        color: C.glass,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _open(g),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              GiftImage(image: g['image_url'] as String?, emoji: (g['emoji'] as String?) ?? '🎁', size: 56),
                              const SizedBox(height: 4),
                              Text('${g['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                              Text('${g['price']} ${g['currency'] == 'coins' ? '🪙' : '💎'}', style: const TextStyle(fontSize: 11)),
                              Text(state(g), style: const TextStyle(fontSize: 10, color: Color(0xFF6B7280))),
                            ]),
                          ),
                        ),
                      ),
                    ),
                ]);
              }),
              const Divider(height: 28),
              const _BadgeSizeCard(),
            ]),
    );
  }
}

/// حجم شارات الهدايا في الملف الشخصي (يُحفظ في rocket_tune بمفتاح giftbadge:profile).
class _BadgeSizeCard extends StatefulWidget {
  const _BadgeSizeCard();
  @override
  State<_BadgeSizeCard> createState() => _BadgeSizeCardState();
}

class _BadgeSizeCardState extends State<_BadgeSizeCard> {
  double _s = RocketTune.of('giftbadge:profile', fallback: const RocketTune(x: 0, y: 0, w: 0, size: 28)).size;
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await supa.rpc('rocket_tune_set', params: {'p_key': 'giftbadge:profile', 'p_x': 0.0, 'p_y': 0.0, 'p_w': 0.0, 'p_size': _s});
      await RocketTune.load();
      if (mounted) toast(context, 'تم الحفظ');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Card(
        color: C.glass,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('حجم شارات الهدايا في الملف الشخصي', style: TextStyle(fontWeight: FontWeight.w900)),
            Row(children: [
              Expanded(child: Slider(value: _s.clamp(16, 56), min: 16, max: 56, divisions: 40, activeColor: C.pink, onChanged: (v) => setState(() => _s = v))),
              Text(_s.toStringAsFixed(0)),
            ]),
            Align(alignment: AlignmentDirectional.centerEnd, child: FilledButton(onPressed: _busy ? null : _save, child: const Text('حفظ'))),
          ]),
        ),
      );
}

/// محاكي غلاف هدية واحدة: اسحب العنصر المحدد بإصبعك وكبّره بإصبعين، أو استخدم المنزلقات.
class GiftSimScreen extends StatefulWidget {
  final Map<String, dynamic> gift;
  const GiftSimScreen({super.key, required this.gift});
  @override
  State<GiftSimScreen> createState() => _GiftSimScreenState();
}

class _GiftSimScreenState extends State<GiftSimScreen> {
  late final String _id = '${widget.gift['id']}';
  late Map<String, GiftTune> _t;
  final List<Map<String, GiftTune>> _undo = [];
  String _sel = 'line';
  int _replay = 0;
  bool _bounds = true, _busy = false;
  late bool _showRoom = widget.gift['show_room'] != false;
  late bool _showHome = widget.gift['show_home'] == true;
  Rect? _canvas;
  Size _stage = const Size(360, 640);
  GiftTune? _gs;
  final _from = TextEditingController(text: 'مصطفى');
  final _to = TextEditingController(text: 'حسين');
  String? _myAvatar;
  final _tierCtl = [TextEditingController(), TextEditingController(), TextEditingController()];

  @override
  void initState() {
    super.initState();
    _t = {for (final k in kGiftKeys) k: GiftTune.of(_id, k)};
    _loadExtra();
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    for (final c in _tierCtl) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadExtra() async {
    try {
      final p = await supa.from('profiles').select('name,avatar_url').eq('id', myId).maybeSingle();
      final tr = await supa.from('gift_badge_tiers').select().eq('gift_id', _id) as List;
      if (!mounted) return;
      setState(() {
        if (p != null) {
          _from.text = '${p['name'] ?? _from.text}';
          _myAvatar = p['avatar_url'] as String?;
        }
        for (final e in tr) {
          final t = (e['tier'] as num).toInt();
          if (t >= 1 && t <= 3) _tierCtl[t - 1].text = '${e['min_qty']}';
        }
      });
    } catch (_) {}
  }

  void _push() {
    _undo.add(Map<String, GiftTune>.from(_t));
    if (_undo.length > 40) _undo.removeAt(0);
  }

  void _set(GiftTune t) => setState(() => _t = {..._t, _sel: t});

  void _gStart(ScaleStartDetails d) {
    _push();
    _gs = _t[_sel];
  }

  void _gUpdate(ScaleUpdateDetails d) {
    final s = _gs;
    if (s == null) return;
    final cur = _t[_sel]!;
    final pinch = d.pointerCount > 1;
    double x = cur.x, y = cur.y, w = cur.w, size = cur.size;
    if (_sel == 'gift') {
      x += d.focalPointDelta.dx / _stage.width;
      y += d.focalPointDelta.dy / _stage.height;
      if (pinch) w = (s.w * d.scale).clamp(0.2, 3.0);
    } else {
      final c = _canvas ?? Rect.fromLTWH(0, 0, _stage.width, _stage.height);
      x += d.focalPointDelta.dx / c.width;
      y += d.focalPointDelta.dy / c.height;
      if (pinch) {
        if (_sel.endsWith('_av')) {
          w = (s.w * d.scale).clamp(0.03, 0.8);
        } else {
          size = (s.size * d.scale).clamp(0.01, 0.2);
        }
      }
    }
    setState(() => _t = {..._t, _sel: cur.copy(x: x.clamp(-0.5, 1.5), y: y.clamp(-0.5, 1.5), w: w, size: size)});
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await GiftTune.save(_id, _t);
      if (mounted) toast(context, 'تم حفظ الغلاف');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _reset() async {
    setState(() => _busy = true);
    try {
      _push();
      await GiftTune.reset(_id);
      _t = {for (final k in kGiftKeys) k: GiftTune.of(_id, k)};
      if (mounted) toast(context, 'عاد للافتراضي');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _saveShow() async {
    try {
      await supa.rpc('gift_show_set', params: {'p_gift': _id, 'p_room': _showRoom, 'p_home': _showHome});
      if (mounted) toast(context, 'تم حفظ أماكن الظهور');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _saveTiers() async {
    try {
      for (var i = 0; i < 3; i++) {
        final v = int.tryParse(_tierCtl[i].text.trim()) ?? 0;
        await supa.rpc('gift_badge_tier_set', params: {'p_gift': _id, 'p_tier': i + 1, 'p_min': v});
      }
      if (mounted) toast(context, 'تم حفظ مستويات الشارة');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _copyFrom() async {
    final others = GiftCatalog.all.where((g) => '${g['id']}' != _id && GiftTune.isTuned('${g['id']}')).toList();
    if (others.isEmpty) {
      toast(context, 'لا توجد هدية مضبوطة لنسخها');
      return;
    }
    final pick = await showDialog<String>(
      context: context,
      builder: (d) => SimpleDialog(title: const Text('انسخ الضبط من هدية'), children: [
        for (final g in others) SimpleDialogOption(onPressed: () => Navigator.pop(d, '${g['id']}'), child: Text('${g['emoji'] ?? '🎁'}  ${g['name']}')),
      ]),
    );
    if (pick == null) return;
    _push();
    setState(() => _t = {for (final k in kGiftKeys) k: GiftTune.of(pick, k)});
    if (mounted) toast(context, 'نُسخ الضبط، اضغط حفظ لتثبيته');
  }

  Widget _slider(String label, double v, double min, double max, ValueChanged<double> on) => Row(children: [
        SizedBox(width: 56, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800))),
        IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.remove_circle_outline, size: 20), onPressed: () => on((v - (max - min) / 400).clamp(min, max))),
        Expanded(child: Slider(value: v.clamp(min, max), min: min, max: max, activeColor: C.pink, onChangeStart: (_) => _push(), onChanged: on)),
        IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.add_circle_outline, size: 20), onPressed: () => on((v + (max - min) / 400).clamp(min, max))),
        SizedBox(width: 44, child: Text(v.toStringAsFixed(3), style: const TextStyle(fontSize: 11))),
      ]);

  @override
  Widget build(BuildContext context) {
    final ms = MediaQuery.sizeOf(context);
    final t = _t[_sel]!;
    final isAv = _sel.endsWith('_av');
    final isGift = _sel == 'gift';
    final hasText = !isAv && !isGift;
    return Scaffold(
      appBar: AppBar(title: Text('${widget.gift['name']}'), actions: [
        IconButton(tooltip: 'تراجع', icon: const Icon(Icons.undo_rounded), onPressed: _undo.isEmpty ? null : () => setState(() => _t = _undo.removeLast())),
        IconButton(tooltip: 'إعادة التشغيل', icon: const Icon(Icons.replay_rounded), onPressed: () => setState(() => _replay++)),
        IconButton(tooltip: 'إظهار الحدود', icon: Icon(_bounds ? Icons.crop_free_rounded : Icons.crop_square_rounded), onPressed: () => setState(() => _bounds = !_bounds)),
      ]),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: ms.height * 0.56, maxWidth: ms.width),
            child: AspectRatio(
              aspectRatio: ms.width / ms.height,
              child: Container(
                decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0A0F45), Color(0xFF2A2A86)])),
                child: LayoutBuilder(builder: (context, bc) {
                  _stage = bc.biggest;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onScaleStart: _gStart,
                    onScaleUpdate: _gUpdate,
                    child: GiftStageView(
                      gift: widget.gift,
                      fromName: _from.text.trim().isEmpty ? 'المرسل' : _from.text.trim(),
                      toName: _to.text.trim().isEmpty ? 'المستقبل' : _to.text.trim(),
                      fromAvatar: _myAvatar,
                      toAvatar: null,
                      tune: (k) => _t[k] ?? GiftTune.defaults[k]!,
                      loop: true,
                      status: true,
                      replay: _replay,
                      selected: _sel,
                      bounds: _bounds,
                      onCanvas: (r) => _canvas = r,
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text('اختر عنصراً ثم اسحبه بإصبعك وكبّره بإصبعين على المعاينة.', style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final k in kGiftKeys)
            ChoiceChip(
              label: Text(kGiftLabels[k]!),
              avatar: Icon(_t[k]!.on ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 16),
              selected: _sel == k,
              onSelected: (_) => setState(() => _sel = k),
            ),
        ]),
        if (!isGift)
          SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('إظهار «${kGiftLabels[_sel]}»'),
              value: t.on,
              onChanged: (v) {
                _push();
                _set(t.copy(on: v));
              }),
        _slider(isGift ? 'أفقي' : 'أفقي', t.x, -0.5, 1.5, (v) => _set(t.copy(x: v))),
        _slider('عمودي', t.y, -0.5, 1.5, (v) => _set(t.copy(y: v))),
        if (isGift) _slider('التكبير', t.w, 0.2, 3, (v) => _set(t.copy(w: v))),
        if (isAv) _slider('الحجم', t.w, 0.03, 0.8, (v) => _set(t.copy(w: v))),
        if (hasText) _slider('العرض', t.w, 0.1, 1.2, (v) => _set(t.copy(w: v))),
        if (hasText) _slider('الخط', t.size, 0.01, 0.2, (v) => _set(t.copy(size: v))),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: TextField(controller: _from, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'اسم المرسل (تجريبي)', border: OutlineInputBorder(), isDense: true))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _to, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'اسم المستقبل (تجريبي)', border: OutlineInputBorder(), isDense: true))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : _copyFrom, icon: const Icon(Icons.copy_rounded, size: 18), label: const Text('نسخ من هدية'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: _busy ? null : _reset, child: const Text('افتراضي'))),
          const SizedBox(width: 8),
          Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: C.pink), onPressed: _busy ? null : _save, child: const Text('حفظ'))),
        ]),
        const Divider(height: 28),
        const Text('أين تظهر هذه الهدية', style: TextStyle(fontWeight: FontWeight.w900)),
        SwitchListTile(dense: true, contentPadding: EdgeInsets.zero, title: const Text('هدية مجسمة (إيقافها يجعلها تطير للمايك)'), value: _showRoom, onChanged: (v) => setState(() => _showRoom = v)),
        SwitchListTile(dense: true, contentPadding: EdgeInsets.zero, title: const Text('ترند في واجهة الرومات'), value: _showHome, onChanged: (v) => setState(() => _showHome = v)),
        Align(alignment: AlignmentDirectional.centerEnd, child: FilledButton(onPressed: _saveShow, child: const Text('حفظ أماكن الظهور'))),
        const Divider(height: 28),
        const Text('شارة هذه الهدية (عدد ما يستلمه المستخدم لكل مستوى)', style: TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Row(children: [
          for (var i = 0; i < 3; i++) ...[
            Expanded(
                child: TextField(
                    controller: _tierCtl[i],
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: 'المستوى ${i + 1}', hintText: 'فارغ = بلا', border: const OutlineInputBorder(), isDense: true))),
            if (i < 2) const SizedBox(width: 8),
          ]
        ]),
        const SizedBox(height: 6),
        Align(alignment: AlignmentDirectional.centerEnd, child: FilledButton(onPressed: _saveTiers, child: const Text('حفظ المستويات'))),
        const SizedBox(height: 30),
      ]),
    );
  }
}
