import 'package:cached_network_image/cached_network_image.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../honor.dart' show fmtNum;
import '../main.dart';
import '../theme.dart';

const _gold = Color(0xFFFFD36B);

/// فعالية «نجمة الأسبوع»: ترتيب المستلمين لهدايا الفعالية خلال الأسبوع.
class StarScreen extends StatefulWidget {
  const StarScreen({super.key});
  @override
  State<StarScreen> createState() => _StarScreenState();
}

class _StarScreenState extends State<StarScreen> {
  Map<String, dynamic>? _d;
  String? _err;
  int _tab = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _load();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _d != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('star_view');
      if (mounted) setState(() => _d = Map<String, dynamic>.from(r as Map));
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  List<Map<String, dynamic>> _l(String k) => ((_d?[k] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  Widget _cd(int v, String l) => Column(children: [
        Container(
          width: 60,
          height: 62,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3A2A8C), Color(0xFF1E1558)]),
            border: Border.all(color: _gold.withValues(alpha: 0.6), width: 1.5),
          ),
          child: Text(v.toString().padLeft(2, '0'), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Color(0xFFFFE08A))),
        ),
        const SizedBox(height: 4),
        Text(l, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFC9C3F2))),
      ]);

  Widget _seg(int i, String t) => Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _tab = i),
          child: Container(
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: _tab == i
                  ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD36B), Color(0xFFF2A02E)])
                  : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A38B8), Color(0xFF2B1F7A)]),
              border: Border.all(color: _gold.withValues(alpha: 0.55), width: 1.2),
            ),
            child: Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _tab == i ? const Color(0xFF4A2A00) : Colors.white)),
          ),
        ),
      );

  Widget _person(Map<String, dynamic> m, {double size = 40}) => Avatar(name: '${m['name'] ?? ''}', url: m['avatar_url'] as String?, size: size);

  Widget _row(Map<String, dynamic> m) {
    final rank = (m['rank'] as num).toInt();
    final medal = rank == 1 ? const Color(0xFFFFC53D) : rank == 2 ? const Color(0xFFC9D1E6) : rank == 3 ? const Color(0xFFE0956A) : const Color(0x33FFFFFF);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x1FFFFFFF))),
      child: Row(children: [
        Container(width: 32, height: 32, alignment: Alignment.center, decoration: BoxDecoration(color: medal, shape: BoxShape.circle), child: Text('$rank', style: TextStyle(fontWeight: FontWeight.w900, color: rank <= 3 ? const Color(0xFF3A2400) : Colors.white))),
        const SizedBox(width: 10),
        _person(m),
        const SizedBox(width: 10),
        Expanded(child: Text('${m['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
        Text(fmtNum(m['pts'] as num), style: const TextStyle(color: _gold, fontWeight: FontWeight.w900)),
      ]),
    );
  }

  Widget _body() {
    final d = _d!;
    final top = _l('top');
    if (_tab == 1) {
      final pr = _l('prizes').where((e) => '${e['label'] ?? ''}'.isNotEmpty || ((e['gems'] as num?) ?? 0) > 0).toList();
      return Column(children: [
        const Align(alignment: AlignmentDirectional.centerStart, child: Text('جوائز هذا الأسبوع', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900))),
        const SizedBox(height: 10),
        if (pr.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('لم تُحدَّد الجوائز بعد', style: TextStyle(color: Color(0xFFC9C3F2)))),
        for (final p in pr)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x1FFFFFFF))),
            child: Row(children: [
              Container(width: 44, height: 44, alignment: Alignment.center, decoration: const BoxDecoration(shape: BoxShape.circle, color: _gold), child: Text('${p['rank']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF3A2400)))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('المركز ${p['rank']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  if ((p['label'] as String).isNotEmpty) Text('${p['label']}', style: const TextStyle(color: Color(0xFFC9C3F2), fontSize: 12.5)),
                ]),
              ),
              if ((p['gems'] as num) > 0) Text('${fmtNum(p['gems'] as num)} 💎', style: const TextStyle(color: _gold, fontWeight: FontWeight.w900)),
            ]),
          ),
      ]);
    }
    if (_tab == 2) {
      final hall = _l('hall');
      return Column(children: [
        const Align(alignment: AlignmentDirectional.centerStart, child: Text('قاعة المشاهير', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900))),
        const SizedBox(height: 10),
        if (hall.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('لا يوجد فائزون بعد. سيظهر هنا نجم كل أسبوع منتهٍ.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFC9C3F2)))),
        for (final h in hall)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0x12FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x1FFFFFFF))),
            child: Row(children: [
              _person(h),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${h['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  Text('أسبوع ${h['week']}', style: const TextStyle(color: Color(0xFFC9C3F2), fontSize: 11.5)),
                ]),
              ),
              Text(fmtNum(h['pts'] as num), style: const TextStyle(color: _gold, fontWeight: FontWeight.w900)),
            ]),
          ),
      ]);
    }
    return Column(children: [
      if (top.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('لا نقاط بعد هذا الأسبوع. أرسل هدايا الفعالية لتبدأ المنافسة.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFC9C3F2)))),
      for (final m in top) _row(m),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    Duration left = Duration.zero;
    if (d != null) {
      left = (DateTime.tryParse('${d['ends_at']}') ?? DateTime.now()).difference(DateTime.now());
      if (left.isNegative) left = Duration.zero;
    }
    final gifts = d == null ? <Map<String, dynamic>>[] : _l('gifts');
    final me = d?['me'] as Map?;
    return Scaffold(
      backgroundColor: const Color(0xFF140E45),
      body: Stack(children: [
        Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -0.9), radius: 1.3, colors: [const Color(0xFF5B3FD0), const Color(0xFF140E45)])))),
        SafeArea(
          child: d == null
              ? Center(child: _err != null ? Text(_err!, style: const TextStyle(color: Colors.white)) : const CircularProgressIndicator())
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
                    child: Row(children: [
                      IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_forward_rounded, color: Colors.white)),
                      Expanded(child: Text('${d['title']}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _gold))),
                      const SizedBox(width: 48),
                    ]),
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 100), children: [
                        if (d['active'] != true)
                          const Padding(padding: EdgeInsets.all(24), child: Text('الفعالية غير مفعّلة حالياً', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFC9C3F2)))),
                        const Text('ينتهي الأسبوع خلال', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFC9C3F2), fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          _cd(left.inDays, 'يوم'),
                          const SizedBox(width: 8),
                          _cd(left.inHours % 24, 'ساعة'),
                          const SizedBox(width: 8),
                          _cd(left.inMinutes % 60, 'دقيقة'),
                          const SizedBox(width: 8),
                          _cd(left.inSeconds % 60, 'ثانية'),
                        ]),
                        const SizedBox(height: 16),
                        if (gifts.isNotEmpty) ...[
                          const Text('هدايا الفعالية (النقاط من استلامها)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 104,
                            child: ListView(scrollDirection: Axis.horizontal, children: [
                              for (final g in gifts)
                                Container(
                                  width: 82,
                                  margin: const EdgeInsetsDirectional.only(end: 8),
                                  child: Column(children: [
                                    Container(
                                      width: 70,
                                      height: 70,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: const Color(0x1FFFFFFF), border: Border.all(color: _gold.withValues(alpha: 0.5))),
                                      child: (g['image_url'] as String?) != null && (g['image_url'] as String).isNotEmpty
                                          ? Padding(padding: const EdgeInsets.all(8), child: Image(image: CachedNetworkImageProvider(g['image_url'] as String), fit: BoxFit.contain, errorBuilder: (_, __, ___) => Text('${g['emoji'] ?? '🎁'}', style: const TextStyle(fontSize: 30))))
                                          : Text('${g['emoji'] ?? '🎁'}', style: const TextStyle(fontSize: 30)),
                                    ),
                                    const SizedBox(height: 4),
                                    Text('${g['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
                                  ]),
                                ),
                            ]),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Row(children: [_seg(0, 'تصنيف النجوم'), const SizedBox(width: 8), _seg(1, 'المكافآت'), const SizedBox(width: 8), _seg(2, 'قاعة المشاهير')]),
                        const SizedBox(height: 14),
                        _body(),
                      ]),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    decoration: const BoxDecoration(color: Color(0xFF1E1558), border: Border(top: BorderSide(color: Color(0x40FFD36B)))),
                    child: Row(children: [
                      const Text('ترتيبك', style: TextStyle(color: Color(0xFFC9C3F2), fontWeight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      Text(me == null ? '—' : '#${me['rank']}', style: const TextStyle(color: _gold, fontWeight: FontWeight.w900, fontSize: 20)),
                      const Spacer(),
                      Text(me == null ? 'لا نقاط بعد' : '${fmtNum(me['pts'] as num)} نقطة', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ]),
        ),
      ]),
    );
  }
}

