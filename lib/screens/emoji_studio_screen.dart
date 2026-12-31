import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../asset_store.dart';
import '../emoji_stage.dart';
import '../main.dart';
import '../svga.dart';
import '../theme.dart';

const _kinds = {'emoji': 'إيموجي متحرك', 'game': 'ألعاب (نرد/زار/حجر ورقة مقص…)', 'magic': 'سحر مضحك (يُرسل لمايك آخر)'};
const _games = {'': 'بدون (إيموجي عادي)', 'dice': 'نرد', 'zar': 'زار', 'rps': 'حجر ورقة مقص', 'other': 'لعبة أخرى'};

/// استوديو معزول: حزم الإيموجي والألعاب والسحر (SVGA) + التسعير + الضبط بالإصبع.
class EmojiStudioScreen extends StatefulWidget {
  const EmojiStudioScreen({super.key});
  @override
  State<EmojiStudioScreen> createState() => _EmojiStudioScreenState();
}

class _EmojiStudioScreenState extends State<EmojiStudioScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await EmojiCatalog.load(force: true);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _editPack([Map<String, dynamic>? p]) async {
    final name = TextEditingController(text: '${p?['name'] ?? ''}');
    final sort = TextEditingController(text: '${p?['sort'] ?? 0}');
    var kind = '${p?['kind'] ?? 'emoji'}';
    var active = p?['active'] != false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => AlertDialog(
          title: Text(p == null ? 'خانة جديدة' : 'تعديل الخانة'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الخانة (مثلاً: رمضان، النرد 4)')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: kind,
                decoration: const InputDecoration(labelText: 'النوع'),
                items: [for (final e in _kinds.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setS(() => kind = v ?? 'emoji'),
              ),
              TextField(controller: sort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الترتيب')),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('مفعّلة'), value: active, onChanged: (v) => setS(() => active = v)),
            ]),
          ),
          actions: [
            if (p != null)
              TextButton(
                onPressed: () async {
                  final d = await showDialog<bool>(
                    context: c,
                    builder: (c2) => AlertDialog(
                      title: const Text('حذف الخانة وكل ما فيها؟'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c2, false), child: const Text('إلغاء')),
                        FilledButton(onPressed: () => Navigator.pop(c2, true), child: const Text('حذف')),
                      ],
                    ),
                  );
                  if (d == true) {
                    try {
                      await supa.rpc('emoji_pack_delete', params: {'p_id': p['id']});
                    } catch (e) {
                      if (mounted) toast(context, friendlyError(e));
                    }
                    if (c.mounted) Navigator.pop(c, false);
                    await _load();
                  }
                },
                child: const Text('حذف', style: TextStyle(color: Colors.red)),
              ),
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    try {
      await supa.rpc('emoji_pack_save', params: {
        'p_id': p?['id'],
        'p_name': name.text.trim(),
        'p_kind': kind,
        'p_sort': int.tryParse(sort.text) ?? 0,
        'p_active': active,
      });
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final packs = EmojiCatalog.packs;
    return Scaffold(
      appBar: AppBar(title: const Text('استوديو الإيموجي والألعاب')),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _editPack(), icon: const Icon(Icons.add), label: const Text('خانة جديدة')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : packs.isEmpty
              ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('لا توجد خانات بعد. أنشئ خانة ثم ارفع إليها ملفات SVGA.', textAlign: TextAlign.center)))
              : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
                  for (final p in packs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        tileColor: C.glass,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        leading: Icon(p['kind'] == 'game' ? Icons.casino_rounded : p['kind'] == 'magic' ? Icons.auto_awesome_rounded : Icons.emoji_emotions_rounded),
                        title: Text('${p['name']}${p['active'] == true ? '' : '  (متوقفة)'}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text('${_kinds[p['kind']] ?? ''} • ${EmojiCatalog.itemsOf('${p['id']}', onlyActive: false).length} عنصر'),
                        trailing: IconButton(icon: const Icon(Icons.settings_rounded), onPressed: () => _editPack(p)),
                        onTap: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => _PackScreen(pack: p)));
                          await _load();
                        },
                      ),
                    ),
                ]),
    );
  }
}

class _PackScreen extends StatefulWidget {
  final Map<String, dynamic> pack;
  const _PackScreen({required this.pack});
  @override
  State<_PackScreen> createState() => _PackScreenState();
}

