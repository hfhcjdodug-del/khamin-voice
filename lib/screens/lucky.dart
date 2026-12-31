import 'package:cached_network_image/cached_network_image.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../ads.dart';
import '../main.dart';
import '../media.dart';
import '../theme.dart';
import 'banners.dart';

/// ================= روليت الحظ (المنطق كله في الخادم) =================

Future<void> showLuckyWheel(BuildContext context) async {
  await showDialog<void>(context: context, barrierColor: Colors.black54, builder: (_) => const _LuckyDialog());
}

class _LuckyDialog extends StatefulWidget {
  const _LuckyDialog();
  @override
  State<_LuckyDialog> createState() => _LuckyDialogState();
}

class _LuckyDialogState extends State<_LuckyDialog> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  Map<String, dynamic>? _info;
  List<Map<String, dynamic>> _prizes = [];
  double _from = 0, _to = 0, _angle = 0;
  bool _busy = false;
  String? _err;

  @override
  void initState() {
    super.initState();
    _c.addListener(() => setState(() => _angle = _from + (_to - _from) * Curves.easeOutQuart.transform(_c.value)));
    _load();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = Map<String, dynamic>.from(await supa.rpc('lucky_info') as Map);
      if (!mounted) return;
      setState(() {
        _info = r;
        _prizes = [for (final p in (r['prizes'] as List)) Map<String, dynamic>.from(p as Map)];
        _err = null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  Future<void> _spin() async {
    final i = _info;
    if (_busy || i == null || _prizes.isEmpty || _c.isAnimating) return;
    setState(() => _busy = true);
    try {
      if (i['stage'] == 'ad' && !await watchRewardedAd(context)) return;
      final r = Map<String, dynamic>.from(await claimWithAd('lucky_spin') as Map);
      final seg = (r['seg'] as num).toInt();
      final sweep = 2 * math.pi / _prizes.length;
      final center = (seg + 0.5) * sweep + (math.Random().nextDouble() - 0.5) * sweep * 0.6;
      _from = _angle;
      _to = _angle - (_angle % (2 * math.pi)) + 2 * math.pi * 6 + ((2 * math.pi - center) % (2 * math.pi));
      _c.forward(from: 0);
      await Future<void>.delayed(const Duration(milliseconds: 4400));
      if (!mounted) return;
      final coins = r['kind'] == 'coins';
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('مبروك! 🎉'),
          content: Text('ربحت ${r['amount']} ${coins ? '🪙 عملة ذهبية' : '💎 ماسة'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('حسناً'))],
        ),
      );
      await _load();
    } catch (e) {
      if (mounted) {
        final s = e.toString();
        toast(context, s.contains('no more spins') ? 'انتهت محاولات اليوم، عُد غداً' : s.contains('disabled') ? 'الروليت متوقف حالياً' : friendlyError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = _info;
    final done = i?['done'] == true;
    final enabled = i?['enabled'] != false;
    String label = '';
    String sub = '';
    if (i != null) {
      final fu = (i['free_used'] as num).toInt(), ft = (i['free_total'] as num).toInt();
      final au = (i['ads_used'] as num).toInt(), ma = (i['max_ads'] as num).toInt();
      if (fu < ft) {
        label = 'لف الروليت';
        sub = 'محاولة مجانية ${fu + 1} من $ft';
      } else if (au < ma) {
        label = 'شاهد إعلاناً ولف';
        sub = 'محاولات الإعلانات: $au من $ma اليوم';
      } else {
        label = 'انتهت محاولات اليوم';
        sub = 'عُد غداً';
      }
    }
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(18),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3B1E8F), Color(0xFF1E1459)]),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0xFFFFD36B), width: 2),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            GestureDetector(onTap: () => Navigator.pop(context), child: const Icon(Icons.close_rounded, color: Colors.white70)),
            const Expanded(child: Text('روليت الحظ 🎡', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900))),
            const SizedBox(width: 24),
          ]),
          const SizedBox(height: 12),
          if (_err != null)
            Padding(padding: const EdgeInsets.all(20), child: Text(_err!, style: const TextStyle(color: Colors.white)))
          else if (i == null)
            const Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator(color: Colors.white))
          else if (!enabled)
            const Padding(padding: EdgeInsets.all(30), child: Text('الروليت متوقف حالياً', style: TextStyle(color: Colors.white, fontSize: 16)))
          else ...[
            SizedBox(
              width: 280,
              height: 296,
              child: Stack(alignment: Alignment.topCenter, children: [
                Positioned(top: 16, child: SizedBox(width: 270, height: 270, child: CustomPaint(painter: _WheelPainter(_prizes, _angle)))),
                const Icon(Icons.arrow_drop_down_rounded, size: 52, color: Color(0xFFFFD36B)),
              ]),
            ),
            const SizedBox(height: 8),
            Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFFB400), foregroundColor: const Color(0xFF3B1E00)),
                onPressed: (_busy || done) ? null : _spin,
                child: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  final List<Map<String, dynamic>> prizes;
  final double angle;
  _WheelPainter(this.prizes, this.angle);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final R = size.width / 2;
    canvas.drawCircle(c, R, Paint()..shader = const SweepGradient(colors: [Color(0xFFFDE68A), Color(0xFFF59E0B), Color(0xFFFDE68A), Color(0xFFB45309), Color(0xFFFDE68A)]).createShader(Rect.fromCircle(center: c, radius: R)));
    final r = R - 10;
    final n = prizes.length;
    if (n == 0) return;
    final sweep = 2 * math.pi / n;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    for (var k = 0; k < n; k++) {
      final coins = prizes[k]['kind'] == 'coins';
      final start = -math.pi / 2 + k * sweep;
      final cols = coins ? [const Color(0xFFFFC53D), const Color(0xFFF59E0B)] : [const Color(0xFF38BDF8), const Color(0xFF6366F1)];
      final col = k.isEven ? cols[0] : cols[1];
      canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: r), start, sweep, true, Paint()..color = col);
      canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: r), start, sweep, true,
          Paint()..color = Colors.white.withValues(alpha: 0.6)..style = PaintingStyle.stroke..strokeWidth = 1.5);
      canvas.save();
      canvas.rotate(start + sweep / 2);
      final tp = TextPainter(
        text: TextSpan(text: '${coins ? '🪙' : '💎'}\n${prizes[k]['amount']}', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900, height: 1.1, shadows: [Shadow(color: Colors.black54, blurRadius: 3)])),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.translate(r * 0.66, 0);
      canvas.rotate(math.pi / 2);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
    canvas.restore();
    canvas.drawCircle(c, 20, Paint()..color = const Color(0xFF3B1E8F));
    canvas.drawCircle(c, 20, Paint()..color = const Color(0xFFFFD36B)..style = PaintingStyle.stroke..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter o) => o.angle != angle || o.prizes != prizes;
}

