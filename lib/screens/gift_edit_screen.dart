import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../gift_image.dart';
import '../gift_stage.dart';
import '../main.dart';
import '../media.dart';
import '../svga.dart';
import '../theme.dart';
import 'gift_sim_screen.dart';

/// محرر هدية: الغلاف والاسم والسعر والنوع وحركة SVGA (مسودة ← تجربة ← نشر).
class GiftEditScreen extends StatefulWidget {
  final Map<String, dynamic>? gift; // null = هدية جديدة
  const GiftEditScreen({super.key, this.gift});
  @override
  State<GiftEditScreen> createState() => _GiftEditScreenState();
}

class _GiftEditScreenState extends State<GiftEditScreen> {
  String? _id;
  Map<String, dynamic> _g = {};
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _sort = TextEditingController();
  final _emoji = TextEditingController();
  String _cur = 'gems';
  bool _active = false, _staged = true, _busy = false;
  String? _image;

  @override
  void initState() {
    super.initState();
    _id = widget.gift == null ? null : '${widget.gift!['id']}';
    _fill(widget.gift ?? const {});
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _sort.dispose();
    _emoji.dispose();
    super.dispose();
  }

  void _fill(Map<String, dynamic> g) {
    _g = Map<String, dynamic>.from(g);
    _name.text = '${g['name'] ?? ''}';
    _price.text = '${g['price'] ?? ''}';
    _sort.text = '${g['sort'] ?? ''}';
    _emoji.text = '${g['emoji'] ?? '🎁'}';
    _cur = '${g['currency'] ?? 'gems'}';
    _active = g['active'] == true;
    _staged = g['show_room'] != false;
    _image = g['image_url'] as String?;
  }

  String get _draft => '${_g['draft_svga'] ?? ''}';
  String get _live => '${_g['svga_url'] ?? ''}';