class _PackScreenState extends State<_PackScreen> {
  Future<void> _refresh() async {
    await EmojiCatalog.load(force: true);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final id = '${widget.pack['id']}';
    final items = EmojiCatalog.itemsOf(id, onlyActive: false);
    return Scaffold(
      appBar: AppBar(title: Text('${widget.pack['name']}')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('عنصر جديد'),
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => _ItemScreen(pack: widget.pack, item: null)));
          await _refresh();
        },
      ),
      body: items.isEmpty
          ? const Center(child: Text('لا توجد عناصر. أضف عنصراً وارفع ملف SVGA.'))
          : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
              for (final it in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    tileColor: C.glass,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    leading: SizedBox(width: 48, height: 48, child: ClipRRect(borderRadius: BorderRadius.circular(10), child: emojiThumb(it))),
                    title: Text('${it['name']}${it['active'] == true ? '' : '  (متوقف)'}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text('${it['placement'] == 'behind' ? 'خلف المايك' : 'فوق المايك'} • ${emojiPriceLabel(it)}'),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => _ItemScreen(pack: widget.pack, item: it)));
                      await _refresh();
                    },
                  ),
                ),
            ]),
    );
  }
}

class _ItemScreen extends StatefulWidget {
  final Map<String, dynamic> pack;
  final Map<String, dynamic>? item;
  const _ItemScreen({required this.pack, required this.item});
  @override
  State<_ItemScreen> createState() => _ItemScreenState();
}

class _ItemScreenState extends State<_ItemScreen> {
  late Map<String, dynamic> d;
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _sort = TextEditingController();
  bool _busy = false;
  bool _unsaved = false; // رُفع ملف ولم يُحفظ العنصر
  int _replay = 0;
  int _previewResult = 0;
  double _s0 = 1.6;

  bool get _isGamePack => widget.pack['kind'] == 'game';

  @override
  void initState() {
    super.initState();
    d = {
      'pack_id': widget.pack['id'],
      'name': '',
      'svga_url': null,
      'cover_url': null,
      'result_urls': <String>[],
      'game_kind': _isGamePack ? 'dice' : '',
      'placement': 'front',
      'price': 0,
      'currency': 'free',
      'scale': 1.6,
      'dx': 0.0,
      'dy': 0.0,
      'duration_ms': 3000,
      'sort': 0,
      'active': true,
      ...?widget.item,
    };
    d['result_urls'] = List<String>.from((d['result_urls'] as List?) ?? const []);
    _name.text = '${d['name']}';
    _price.text = '${d['price']}';
    _sort.text = '${d['sort']}';
  }

  double _n(String k) => (d[k] as num).toDouble();

  Future<String?> _pickSvga() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
    final f = r?.files.single;
    if (f == null || f.bytes == null) return null;
    if (!f.name.toLowerCase().endsWith('.svga')) {
      if (mounted) toast(context, 'اختر ملفاً بامتداد .svga');
      return null;
    }
    final Uint8List bytes = f.bytes!;
    try {
      await SvgaMovie.decode(bytes);
    } catch (_) {
      if (mounted) toast(context, 'ملف SVGA غير صالح');
      return null;
    }
    final path = 'emoji/${DateTime.now().millisecondsSinceEpoch}_${bytes.length}.svga';
    await supa.storage.from('fx').uploadBinary(path, bytes, fileOptions: const FileOptions(contentType: 'application/octet-stream', upsert: false));
    final url = supa.storage.from('fx').getPublicUrl(path);
    await AssetStore.put(url, bytes);
    return url;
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