/// ================= بانر الغرفة الصغير (مربع، من جدول room_mini) =================

class RoomMiniBanner extends StatefulWidget {
  const RoomMiniBanner({super.key});
  @override
  State<RoomMiniBanner> createState() => _RoomMiniBannerState();
}

class _RoomMiniBannerState extends State<RoomMiniBanner> {
  List<Map<String, dynamic>> _b = [];
  int _i = 0;
  bool _hidden = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _load();
    _t = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted && _b.length > 1) setState(() => _i = (_i + 1) % _b.length);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await supa.from('room_mini').select().eq('active', true).order('sort_idx');
      if (mounted) setState(() => _b = List<Map<String, dynamic>>.from(r));
    } catch (_) {}
  }

  static (IconData, List<Color>) _look(String k) => switch (k) {
        'lucky' => (Icons.casino_rounded, const [Color(0xFFFFB400), Color(0xFFFF5E8A)]),
        'daily' => (Icons.card_giftcard_rounded, const [Color(0xFFFF8AD0), Color(0xFF7B4DFF)]),
        'game' => (Icons.sports_esports_rounded, const [Color(0xFF34D399), Color(0xFF2563EB)]),
        'shop' => (Icons.storefront_rounded, const [Color(0xFFF472B6), Color(0xFFDB2777)]),
        'event' => (Icons.emoji_events_rounded, const [Color(0xFFFBBF24), Color(0xFFD97706)]),
        _ => (Icons.link_rounded, const [Color(0xFF60A5FA), Color(0xFF4F46E5)]),
      };

  @override
  Widget build(BuildContext context) {
    if (_hidden || _b.isEmpty) return const SizedBox.shrink();
    final b = _b[_i % _b.length];
    final img = (b['image_url'] as String?) ?? '';
    final (ic, cols) = _look(b['kind'] as String);
    final title = (b['title'] as String?) ?? '';
    return SizedBox(
      width: 60,
      height: title.isEmpty ? 60 : 76,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () => openBannerTarget(context, b),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: Column(key: ValueKey(b['id']), mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: cols),
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 3))],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: img.startsWith('http')
                      ? Image(image: CachedNetworkImageProvider(img), fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(ic, color: Colors.white, size: 28))
                      : Icon(ic, color: Colors.white, size: 28),
                ),
                if (title.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
                  ),
              ]),
            ),
          ),
        ),
        Positioned(
          top: -4,
          left: -4,
          child: GestureDetector(
            onTap: () => setState(() => _hidden = true),
            child: Container(
              width: 18,
              height: 18,
              decoration: const BoxDecoration(color: Color(0xCC000000), shape: BoxShape.circle),
              child: const Icon(Icons.close_rounded, color: Colors.white, size: 12),
            ),
          ),
        ),
      ]),
    );
  }
}

