import '../asset_store.dart';
import '../rocket.dart' show kRocketNames;
import 'rocket_sim_screen.dart';
import 'gift_sim_screen.dart';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../fx_slots.dart';
import '../main.dart';
import '../svga.dart';
import '../theme.dart';
import 'entry_tune_screen.dart';

class _SlotDef {
  final String slot, label;
  final bool entry; // دخولية: اسم + غلاف + ملء الشاشة
  final String? tuneKey;
  const _SlotDef(this.slot, this.label, {this.entry = false, this.tuneKey});
}

const _entrySlots = <_SlotDef>[
  _SlotDef('entry:vip1', 'دخولية VIP 1', entry: true, tuneKey: 'vip:1'),
  _SlotDef('entry:vip2', 'دخولية VIP 2', entry: true, tuneKey: 'vip:2'),
  _SlotDef('entry:vip3', 'دخولية VIP 3', entry: true, tuneKey: 'vip:3'),
  _SlotDef('entry:vip4', 'دخولية VIP 4', entry: true, tuneKey: 'vip:4'),
  _SlotDef('entry:vip5', 'دخولية VIP 5', entry: true, tuneKey: 'vip:5'),
  _SlotDef('entry:vip6', 'دخولية VIP 6', entry: true, tuneKey: 'vip:6'),
  _SlotDef('entry:super', 'دخولية Super Admin', entry: true, tuneKey: 'super'),
];

final _vipSlots = <_SlotDef>[
  for (var i = 1; i <= 6; i++) _SlotDef('badge:vip$i', 'شارة VIP $i (بجانب الاسم)'),
  for (var i = 3; i <= 6; i++) _SlotDef('title:vip$i', 'لقب VIP $i'),
  for (var i = 1; i <= 6; i++) _SlotDef('frame:vip$i', 'إطار VIP $i'),
  const _SlotDef('namebadge:vip6', 'شارة اسم صاحب VIP6 (المتحركة)'),
];

final _waveSlots = <_SlotDef>[
  for (var i = 2; i <= 6; i++) _SlotDef('wave:vip$i', 'موجات الصوت VIP $i'),
  const _SlotDef('wave:super', 'موجات الصوت Super Admin'),
];

final _rocketSlots = <_SlotDef>[
  const _SlotDef('rocket:stage', 'خلفية مسرح الصاروخ (المنصة والإطارات والأنبوب)'),
  for (var i = 1; i <= 4; i++) _SlotDef('rocket:icon$i', 'أيقونة ${kRocketNames[i - 1]}'),
  for (var i = 1; i <= 4; i++) _SlotDef('rocket:badge$i', 'شارة انطلاق ${kRocketNames[i - 1]} (تظهر للجميع)'),
];

const _saSlots = <_SlotDef>[
  _SlotDef('sa:badge', 'شارة Super Admin'),
  _SlotDef('sa:title', 'لقب Super Admin'),
  _SlotDef('sa:frame', 'إطار Super Admin'),
  _SlotDef('sa:honor', 'تأثير شارة الشرف (Super Admin)'),
  _SlotDef('sa:logo', 'شعار Super Admin'),
  _SlotDef('sa:bomb', 'تأثير قصف الروم والمايكات'),
];

String _mb(int? b) => b == null ? '-' : '${(b / 1048576).toStringAsFixed(1)} MB';

class FxStudioScreen extends StatefulWidget {
  const FxStudioScreen({super.key});
  @override
  State<FxStudioScreen> createState() => _FxStudioScreenState();
}

class _FxStudioScreenState extends State<FxStudioScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    FxSlots.load().then((_) {
      if (mounted) setState(() => _loading = false);
    });
  }

  Widget _tile(_SlotDef d) {
    final s = FxSlots.raw(d.slot);
    final live = FxSlots.has(d.slot);
    final draft = s?.draft != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        tileColor: C.glass,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(d.label, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(
            '${live ? 'مخصّص منشور (${_mb(s!.sizeBytes)})' : 'الملف المضمّن في التطبيق'}${draft ? ' · توجد مسوّدة غير منشورة' : ''}',
            style: TextStyle(color: live ? const Color(0xFF15803D) : C.inkSoft, fontSize: 12)),
        trailing: const Icon(Icons.chevron_left_rounded),
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => FxSlotScreen(def: d)));
          if (mounted) setState(() {});
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget h(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)));
    return Scaffold(
      appBar: AppBar(title: const Text('استوديو التأثيرات')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : ListView(padding: const EdgeInsets.all(12), children: [
              const Text('ارفع ملف SVGA لأي خانة، جرّبه كمسوّدة، ثم انشره ليراه الجميع مباشرة دون تحديث التطبيق.',
                  style: TextStyle(color: C.inkSoft, height: 1.5)),
              h('الدخوليات'),
              for (final d in _entrySlots) _tile(d),
              h('مظاهر VIP (شارة · لقب · إطار)'),
              for (final d in _vipSlots) _tile(d),
              h('موجات الصوت حول المايك'),
              for (final d in _waveSlots) _tile(d),
              h('الصواريخ'),
              ListTile(
                leading: const Icon(Icons.rocket_launch_rounded),
                title: const Text('محاكي الصواريخ (المسرح والشارات والأيقونة)'),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RocketSimScreen())),
              ),
              for (final d in _rocketSlots) _tile(d),
              h('الهدايا'),
              ListTile(
                leading: const Icon(Icons.card_giftcard_rounded),
                title: const Text('استوديو الهدايا (رفع ونشر وضبط)'),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GiftSimListScreen())),
              ),
              h('مظاهر Super Admin'),
              for (final d in _saSlots) _tile(d),
            ]),
    );
  }
}