  Future<void> _save() => _guard(() async {
        if (_name.text.trim().isEmpty) {
          toast(context, 'اكتب اسماً');
          return;
        }
        final hasMain = '${d['svga_url'] ?? ''}'.isNotEmpty;
        final hasRes = (d['result_urls'] as List).isNotEmpty;
        if (!hasMain && !hasRes) {
          toast(context, 'ارفع ملف SVGA أولاً');
          return;
        }
        d['name'] = _name.text.trim();
        d['price'] = int.tryParse(_price.text) ?? 0;
        d['sort'] = int.tryParse(_sort.text) ?? 0;
        if (d['currency'] == 'free') d['price'] = 0;
        d['scale'] = double.parse(_n('scale').toStringAsFixed(3));
        d['dx'] = double.parse(_n('dx').toStringAsFixed(3));
        d['dy'] = double.parse(_n('dy').toStringAsFixed(3));
        final id = await supa.rpc('emoji_item_save', params: {'p': d});
        d['id'] = id;
        _unsaved = false;
        if (mounted) {
          toast(context, 'تم الحفظ وطُبّق على قاعدة البيانات');
          Navigator.pop(context);
        }
      });

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف هذا العنصر نهائياً؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
        ],
      ),
    );
    if (ok != true) return;
    await _guard(() async {
      await supa.rpc('emoji_item_delete', params: {'p_id': d['id']});
      if (mounted) Navigator.pop(context);
    });
  }

  Map<String, dynamic> get _previewMeta {
    final res = (d['result_urls'] as List).cast<String>();
    final i = res.isEmpty ? 0 : _previewResult.clamp(0, res.length - 1);
    return {
      'url': d['svga_url'],
      'result_url': res.isEmpty ? null : res[i],
      'placement': d['placement'],
      'scale': d['scale'],
      'dx': d['dx'],
      'dy': d['dy'],
    };
  }

  Widget _stage() {
    const box = 260.0;
    const av = 84.0;
    final meta = _previewMeta;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: (_) => _s0 = _n('scale'),
      onScaleUpdate: (u) {
        setState(() {
          d['dx'] = _n('dx') + u.focalPointDelta.dx / av;
          d['dy'] = _n('dy') + u.focalPointDelta.dy / av;
          if (u.pointerCount > 1) d['scale'] = (_s0 * u.scale).clamp(0.3, 6.0);
        });
      },
      child: Container(
        width: box,
        height: box,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0B1B4D), Color(0xFF1E3A8A)]),
        ),
        child: Center(
          child: SizedBox(
            width: av + 14,
            height: av + 14,
            child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              EmojiFxWidget(status: true, key: ValueKey('pb$_replay${meta['url']}${meta['result_url']}'), meta: meta, size: av, behind: true),
              Container(
                width: av,
                height: av,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white24, border: Border.all(color: Colors.white54, width: 2)),
                child: const Icon(Icons.person_rounded, color: Colors.white70, size: 46),
              ),
              EmojiFxWidget(status: true, key: ValueKey('pf$_replay${meta['url']}${meta['result_url']}'), meta: meta, size: av),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _slider(String label, String key, double min, double max) => Row(children: [
        SizedBox(width: 70, child: Text(label, style: const TextStyle(fontSize: 12))),
        Expanded(
          child: Slider(
            value: _n(key).clamp(min, max).toDouble(),
            min: min,
            max: max,
            onChanged: (v) => setState(() => d[key] = v),
          ),
        ),
        SizedBox(width: 44, child: Text(_n(key).toStringAsFixed(2), style: const TextStyle(fontSize: 11))),
      ]);

  @override
  Widget build(BuildContext context) {
    final res = (d['result_urls'] as List).cast<String>();
    final game = '${d['game_kind'] ?? ''}'.isNotEmpty;
    return PopScope(
      canPop: !_unsaved,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final out = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('رفعت ملفاً ولم تضغط «حفظ»'),
            content: const Text('إن خرجت الآن لن يُضاف.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('خروج بلا حفظ')),
              FilledButton(onPressed: () => Navigator.pop(c, false), child: const Text('البقاء')),
            ],
          ),
        );
        if (out == true && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
      appBar: AppBar(title: Text(widget.item == null ? 'عنصر جديد' : 'تعديل عنصر'), actions: [
        if (widget.item != null) IconButton(onPressed: _busy ? null : _delete, icon: const Icon(Icons.delete_outline_rounded)),
      ]),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Center(child: _stage()),
        const SizedBox(height: 4),
        const Center(child: Text('اسحب بإصبع لتحريك الحركة، وبإصبعين لتكبيرها', style: TextStyle(fontSize: 12))),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton.icon(onPressed: () => setState(() => _replay++), icon: const Icon(Icons.replay_rounded), label: const Text('إعادة')),
          TextButton(
            onPressed: () => setState(() {
              d['dx'] = 0.0;
              d['dy'] = 0.0;
              d['scale'] = 1.6;
            }),
            child: const Text('تصفير الضبط'),
          ),
        ]),
        _slider('الحجم', 'scale', 0.3, 6),
        _slider('أفقي', 'dx', -3, 3),
        _slider('عمودي', 'dy', -3, 3),
        const Divider(),
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'الاسم')),
        const SizedBox(height: 8),
        const Text('الموضع', style: TextStyle(fontWeight: FontWeight.w800)),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'front', label: Text('فوق المايك')),
            ButtonSegment(value: 'behind', label: Text('خلف المايك')),
          ],
          selected: {'${d['placement']}'},
          onSelectionChanged: (s) => setState(() {
            d['placement'] = s.first;
            _replay++;
          }),
        ),
        const SizedBox(height: 10),
        if (_isGamePack) ...[
          DropdownButtonFormField<String>(
            value: '${d['game_kind'] ?? ''}'.isEmpty ? 'dice' : '${d['game_kind']}',
            decoration: const InputDecoration(labelText: 'نوع اللعبة'),
            items: [for (final e in _games.entries) if (e.key.isNotEmpty) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => d['game_kind'] = v ?? 'dice'),
          ),
          const SizedBox(height: 8),
        ],
        const Text('ملف SVGA الأساسي', style: TextStyle(fontWeight: FontWeight.w800)),
        Text(game ? 'يُعرض أولاً (التدحرج/الرمي) ثم تظهر النتيجة. اختياري إن اكتفيت بملفات النتائج.' : 'الحركة التي تظهر على المايك.', style: const TextStyle(fontSize: 12)),
        Row(children: [
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _guard(() async {
                      final u = await _pickSvga();
                      if (u != null) setState(() {
                        _unsaved = true;
                        d['svga_url'] = u;
                        _replay++;
                      });
                    }),
            icon: const Icon(Icons.upload_rounded),
            label: Text('${d['svga_url'] ?? ''}'.isEmpty ? 'رفع SVGA' : 'استبدال'),
          ),
          const SizedBox(width: 8),
          if ('${d['svga_url'] ?? ''}'.isNotEmpty) TextButton(onPressed: () => setState(() => d['svga_url'] = null), child: const Text('إزالة')),
        ]),
        if (game) ...[
          const SizedBox(height: 10),
          Text('نتائج اللعبة (${res.length}) — كل ملف نتيجة محتملة متساوية الاحتمال', style: const TextStyle(fontWeight: FontWeight.w800)),
          const Text('مثال النرد: 6 ملفات للأوجه، أو 4/5 حسب المناسبة. حجر ورقة مقص: 3 ملفات. تُحدَّد النتيجة عشوائياً على الخادم.', style: TextStyle(fontSize: 12)),
          for (var i = 0; i < res.length; i++)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(radius: 14, child: Text('${i + 1}')),
              title: Text(res[i].split('/').last, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    icon: const Icon(Icons.play_arrow_rounded),
                    onPressed: () => setState(() {
                          _previewResult = i;
                          _replay++;
                        })),
                IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => res.removeAt(i))),
              ]),
            ),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () => _guard(() async {
                      final u = await _pickSvga();
                      if (u != null) setState(() {
                        _unsaved = true;
                        res.add(u);
                        _previewResult = res.length - 1;
                        _replay++;
                      });
                    }),
            icon: const Icon(Icons.add_rounded),
            label: const Text('إضافة نتيجة (SVGA)'),
          ),
        ],
        const Divider(height: 28),
        const Text('السعر', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'free', label: Text('مجاني')),
            ButtonSegment(value: 'coins', label: Text('كونز 🪙')),
            ButtonSegment(value: 'gems', label: Text('ماسات 💎')),
          ],
          selected: {'${d['currency']}'},
          onSelectionChanged: (s) => setState(() => d['currency'] = s.first),
        ),
        if (d['currency'] != 'free') TextField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر لكل إرسال')),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: _sort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الترتيب'))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('المدة ${((d['duration_ms'] as num) / 1000).toStringAsFixed(1)} ث', style: const TextStyle(fontSize: 12)),
              Slider(value: (d['duration_ms'] as num).toDouble().clamp(1000, 10000), min: 1000, max: 10000, onChanged: (v) => setState(() => d['duration_ms'] = v.round())),
            ]),
          ),
        ]),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('مفعّل للاعبين'), value: d['active'] == true, onChanged: (v) => setState(() => d['active'] = v)),
        const SizedBox(height: 8),
        FilledButton(onPressed: _busy ? null : _save, child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_busy ? '...' : 'حفظ'))),
        const SizedBox(height: 30),
      ]),
    ));
  }
}