/// ================= لوحة المدير: بانر الغرفة الصغير =================

const _miniKinds = {'daily': 'هدايا يومية', 'lucky': 'روليت الحظ', 'game': 'لعبة', 'event': 'نجمة الأسبوع', 'shop': 'المتجر', 'url': 'رابط'};

class RoomMiniAdminTab extends StatefulWidget {
  const RoomMiniAdminTab({super.key});
  @override
  State<RoomMiniAdminTab> createState() => _RoomMiniAdminTabState();
}

class _RoomMiniAdminTabState extends State<RoomMiniAdminTab> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.from('room_mini').select().order('sort_idx');
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(r));
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _edit(Map<String, dynamic>? row) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _MiniForm(row: row),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.all(14), children: [
      const Text('هذه المربعات الصغيرة تظهر داخل الروم بجانب أزرار الهدايا وتدور كل 4 ثوانٍ. الصورة اختيارية (مربعة، يفضل 200×200).',
          style: TextStyle(fontSize: 12.5, color: Colors.black54, height: 1.5)),
      const SizedBox(height: 10),
      FilledButton.icon(onPressed: () => _edit(null), icon: const Icon(Icons.add_rounded), label: const Text('إضافة عنصر')),
      if (_rows.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('لا توجد عناصر — لن يظهر شيء في الغرف'))),
      for (final b in _rows)
        Card(
          margin: const EdgeInsets.only(top: 8),
          child: ListTile(
            onTap: () => _edit(b),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 44,
                height: 44,
                child: (b['image_url'] as String).startsWith('http')
                    ? Image(image: CachedNetworkImageProvider(b['image_url'] as String), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported_outlined))
                    : Container(color: const Color(0xFFEDE9FE), child: const Icon(Icons.apps_rounded, color: Color(0xFF7C3AED))),
              ),
            ),
            title: Text((b['title'] as String).isEmpty ? _miniKinds[b['kind']] ?? '' : b['title'] as String, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('${_miniKinds[b['kind']] ?? b['kind']} · ترتيب ${b['sort_idx']}${b['active'] == true ? '' : ' · متوقف'}'),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(title: const Text('حذف العنصر؟'), actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
                  ]),
                );
                if (ok == true) {
                  await supa.from('room_mini').delete().eq('id', b['id']);
                  _load();
                }
              },
            ),
          ),
        ),
    ]);
  }
}

class _MiniForm extends StatefulWidget {
  final Map<String, dynamic>? row;
  const _MiniForm({this.row});
  @override
  State<_MiniForm> createState() => _MiniFormState();
}