class FxSlotScreen extends StatefulWidget {
  final _SlotDef def;
  const FxSlotScreen({super.key, required this.def});
  @override
  State<FxSlotScreen> createState() => _FxSlotScreenState();
}

class _FxSlotScreenState extends State<FxSlotScreen> {
  bool _busy = false;
  List<Map<String, dynamic>> _hist = [];

  String get _slot => widget.def.slot;
  FxSlot? get _s => FxSlots.raw(_slot);
  Map<String, dynamic> get _draft => Map<String, dynamic>.from(_s?.draft ?? {});

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      await FxSlots.load();
      final r = await supa.from('fx_history').select().eq('slot', _slot).order('id', ascending: false).limit(10);
      _hist = List<Map<String, dynamic>>.from(r);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() {});
  }

  Future<T?> _guard<T>(Future<T> Function() f) async {
    setState(() => _busy = true);
    try {
      return await f();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _prefix => widget.def.entry ? 'entry_' : (_slot == 'sa:bomb' ? 'bomb_' : 'a_');

  Future<String> _upload(Uint8List bytes, String name, String type) async {
    final path = '${_slot.replaceAll(':', '_')}/$name';
    await supa.storage.from('fx').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: type, upsert: false));
    if (path.endsWith('.svga')) await AssetStore.put(supa.storage.from('fx').getPublicUrl(path), bytes);
    return supa.storage.from('fx').getPublicUrl(path);
  }

  Future<void> _pickSvga() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
    final f = r?.files.single;
    if (f == null || f.bytes == null) return;
    if (!f.name.toLowerCase().endsWith('.svga')) {
      toast(context, 'اختر ملفاً بامتداد .svga');
      return;
    }
    final bytes = f.bytes!;
    await _guard(() async {
      final mv = await SvgaMovie.decode(bytes);
      final warn = <String>[];
      if (bytes.length > 15 * 1048576) warn.add('الحجم كبير (${_mb(bytes.length)}) وقد يبطئ الهواتف الضعيفة');
      if (mv.w * mv.h * mv.frames > 400 * 600 * 130) warn.add('عدد الإطارات والأبعاد مرتفع وقد يستهلك ذاكرة كبيرة');
      if (warn.isNotEmpty && mounted) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('تنبيه'),
            content: Text('${warn.join('\n')}\n\nالمتابعة؟'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('متابعة')),
            ],
          ),
        );
        if (ok != true) return;
      }
      final url = await _upload(bytes, '$_prefix${DateTime.now().millisecondsSinceEpoch}.svga', 'application/octet-stream');
      final d = _draft
        ..['url'] = url
        ..['w'] = mv.w.round()
        ..['h'] = mv.h.round()
        ..['frames'] = mv.frames
        ..['audio'] = mv.audios.isNotEmpty
        ..['size'] = bytes.length;
      await supa.rpc('fx_set_draft', params: {'p_slot': _slot, 'p_draft': d});
      await _reload();
      if (mounted) toast(context, 'رُفع كمسوّدة. جرّبه ثم انشره');
    });
  }

  Future<void> _pickCover() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    final f = r?.files.single;
    if (f == null || f.bytes == null) return;
    final ext = f.name.contains('.') ? f.name.split('.').last.toLowerCase() : 'png';
    await _guard(() async {
      final url = await _upload(f.bytes!, 'cover_${DateTime.now().millisecondsSinceEpoch}.$ext', ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg');
      final d = _draft..['cover'] = url;
      await supa.rpc('fx_set_draft', params: {'p_slot': _slot, 'p_draft': d});
      await _reload();
    });
  }

  Future<void> _setFullscreen(bool v) async {
    await _guard(() async {
      if (_s?.draft != null) {
        final d = _draft..['fullscreen'] = v;
        await supa.rpc('fx_set_draft', params: {'p_slot': _slot, 'p_draft': d});
      } else if (FxSlots.has(_slot)) {
        await supa.rpc('fx_toggle', params: {'p_slot': _slot, 'p_enabled': true, 'p_fullscreen': v});
      }
      await _reload();
    });
  }

  Future<void> _publish() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('نشر للجميع؟'),
        content: const Text('سيظهر هذا التأثير عند كل المستخدمين مباشرة. يبقى القديم محفوظاً ويمكنك التراجع.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('نشر')),
        ],
      ),
    );
    if (ok != true) return;
    await _guard(() async {
      await supa.rpc('fx_publish', params: {'p_slot': _slot});
      await _reload();
      if (mounted) toast(context, 'تم النشر');
    });
  }

  Future<void> _disable() async {
    await _guard(() async {
      await supa.rpc('fx_toggle', params: {'p_slot': _slot, 'p_enabled': false, 'p_fullscreen': _s?.fullscreen ?? true});
      await _reload();
      if (mounted) toast(context, 'عاد التطبيق للملف المضمّن');
    });
  }

  Future<void> _rollback(int id) async {
    await _guard(() async {
      await supa.rpc('fx_rollback', params: {'p_slot': _slot, 'p_hist': id});
      await _reload();
      if (mounted) toast(context, 'تم التراجع');
    });
  }

  /// الملف المعروض للمعاينة: المسوّدة إن وُجدت وإلا المنشور.
  String? get _previewUrl => (_s?.draft?['url'] as String?) ?? (FxSlots.has(_slot) ? _s!.url : null);
  bool get _previewFull => (_s?.draft?['fullscreen'] as bool?) ?? _s?.fullscreen ?? true;

  @override
  Widget build(BuildContext context) {
    final d = widget.def;
    final s = _s;
    final draft = s?.draft;
    final url = _previewUrl;
    return Scaffold(
      appBar: AppBar(title: Text(d.label)),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        if (s != null && FxSlots.has(_slot))
          _card('المنشور الآن', '${_mb(s.sizeBytes)} · ${s.frames ?? '-'} إطار · ${s.w}×${s.h}${s.hasAudio ? ' · فيه صوت' : ''}', const Color(0xFFDCFCE7))
        else
          _card('المنشور الآن', 'الملف المضمّن في التطبيق', const Color(0xFFF3F4F6)),
        if (draft != null)
          _card('مسوّدة (لا يراها المستخدمون)', '${_mb((draft['size'] as num?)?.toInt())} · ${draft['frames'] ?? '-'} إطار${draft['url'] == null ? ' · الغلاف/الإعداد فقط' : ''}', const Color(0xFFFEF3C7)),
        const SizedBox(height: 10),
        if (url != null)
          Center(
            child: Container(
              height: 280,
              width: widget.def.entry ? 160 : 220,
              color: const Color(0xFF111827),
              child: SvgaView(key: ValueKey(url), src: url, loop: true, status: true, cover: widget.def.entry && _previewFull),
            ),
          ),
        const SizedBox(height: 10),
        FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: C.pink, minimumSize: const Size.fromHeight(48)),
            onPressed: _busy ? null : _pickSvga,
            icon: const Icon(Icons.upload_file_rounded),
            label: const Text('رفع ملف SVGA', style: TextStyle(fontWeight: FontWeight.w900))),
        if (d.entry) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              onPressed: _busy ? null : _pickCover,
              icon: const Icon(Icons.image_outlined),
              label: Text(((draft?['cover'] ?? s?.cover) != null) ? 'تغيير الغلاف' : 'رفع غلاف (صورة المعاينة)')),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('تملأ شاشة الروم', style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: const Text('إيقافها يعرض الدخولية كاملة بنسبتها دون قص'),
            value: _previewFull,
            onChanged: _busy ? null : _setFullscreen,
          ),
          if (url != null) ...[
            OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                onPressed: _busy
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => EntryTuneScreen(
                                args: EntryTuneArgs(
                                    key: d.tuneKey!,
                                    label: d.label,
                                    src: url,
                                    stage: _previewFull ? 'screen' : 'tall',
                                    cover: _previewFull,
                                    aspect: _previewFull ? null : ((draft?['w'] ?? s?.w) != null && (draft?['h'] ?? s?.h) != null ? ((draft?['w'] ?? s!.w) as num) / ((draft?['h'] ?? s!.h) as num) : null))))),
                icon: const Icon(Icons.tune_rounded),
                label: const Text('ضبط مكان الاسم (محاكاة)')),
          ],
        ],
        const SizedBox(height: 14),
        if (draft != null && draft['url'] != null || (draft != null && (draft['cover'] != null || draft['fullscreen'] != null)))
          FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF15803D), minimumSize: const Size.fromHeight(50)),
              onPressed: _busy ? null : _publish,
              icon: const Icon(Icons.public_rounded),
              label: const Text('نشر للجميع', style: TextStyle(fontWeight: FontWeight.w900))),
        if (FxSlots.has(_slot)) ...[
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _busy ? null : _disable, child: const Text('إيقاف المخصّص والرجوع للمضمّن')),
        ],
        if (_hist.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Text('النسخ السابقة (للتراجع)', style: TextStyle(fontWeight: FontWeight.w900)),
          for (final h in _hist)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${'${h['created_at']}'.substring(0, 16).replaceAll('T', ' ')}  ·  ${_mb((h['size_bytes'] as num?)?.toInt())}'),
              trailing: TextButton(onPressed: _busy ? null : () => _rollback((h['id'] as num).toInt()), child: const Text('استرجاع')),
            ),
        ],
        if (_busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(color: C.pink))),
      ]),
    );
  }

  Widget _card(String t, String sub, Color c) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: const TextStyle(fontWeight: FontWeight.w900)),
          Text(sub, style: const TextStyle(fontSize: 12.5)),
        ]),
      );
}