  Future<void> _guard(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      final s = '$e';
      if (mounted) {
        toast(
            context,
            s.contains('bad price')
                ? 'السعر بين 1 و 1000000'
                : s.contains('bad name')
                    ? 'الاسم من 1 إلى 40 حرفاً'
                    : friendlyError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reload() async {
    await GiftCatalog.load(force: true);
    final g = GiftCatalog.of(_id);
    if (g != null && mounted) setState(() => _fill(g));
  }

  /// يحفظ الحقول (ومعها أي قيم إضافية) على الخادم.
  Future<void> _persist([Map<String, dynamic> extra = const {}]) async {
    final id = await supa.rpc('gift_admin_save', params: {
      'p': {
        'id': _id,
        'name': _name.text.trim(),
        'price': int.tryParse(_price.text.trim()) ?? 0,
        'currency': _cur,
        'emoji': _emoji.text.trim(),
        'image_url': _image ?? '',
        if (int.tryParse(_sort.text.trim()) != null) 'sort': int.parse(_sort.text.trim()),
        'active': _active,
        'show_room': _staged,
        ...extra,
      }
    });
    _id = '$id';
    await _reload();
  }

  Future<void> _pickCover() => _guard(() async {
        final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'gif'], withData: true);
        final f = r?.files.single;
        if (f == null || f.bytes == null) return;
        if (f.bytes!.length > 4 * 1024 * 1024) {
          if (mounted) toast(context, 'الغلاف أكبر من 4 ميغا');
          return;
        }
        final ext = extOf(f.name, ['png', 'jpg', 'jpeg', 'webp', 'gif'], 'png');
        final url = await uploadMedia(
            bucket: 'game-media', folder: 'gifts', bytes: f.bytes!, ext: ext, contentType: 'image/${ext == 'jpg' ? 'jpeg' : ext}');
        if (mounted) setState(() => _image = url);
        if (mounted) toast(context, 'رُفع الغلاف، اضغط «حفظ»');
      });

  Future<void> _pickSvga() => _guard(() async {
        final r = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
        final f = r?.files.single;
        if (f == null || f.bytes == null) return;
        if (!f.name.toLowerCase().endsWith('.svga')) {
          if (mounted) toast(context, 'اختر ملفاً بامتداد .svga');
          return;
        }
        final bytes = f.bytes!;
        if (bytes.length > 15 * 1024 * 1024) {
          if (mounted) toast(context, 'الملف أكبر من 15 ميغا');
          return;
        }
        try {
          await SvgaMovie.decode(bytes);
        } catch (_) {
          if (mounted) toast(context, 'ملف SVGA غير صالح');
          return;
        }
        final url = await uploadMedia(bucket: 'game-media', folder: 'gifts', bytes: bytes, ext: 'svga', contentType: 'application/octet-stream');
        await _persist({'draft_svga': url});
        if (mounted) {
          toast(context, bytes.length > 5 * 1024 * 1024 ? 'حُفظ كمسودة. الملف كبير وقد يبطئ الهواتف الضعيفة' : 'حُفظ كمسودة. جرّبه ثم انشره');
        }
      });

  Future<void> _try() async {
    final m = Map<String, dynamic>.from(_g)..['svga_url'] = _draft.isNotEmpty ? _draft : _live;
    await GiftTune.load();
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => GiftSimScreen(gift: m)));
    await _reload();
  }

  Future<void> _animSet(bool publish) => _guard(() async {
        await supa.rpc('gift_anim_set', params: {'p_gift': _id, 'p_publish': publish});
        await _reload();
        if (mounted) toast(context, publish ? 'نُشرت الهدية المتحركة للجميع' : 'أُلغي النشر وبقيت كمسودة');
      });

  Widget _h(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w900)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_id == null ? 'هدية جديدة' : '${_g['name'] ?? ''}')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Center(
          child: Container(
            width: 120,
            height: 120,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: C.glass, borderRadius: BorderRadius.circular(18)),
            child: GiftImage(image: _image, emoji: _emoji.text.isEmpty ? '🎁' : _emoji.text, size: 96),
          ),
        ),
        Center(
          child: TextButton.icon(onPressed: _busy ? null : _pickCover, icon: const Icon(Icons.image_rounded), label: const Text('تغيير الغلاف')),
        ),
        TextField(controller: _name, maxLength: 40, decoration: const InputDecoration(labelText: 'اسم الهدية')),
        Row(children: [
          Expanded(child: TextField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر'))),
          const SizedBox(width: 10),
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'gems', label: Text('💎')), ButtonSegment(value: 'coins', label: Text('🪙'))],
            selected: {_cur},
            onSelectionChanged: (s) => setState(() => _cur = s.first),
          ),
        ]),
        Row(children: [
          Expanded(child: TextField(controller: _sort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الترتيب (فارغ = الأخير)'))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: _emoji, maxLength: 4, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'إيموجي بديل', counterText: ''))),
        ]),
        _h('ماذا يحدث عند إرسالها؟'),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('هدية مجسمة')),
            ButtonSegment(value: false, label: Text('تطير للمايك')),
          ],
          selected: {_staged},
          onSelectionChanged: (s) => setState(() => _staged = s.first),
        ),
        const SizedBox(height: 4),
        Text(
            _staged
                ? 'تظهر حركة SVGA على الشاشة مع المرسل والمستقبل. قبل نشر الحركة تطير صورة الغلاف.'
                : 'تطير صورة الغلاف نحو مايك المستقبل.',
            style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('ظاهرة للاعبين في قائمة الإهداء'), value: _active, onChanged: (v) => setState(() => _active = v)),
        FilledButton(
          onPressed: _busy
              ? null
              : () => _guard(() async {
                    await _persist();
                    if (mounted) toast(context, 'تم الحفظ');
                  }),
          child: const Text('حفظ'),
        ),
        _h('الحركة المجسمة (SVGA)'),
        if (_id == null)
          const Text('احفظ الهدية أولاً ثم ارفع حركتها.', style: TextStyle(fontSize: 12))
        else ...[
          Text(
              _live.isNotEmpty
                  ? (_draft.isNotEmpty ? 'منشورة، ولديك مسودة جديدة لم تنشر' : 'منشورة للاعبين ✓')
                  : (_draft.isNotEmpty ? 'مسودة لا يراها اللاعبون' : 'لا توجد حركة بعد'),
              style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 8),
          if (_draft.isNotEmpty || _live.isNotEmpty) ...[
            Container(
              height: 320,
              decoration: BoxDecoration(color: const Color(0xFF0A0F45), borderRadius: BorderRadius.circular(18)),
              child: SvgaView(key: ValueKey(_draft.isNotEmpty ? _draft : _live), src: _draft.isNotEmpty ? _draft : _live, loop: true, status: true),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(onPressed: _busy ? null : _pickSvga, icon: const Icon(Icons.upload_rounded), label: Text(_busy ? '...' : 'رفع ملف SVGA')),
          if (_draft.isNotEmpty || _live.isNotEmpty)
            OutlinedButton.icon(onPressed: _busy ? null : _try, icon: const Icon(Icons.play_circle_rounded), label: const Text('تجربة وضبط (محاكي)')),
          if (_draft.isNotEmpty) FilledButton.icon(onPressed: _busy ? null : () => _animSet(true), icon: const Icon(Icons.publish_rounded), label: const Text('نشر للاعبين')),
          if (_live.isNotEmpty) TextButton(onPressed: _busy ? null : () => _animSet(false), child: const Text('إلغاء النشر')),
        ],
        const SizedBox(height: 30),
      ]),
    );
  }
}