class _MiniFormState extends State<_MiniForm> {
  late final _title = TextEditingController(text: widget.row?['title'] as String? ?? '');
  late final _target = TextEditingController(text: widget.row?['target'] as String? ?? '');
  late final _sort = TextEditingController(text: '${widget.row?['sort_idx'] ?? 0}');
  late String _kind = widget.row?['kind'] as String? ?? 'daily';
  late String _img = widget.row?['image_url'] as String? ?? '';
  late bool _active = widget.row?['active'] as bool? ?? true;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _target.dispose();
    _sort.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 500, imageQuality: 90);
    if (f == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await f.readAsBytes();
      final ext = extOf(f.name, ['jpg', 'jpeg', 'png', 'webp'], 'png');
      final u = await uploadMedia(bucket: 'banners', folder: 'm', bytes: bytes, ext: ext, contentType: 'image/${ext == 'jpg' ? 'jpeg' : ext}');
      if (mounted) setState(() => _img = u);
    } catch (e) {
      if (mounted) toast(context, 'تعذر رفع الصورة: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final row = {
      'kind': _kind,
      'title': _title.text.trim(),
      'image_url': _img,
      'target': _target.text.trim(),
      'sort_idx': int.tryParse(_sort.text.trim()) ?? 0,
      'active': _active,
    };
    try {
      if (widget.row == null) {
        await supa.from('room_mini').insert(row);
      } else {
        await supa.from('room_mini').update(row).eq('id', widget.row!['id']);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, 'تعذر الحفظ: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final needsTarget = _kind == 'game' || _kind == 'url';
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.row == null ? 'عنصر جديد' : 'تعديل العنصر', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          Row(children: [
            GestureDetector(
              onTap: _busy ? null : _pick,
              child: Container(
                width: 80,
                height: 80,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: const Color(0xFFF1F3FA), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFD9DEF0))),
                child: _img.startsWith('http') ? Image(image: CachedNetworkImageProvider(_img), fit: BoxFit.cover) : const Center(child: Icon(Icons.add_photo_alternate_outlined)),
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(child: Text('صورة مربعة اختيارية. بدونها تظهر أيقونة جاهزة حسب النوع.', style: TextStyle(fontSize: 12.5, color: Colors.black54))),
            if (_img.isNotEmpty) IconButton(onPressed: () => setState(() => _img = ''), icon: const Icon(Icons.delete_outline_rounded)),
          ]),
          const SizedBox(height: 12),
          const Text('عند النقر يفتح', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          Wrap(spacing: 6, children: [
            for (final e in _miniKinds.entries) ChoiceChip(label: Text(e.value), selected: _kind == e.key, onSelected: (_) => setState(() => _kind = e.key)),
          ]),
          const SizedBox(height: 8),
          TextField(controller: _title, maxLength: 12, decoration: const InputDecoration(labelText: 'عنوان تحت المربع (اختياري)', floatingLabelBehavior: FloatingLabelBehavior.always)),
          if (needsTarget)
            TextField(controller: _target, decoration: InputDecoration(labelText: _kind == 'game' ? 'اسم اللعبة: guess أو farm' : 'الرابط (https://…)', floatingLabelBehavior: FloatingLabelBehavior.always)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: TextField(controller: _sort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الترتيب', floatingLabelBehavior: FloatingLabelBehavior.always))),
            const SizedBox(width: 12),
            const Text('فعّال'),
            Switch(value: _active, onChanged: (v) => setState(() => _active = v)),
          ]),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : _save, child: const Text('حفظ'))),
        ]),
      ),
    );
  }
}

/// ================= لوحة المدير: روليت الحظ =================

class LuckyAdminTab extends StatefulWidget {
  const LuckyAdminTab({super.key});
  @override
  State<LuckyAdminTab> createState() => _LuckyAdminTabState();
}

