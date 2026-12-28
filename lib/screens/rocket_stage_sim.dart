import 'package:flutter/material.dart';

import '../fx_slots.dart';
import '../rocket.dart';
import '../rocket_stage.dart';
import '../theme.dart';

/// محاكي مسرح الصاروخ: تحرّك كل عنصر بإصبعك مباشرة فوق خلفيتك الحقيقية،
/// وتكبّره وتصغّره بإصبعين، مع تراجع/إعادة وشبكة وتوسيط مغناطيسي ومحاذاة المتماثلات.
class RocketStageSim extends StatefulWidget {
  final RocketTune Function(String key) get;
  final void Function(String key, RocketTune v) set;
  final int dirty;
  final bool busy;
  final Future<void> Function() onSave;
  const RocketStageSim({super.key, required this.get, required this.set, required this.dirty, required this.busy, required this.onSave});

  @override
  State<RocketStageSim> createState() => _RocketStageSimState();
}

class _Hist {
  final String key;
  final RocketTune v;
  _Hist(this.key, this.v);
}

class _RocketStageSimState extends State<RocketStageSim> with SingleTickerProviderStateMixin {
  String _sel = 'stage:pad';
  int _lv = 1;
  double _pct = 0.55;
  bool _bounds = true, _guides = false, _snap = true, _full = false, _demo = true;
  final List<_Hist> _undo = [], _redo = [];
  RocketTune? _base;
  late final AnimationController _ig;