/// إعدادات الفعالية للمدير: التفعيل، العنوان، هدايا الفعالية، الجوائز.
class StarAdminTab extends StatefulWidget {
  const StarAdminTab({super.key});
  @override
  State<StarAdminTab> createState() => _StarAdminTabState();
}

class _StarAdminTabState extends State<StarAdminTab> {
  final _title = TextEditingController();
  bool _active = false;
  Set<String> _sel = {};
  List<Map<String, dynamic>> _gifts = [];
  final _labels = List.generate(10, (_) => TextEditingController());
  final _gems = List.generate(10, (_) => TextEditingController(text: '0'));
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await supa.from('star_cfg').select().eq('id', 1).single();
      final g = await supa.from('gifts').select('id,name,emoji,price').eq('active', true).order('price');
      final p = await supa.from('star_prizes').select().order('rank');
      if (!mounted) return;
      setState(() {
        _title.text = '${c['title']}';
        _active = c['active'] == true;
        _sel = {for (final x in (c['gift_ids'] as List? ?? [])) '$x'};
        _gifts = List<Map<String, dynamic>>.from(g);
        for (final r in p) {
          final i = (r['rank'] as int) - 1;
          _labels[i].text = '${r['label']}';
          _gems[i].text = '${r['gems']}';
        }
        _busy = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, friendlyError(e));
      }
    }
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await supa.from('star_cfg').update({'title': _title.text.trim().isEmpty ? 'نجمة الأسبوع' : _title.text.trim(), 'active': _active, 'gift_ids': _sel.toList()}).eq('id', 1);
      for (var i = 0; i < 10; i++) {
        await supa.from('star_prizes').update({'label': _labels[i].text.trim(), 'gems': int.tryParse(_gems[i].text.trim()) ?? 0}).eq('rank', i + 1);
      }
      if (mounted) toast(context, 'تم الحفظ');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_busy && _gifts.isEmpty) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.all(14), children: [
      SwitchListTile(value: _active, onChanged: (v) => setState(() => _active = v), title: const Text('تفعيل فعالية نجمة الأسبوع'), subtitle: const Text('تُحسب النقاط من لحظة التفعيل. الأسبوع يبدأ السبت 00:00 بتوقيت بغداد')),
      TextField(controller: _title, decoration: const InputDecoration(labelText: 'عنوان الفعالية', floatingLabelBehavior: FloatingLabelBehavior.always)),
      const SizedBox(height: 14),
      const Text('هدايا الفعالية (النقاط = ماسات الهدايا المستلمة)', style: TextStyle(fontWeight: FontWeight.w800)),
      Wrap(spacing: 6, children: [
        for (final g in _gifts)
          FilterChip(
            label: Text('${g['emoji'] ?? ''} ${g['name']} · ${g['price']}'),
            selected: _sel.contains('${g['id']}'),
            onSelected: (v) => setState(() => v ? _sel.add('${g['id']}') : _sel.remove('${g['id']}')),
          ),
      ]),
      const SizedBox(height: 14),
      const Text('الجوائز (الماسات تُمنح تلقائياً عند انتهاء الأسبوع، والوصف يظهر للمستخدمين)', style: TextStyle(fontWeight: FontWeight.w800)),
      for (var i = 0; i < 10; i++)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            SizedBox(width: 26, child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w900))),
            Expanded(flex: 3, child: TextField(controller: _labels[i], decoration: const InputDecoration(hintText: 'وصف الجائزة (مثال: إطار حصري)'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _gems[i], keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'ماسات'))),
          ]),
        ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy ? null : _save, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)), child: const Text('حفظ')),
    ]);
  }
}