class _LuckyAdminTabState extends State<LuckyAdminTab> {
  Map<String, dynamic> _cfg = {'enabled': true, 'free_tries': 3, 'max_ads': 10};
  List<Map<String, dynamic>> _pr = [];
  final _maxAds = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _maxAds.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final c = await supa.from('lucky_cfg').select().eq('id', 1).single();
      final p = await supa.from('lucky_prizes').select().order('id');
      if (!mounted) return;
      setState(() {
        _cfg = Map<String, dynamic>.from(c);
        _maxAds.text = '${_cfg['max_ads']}';
        _pr = List<Map<String, dynamic>>.from(p);
      });
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _saveCfg({bool? enabled}) async {
    try {
      await supa.from('lucky_cfg').update({
        'enabled': enabled ?? _cfg['enabled'],
        'max_ads': (int.tryParse(_maxAds.text.trim()) ?? 10).clamp(0, 50),
      }).eq('id', 1);
      if (mounted) toast(context, 'تم الحفظ');
      _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _editPrize(String stage, Map<String, dynamic>? row) async {
    final amount = TextEditingController(text: '${row?['amount'] ?? ''}');
    final weight = TextEditingController(text: '${row?['weight'] ?? 10}');
    String kind = row?['kind'] as String? ?? (stage == 'gems' ? 'gems' : 'coins');
    bool active = row?['active'] as bool? ?? true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(row == null ? 'جائزة جديدة' : 'تعديل الجائزة'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if (stage == 'ad')
              Wrap(spacing: 6, children: [
                ChoiceChip(label: const Text('عملات'), selected: kind == 'coins', onSelected: (_) => set(() => kind = 'coins')),
                ChoiceChip(label: const Text('ماسات'), selected: kind == 'gems', onSelected: (_) => set(() => kind = 'gems')),
              ]),
            TextField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الكمية')),
            TextField(controller: weight, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الوزن (كلما زاد زادت فرصتها)')),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('فعّالة'), value: active, onChanged: (v) => set(() => active = v)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    final a = int.tryParse(amount.text.trim()) ?? 0;
    final w = num.tryParse(weight.text.trim()) ?? 0;
    amount.dispose();
    weight.dispose();
    if (ok != true) return;
    if (a < 1 || w <= 0) {
      if (mounted) toast(context, 'أدخل كمية ووزناً صحيحين');
      return;
    }
    try {
      final r = {'stage': stage, 'kind': kind, 'amount': a, 'weight': w, 'active': active};
      if (row == null) {
        await supa.from('lucky_prizes').insert(r);
      } else {
        await supa.from('lucky_prizes').update(r).eq('id', row['id']);
      }
      _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Widget _section(String stage, String title, String hint) {
    final rows = _pr.where((p) => p['stage'] == stage).toList();
    final total = rows.where((p) => p['active'] == true).fold<num>(0, (s, p) => s + (p['weight'] as num));
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15))),
            IconButton(onPressed: () => _editPrize(stage, null), icon: const Icon(Icons.add_circle_outline_rounded)),
          ]),
          Text(hint, style: const TextStyle(fontSize: 12, color: Colors.black54)),
          for (final p in rows)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              onTap: () => _editPrize(stage, p),
              leading: Text(p['kind'] == 'coins' ? '🪙' : '💎', style: const TextStyle(fontSize: 22)),
              title: Text('${p['amount']} ${p['kind'] == 'coins' ? 'عملة' : 'ماسة'}${p['active'] == true ? '' : ' (متوقفة)'}', style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(p['active'] == true && total > 0 ? 'الفرصة ≈ ${((p['weight'] as num) / total * 100).toStringAsFixed(1)}%' : 'لا تظهر'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                onPressed: () async {
                  await supa.from('lucky_prizes').delete().eq('id', p['id']);
                  _load();
                },
              ),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.all(14), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تفعيل الروليت', style: TextStyle(fontWeight: FontWeight.w800)),
              value: _cfg['enabled'] == true,
              onChanged: (v) => _saveCfg(enabled: v),
            ),
            Row(children: [
              Expanded(child: TextField(controller: _maxAds, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أقصى مشاهدات إعلانات يومياً (بعد المحاولات الثلاث)'))),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => _saveCfg(), child: const Text('حفظ')),
            ]),
          ]),
        ),
      ),
      _section('coins', 'المحاولتان 1 و 3: عملات', 'تُسحب منها الجائزة في المحاولة الأولى والثالثة'),
      _section('gems', 'المحاولة 2: ماسات', 'تُسحب منها الجائزة في المحاولة الثانية'),
      _section('ad', 'محاولات الإعلانات', 'بعد المحاولات الثلاث، كل لفة تحتاج مشاهدة إعلان. اجعلها صغيرة.'),
    ]);
  }
}