  @override
  void initState() {
    super.initState();
    _ig = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));
  }

  @override
  void dispose() {
    _ig.dispose();
    super.dispose();
  }

  RocketTune get _cur => widget.get(_sel);
  bool get _isText => _sel.contains('title') || _sel.contains('rem') || _sel.contains('pct') || _sel.contains(':nm') || _sel.contains(':gm');
  bool get _isTube => _sel == 'stage:tube';

  void _push(String k) {
    _undo.add(_Hist(k, widget.get(k)));
    if (_undo.length > 80) _undo.removeAt(0);
    _redo.clear();
  }

  void _apply(RocketTune v) => setState(() => widget.set(_sel, v));

  void _doUndo() {
    if (_undo.isEmpty) return;
    final h = _undo.removeLast();
    _redo.add(_Hist(h.key, widget.get(h.key)));
    setState(() {
      widget.set(h.key, h.v);
      _sel = h.key;
    });
  }

  void _doRedo() {
    if (_redo.isEmpty) return;
    final h = _redo.removeLast();
    _undo.add(_Hist(h.key, widget.get(h.key)));
    setState(() {
      widget.set(h.key, h.v);
      _sel = h.key;
    });
  }

  List<Map<String, dynamic>> get _top => _demo
      ? [
          {'name': 'الداعم الأول', 'gems': 5350, 'avatar_url': null},
          {'name': 'الداعم الثاني', 'gems': 3120, 'avatar_url': null},
          {'name': 'الداعم الثالث', 'gems': 1480, 'avatar_url': null},
        ]
      : const [];

  Widget _num(String label, double v, double min, double max, double step, ValueChanged<double> f, {int dec = 3}) {
    return Row(children: [
      SizedBox(width: 70, child: Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70))),
      IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.remove_circle_outline, size: 20, color: Colors.white70), onPressed: () {
        _push(_sel);
        f((v - step).clamp(min, max));
      }),
      Expanded(
        child: Slider(
          value: v.clamp(min, max),
          min: min,
          max: max,
          onChangeStart: (_) => _push(_sel),
          onChanged: f,
        ),
      ),
      IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.add_circle_outline, size: 20, color: Colors.white70), onPressed: () {
        _push(_sel);
        f((v + step).clamp(min, max));
      }),
      SizedBox(width: 48, child: Text(v.toStringAsFixed(dec), style: const TextStyle(fontSize: 11, color: Colors.white54))),
    ]);
  }

  String get _group => _sel.replaceAll(RegExp(r'\d$'), '');

  List<String> get _mates => [
        for (final k in kStageLabels.keys)
          if (k != _sel && k.replaceAll(RegExp(r'\d$'), '') == _group && RegExp(r'\d$').hasMatch(_sel)) k
      ];

  Future<void> _resetAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('استعادة كل المسرح؟'),
        content: const Text('ترجع كل العناصر إلى مواضعها الافتراضية (لا يُحفظ شيء حتى تضغط «حفظ»).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('استعادة')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      for (final e in kStageDefaults.entries) {
        _undo.add(_Hist(e.key, widget.get(e.key)));
        widget.set(e.key, e.value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = _cur;
    final hasBg = FxSlots.active('rocket:stage') != null;
    return Column(children: [
      // شريط الأدوات
      Container(
        color: const Color(0xFF1B1140),
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 6), children: [
          _tb(Icons.undo_rounded, 'تراجع', _undo.isEmpty ? null : _doUndo),
          _tb(Icons.redo_rounded, 'إعادة', _redo.isEmpty ? null : _doRedo),
          _tb(Icons.crop_square_rounded, 'الحدود', () => setState(() => _bounds = !_bounds), on: _bounds),
          _tb(Icons.grid_4x4_rounded, 'الشبكة', () => setState(() => _guides = !_guides), on: _guides),
          _tb(Icons.center_focus_strong_rounded, 'مغناطيس', () => setState(() => _snap = !_snap), on: _snap),
          _tb(Icons.people_alt_rounded, 'داعمون', () => setState(() => _demo = !_demo), on: _demo),
          _tb(_full ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded, _full ? 'إظهار الأدوات' : 'تكبير', () => setState(() => _full = !_full)),
          _tb(Icons.local_fire_department_rounded, 'جرّب الإطلاق', () => _ig.forward(from: 0)),
        ]),
      ),
      Expanded(
        child: Container(
          color: const Color(0xFF12082B),
          child: ClipRect(
            child: RocketStageView(
              level: _lv,
              need: 10000,
              filled: (_pct * 10000).round(),
              progress: _ig.isAnimating ? 1 : _pct,
              top: _top,
              ignite: _ig,
              tune: widget.get,
              selected: _sel,
              bounds: _bounds,
              guides: _guides,
              onSelect: (k) {
                if (k != _sel) setState(() => _sel = k);
              },
              onScaleBegin: (k) {
                _push(k);
                _base = widget.get(k);
              },
              onDrag: (k, f) {
                final c = widget.get(k);
                var nx = (c.x + f.dx).clamp(0.0, 1.0), ny = (c.y + f.dy).clamp(0.0, 1.0);
                if (_snap && (nx - 0.5).abs() < 0.012) nx = 0.5;
                setState(() => widget.set(k, c.copy(x: nx, y: ny)));
              },
              onScale: (k, s) {
                final b = _base ?? widget.get(k);
                final text = k.contains('title') || k.contains('rem') || k.contains('pct') || k.contains(':nm') || k.contains(':gm');
                final tube = k == 'stage:tube';
                setState(() => widget.set(k, widget.get(k).copy(w: (b.w * s).clamp(0.02, 1.2), size: (text || tube) ? (b.size * s).clamp(4.0, 90.0) : b.size)));
              },
              onHelp: () => showRocketHelp(context),
            ),
          ),
        ),
      ),
      if (!_full) _panel(t, hasBg),
    ]);
  }

  Widget _tb(IconData i, String tip, VoidCallback? f, {bool on = false}) => Tooltip(
        message: tip,
        child: InkWell(
          onTap: f,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: BoxDecoration(color: on ? const Color(0x44FDE047) : Colors.white10, borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Icon(i, size: 18, color: f == null ? Colors.white24 : (on ? const Color(0xFFFDE047) : Colors.white)),
              const SizedBox(width: 4),
              Text(tip, style: TextStyle(fontSize: 11, color: f == null ? Colors.white24 : Colors.white)),
            ]),
          ),
        ),
      );

  Widget _panel(RocketTune t, bool hasBg) {
    final lbl = kStageLabels[_sel] ?? _sel;
    return Container(
      color: const Color(0xFF1B1140),
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.36),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 38,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 6), children: [
            for (final e in kStageLabels.entries)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                child: ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(e.value, style: const TextStyle(fontSize: 11)),
                  selected: _sel == e.key,
                  onSelected: (_) => setState(() => _sel = e.key),
                ),
              ),
          ]),
        ),
        Flexible(
          child: Theme(
            data: ThemeData.dark(useMaterial3: true),
            child: ListView(padding: const EdgeInsets.fromLTRB(10, 2, 10, 4), shrinkWrap: true, children: [
              Row(children: [
                Expanded(child: Text('$lbl   (${t.x.toStringAsFixed(3)} , ${t.y.toStringAsFixed(3)})', style: const TextStyle(color: Color(0xFFFDE047), fontWeight: FontWeight.w900, fontSize: 12))),
                TextButton(
                    onPressed: () {
                      _push(_sel);
                      final d = RocketTune.defaultOf(_sel);
                      if (d != null) _apply(d);
                    },
                    child: const Text('افتراضي', style: TextStyle(fontSize: 11))),
                TextButton(
                    onPressed: () {
                      _push(_sel);
                      _apply(t.copy(x: 0.5));
                    },
                    child: const Text('توسيط', style: TextStyle(fontSize: 11))),
              ]),
              _num('X', t.x, 0, 1, 0.002, (v) => _apply(t.copy(x: v))),
              _num('Y', t.y, 0, 1, 0.002, (v) => _apply(t.copy(y: v))),
              _num(_isTube ? 'العرض' : (_isText ? 'عرض الإطار' : 'الحجم'), t.w, 0.02, 1.2, 0.005, (v) => _apply(t.copy(w: v))),
              if (_isText) _num('حجم الخط', t.size, 4, 60, 0.5, (v) => _apply(t.copy(size: v)), dec: 1),
              if (_isTube) _num('الارتفاع %', t.size, 5, 70, 0.5, (v) => _apply(t.copy(size: v)), dec: 1),
              if (_mates.isNotEmpty)
                Wrap(spacing: 6, children: [
                  OutlinedButton(
                    onPressed: () => setState(() {
                      for (final k in _mates) {
                        _push(k);
                        final m = widget.get(k);
                        widget.set(k, m.copy(w: t.w, size: t.size));
                      }
                    }),
                    child: const Text('نفس الحجم للمتماثلات', style: TextStyle(fontSize: 11)),
                  ),
                  OutlinedButton(
                    onPressed: () => setState(() {
                      for (final k in _mates) {
                        _push(k);
                        widget.set(k, widget.get(k).copy(y: t.y));
                      }
                    }),
                    child: const Text('نفس الارتفاع Y', style: TextStyle(fontSize: 11)),
                  ),
                  if (_sel == 'stage:av2' || _sel == 'stage:nm2' || _sel == 'stage:gm2')
                    OutlinedButton(
                      onPressed: () => setState(() {
                        final k = _sel.replaceAll('2', '3');
                        _push(k);
                        widget.set(k, widget.get(k).copy(x: 1 - t.x, y: t.y, w: t.w, size: t.size));
                      }),
                      child: const Text('اعكس إلى المركز 3', style: TextStyle(fontSize: 11)),
                    ),
                ]),
              const Divider(color: Colors.white12),
              Row(children: [
                const Text('الصاروخ المعروض:', style: TextStyle(fontSize: 12, color: Colors.white70)),
                const SizedBox(width: 6),
                for (var i = 1; i <= 4; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: ChoiceChip(visualDensity: VisualDensity.compact, label: Text('$i'), selected: _lv == i, onSelected: (_) => setState(() => _lv = i)),
                  ),
              ]),
              Row(children: [
                const SizedBox(width: 70, child: Text('الامتلاء', style: TextStyle(fontSize: 12, color: Colors.white70))),
                Expanded(child: Slider(value: _pct, onChanged: (v) => setState(() => _pct = v))),
                SizedBox(width: 48, child: Text('${(_pct * 100).round()}%', style: const TextStyle(fontSize: 11, color: Colors.white54))),
              ]),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: _resetAll, child: const Text('استعادة كل المسرح', style: TextStyle(fontSize: 11)))),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    icon: widget.busy ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_rounded, size: 18),
                    label: Text(widget.dirty == 0 ? 'حفظ' : 'حفظ (${widget.dirty})'),
                    onPressed: widget.busy || widget.dirty == 0 ? null : widget.onSave,
                  ),
                ),
              ]),
              if (!hasBg)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('لم تُرفع خلفية المسرح بعد: استوديو التأثيرات ← الصواريخ ← «خلفية مسرح الصاروخ». الضبط الحالي على خلفية بديلة بنفس النسب.',
                      style: TextStyle(fontSize: 10.5, color: C.inkSoft, height: 1.5)),
                ),
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('إصبع واحد: تحريك العنصر. إصبعان فوق العنصر: تكبير وتصغير. المغناطيس يلصق العنصر بمنتصف الشاشة. كل ما تحفظه يظهر عند الجميع فوراً.',
                    style: TextStyle(fontSize: 10.5, color: Colors.white54, height: 1.5)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
