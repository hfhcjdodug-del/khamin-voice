import 'package:flutter/material.dart';

import '../honor.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/activity_badge.dart';
import '../widgets/family_badges.dart';
import 'vip_tools.dart';

String _err(Object e) {
  final s = '$e';
  if (s.contains('points must')) return 'نقاط المستوى يجب أن تكون أكبر من السابق وأقل من التالي';
  if (s.contains('first level')) return 'المستوى الأول يجب أن تكون نقاطه 0';
  if (s.contains('cannot kick owner')) return 'لا يمكن طرد الرئيس';
  return friendlyError(e);
}

Future<String?> _askLine(BuildContext c, String title, {String hint = '', bool number = false, String initial = ''}) async {
  final t = TextEditingController(text: initial);
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
      content: TextField(controller: t, keyboardType: number ? const TextInputType.numberWithOptions(signed: true) : null, decoration: InputDecoration(hintText: hint)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('تأكيد')),
      ],
    ),
  );
  return ok == true ? t.text.trim() : null;
}

Future<bool> _sure(BuildContext c, String msg) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        content: Text(msg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('نعم')),
        ],
      ),
    ) ==
    true;

/// تبويب إدارة العائلات: العائلات، المستويات والمتطلبات، سجل العمليات، الإعدادات.
class FamilyAdminTab extends StatefulWidget {
  const FamilyAdminTab({super.key});
  @override
  State<FamilyAdminTab> createState() => _FamilyAdminTabState();
}

class _FamilyAdminTabState extends State<FamilyAdminTab> {
  int _seg = 0;
  final _q = TextEditingController();
  List<Map<String, dynamic>>? _fams, _levels, _events;
  Map<String, dynamic> _settings = {};

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  List<Map<String, dynamic>> _ml(dynamic r) => (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  Future<void> _loadAll() async {
    _loadActs();
    try {
      final f = await supa.rpc('admin_families', params: {'p_q': _q.text.trim()});
      final r = Map<String, dynamic>.from(await supa.rpc('family_rules') as Map);
      final e = await supa.rpc('admin_family_events', params: {'p_limit': 150});
      if (!mounted) return;
      setState(() {
        _fams = _ml(f);
        _levels = _ml(r['levels']);
        _settings = r;
        _events = _ml(e);
      });
    } catch (e) {
      if (mounted) toast(context, _err(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Row(children: [
          for (final e in const [(0, 'العائلات'), (1, 'المستويات'), (2, 'السجل'), (3, 'الإعدادات')])
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _seg = e.$1),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: _seg == e.$1 ? C.pink : const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(16)),
                  child: Text(e.$2, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: _seg == e.$1 ? Colors.white : const Color(0xFF374151))),
                ),
              ),
            ),
        ]),
      ),
      Expanded(
        child: _fams == null
            ? const Center(child: CircularProgressIndicator(color: C.pink))
            : RefreshIndicator(onRefresh: _loadAll, child: [_families, _levelsView, _log, _settingsView][_seg]()),
      ),
    ]);
  }

  Widget _families() => ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 30), children: [
        TextField(
          controller: _q,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _loadAll(),
          decoration: InputDecoration(hintText: 'ابحث باسم العائلة', prefixIcon: const Icon(Icons.search_rounded), isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
        ),
        const SizedBox(height: 6),
        Text('عدد العائلات: ${_fams!.length}', style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12)),
        for (final f in _fams!)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: ListTile(
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => _FamilyAdminDetail(familyId: f['id'] as String, levels: _levels ?? [])));
                _loadAll();
              },
              leading: FamilyLevelBadge(tier: f['tier'] as String, sub: f['sub'] as String, size: 46, animate: false),
              title: Text('${f['emblem']} ${f['name']}${f['suspended'] == true ? '  (موقوفة)' : ''}', style: TextStyle(fontWeight: FontWeight.w800, color: f['suspended'] == true ? Colors.red : null)),
              subtitle: Text('${f['level_name']} · ${f['members']}/${f['max_members']} عضو · الرئيس: ${f['owner_name'] ?? '-'}\nنقاط: ${fmtNum(f['total_points'] as num)} · هذا الأسبوع: ${fmtNum(f['week_points'] as num)}/${fmtNum(f['weekly_keep'] as num)}',
                  style: const TextStyle(fontSize: 11.5, height: 1.5)),
              isThreeLine: true,
            ),
          ),
      ]);

  List<Map<String, dynamic>>? _acts;

  Future<void> _loadActs() async {
    try {
      final r = await supa.from('family_activity_levels').select().order('lvl');
      if (mounted) setState(() => _acts = List<Map<String, dynamic>>.from((r as List).map((e) => Map<String, dynamic>.from(e as Map))));
    } catch (_) {}
  }

  Future<void> _editAct(Map<String, dynamic> a) async {
    final pts = TextEditingController(text: '${a['points_required']}');
    final cap = TextEditingController(text: '${a['guest_cap']}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('مستوى نشاط ${a['lvl']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: pts, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'النقاط المطلوبة (النقطة = 1000 ماسة)')),
          TextField(controller: cap, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعة أعضاء الغرفة (الضيوف)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('admin_update_activity_level', params: {'p_lvl': a['lvl'], 'p_points': int.parse(pts.text.trim()), 'p_cap': int.parse(cap.text.trim())});
      if (mounted) toast(context, 'تم الحفظ');
      _loadActs();
    } catch (e) {
      if (mounted) toast(context, _err(e));
    }
  }

  Future<void> _editLevel(Map<String, dynamic> l) async {
    final pts = TextEditingController(text: '${l['points_required']}');
    final wk = TextEditingController(text: '${l['weekly_keep']}');
    final mem = TextEditingController(text: '${l['max_members']}');
    final dep = TextEditingController(text: '${l['max_deputies']}');
    var glow = l['glow'] == true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('${l['name_ar']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: pts, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'النقاط المطلوبة للوصول')),
              TextField(controller: wk, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الحد الأسبوعي للمحافظة (0 = بلا حد)')),
              TextField(controller: mem, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أقصى عدد أعضاء')),
              TextField(controller: dep, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أقصى عدد نواب')),
              SwitchListTile(contentPadding: EdgeInsets.zero, value: glow, onChanged: (v) => setS(() => glow = v), title: const Text('توهّج الشارات')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('admin_update_level', params: {
        'p_rank': l['rank_idx'],
        'p_points': int.parse(pts.text.trim()),
        'p_weekly': int.parse(wk.text.trim()),
        'p_members': int.parse(mem.text.trim()),
        'p_deputies': int.parse(dep.text.trim()),
        'p_glow': glow,
      });
      if (mounted) toast(context, 'تم الحفظ');
      _loadAll();
    } catch (e) {
      if (mounted) toast(context, _err(e));
    }
  }

  Widget _levelsView() => ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 30), children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Text('عدّل متطلبات كل مستوى؛ تنعكس فوراً على صفحة القواعد وعلى الترقيات.', style: TextStyle(color: Color(0xFF6B7280), fontSize: 12)),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 4, bottom: 2),
          child: Text('مستويات نشاط الغرفة المتقدمة (1000 ماسة = نقطة)', style: TextStyle(fontWeight: FontWeight.w900)),
        ),
        for (final a in _acts ?? <Map<String, dynamic>>[])
          Card(
            margin: const EdgeInsets.only(top: 6),
            child: ListTile(
              onTap: () => _editAct(a),
              leading: ActivityLevelBadge(lvl: a['lvl'] as int, size: 40),
              title: Text('مستوى نشاط ${a['lvl']}', style: const TextStyle(fontWeight: FontWeight.w900)),
              subtitle: Text('نقاط: ${fmtNum(a['points_required'] as num)} · سعة الضيوف: ${fmtNum(a['guest_cap'] as num)}', style: const TextStyle(fontSize: 11.5)),
              trailing: const Icon(Icons.edit_rounded, size: 18),
            ),
          ),
        const Padding(
          padding: EdgeInsets.only(top: 14, bottom: 2),
          child: Text('مستويات الشحن (الرتب)', style: TextStyle(fontWeight: FontWeight.w900)),
        ),
        for (final l in _levels ?? <Map<String, dynamic>>[])
          Card(
            margin: const EdgeInsets.only(top: 6),
            child: ListTile(
              onTap: () => _editLevel(l),
              leading: FamilyLevelBadge(tier: l['tier'] as String, sub: l['sub'] as String, size: 44, animate: false),
              title: Text('${l['name_ar']}', style: const TextStyle(fontWeight: FontWeight.w900)),
              subtitle: Text('نقاط: ${fmtNum(l['points_required'] as num)} · أسبوعي: ${fmtNum(l['weekly_keep'] as num)}\nأعضاء: ${l['max_members']} · نواب: ${l['max_deputies']}${l['glow'] == true ? ' · توهّج' : ''}',
                  style: const TextStyle(fontSize: 11.5, height: 1.5)),
              trailing: const Icon(Icons.edit_rounded, size: 18),
            ),
          ),
      ]);

  String _kindAr(String k) =>
      const {
        'promote': 'ترقية',
        'demote': 'تخفيض',
        'created': 'إنشاء عائلة',
        'join': 'انضمام',
        'leave': 'مغادرة',
        'kick': 'طرد',
        'role': 'تغيير منصب',
        'owner_transfer': 'نقل رئاسة',
        'admin_rank': 'تعديل رتبة (إدارة)',
        'admin_points': 'تعديل نقاط (إدارة)',
        'suspend': 'إيقاف',
        'unsuspend': 'رفع إيقاف',
      }[k] ??
      k;

  Widget _log() => ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 30), children: [
        if ((_events ?? []).isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('لا توجد عمليات بعد', style: TextStyle(color: Color(0xFF6B7280))))),
        for (final e in _events ?? <Map<String, dynamic>>[])
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('${e['family'] ?? '-'} · ${_kindAr('${e['kind']}')}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            subtitle: Text([
              if (e['user_name'] != null) 'العضو: ${e['user_name']}',
              if (e['actor_name'] != null) 'بواسطة: ${e['actor_name']}',
              if ((e['detail'] as Map).isNotEmpty) '${e['detail']}',
            ].join(' · '), style: const TextStyle(fontSize: 11)),
            trailing: Text('${e['at']}'.substring(0, 16).replaceFirst('T', '\n'), style: const TextStyle(fontSize: 10, color: Color(0xFF6B7280))),
          ),
      ]);

  Future<void> _setSetting(String key, String label, dynamic cur) async {
    final v = await _askLine(context, label, number: true, initial: '$cur');
    final n = int.tryParse(v ?? '');
    if (n == null) return;
    try {
      await supa.rpc('admin_set_family_setting', params: {'p_key': key, 'p_value': n});
      if (mounted) toast(context, 'تم الحفظ');
      _loadAll();
    } catch (e) {
      if (mounted) toast(context, _err(e));
    }
  }

  Widget _settingsView() => ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 30), children: [
        Card(
          child: ListTile(
            title: const Text('تكلفة إنشاء عائلة (جواهر)', style: TextStyle(fontWeight: FontWeight.w800)),
            trailing: Text('${_settings['create_cost']}', style: const TextStyle(fontWeight: FontWeight.w900)),
            onTap: () => _setSetting('fam_create_cost', 'تكلفة الإنشاء بالجواهر', _settings['create_cost']),
          ),
        ),
        Card(
          child: ListTile(
            title: const Text('نسبة نقاط الشحن %', style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: const Text('نقاط العائلة = جواهر الشحن المعتمد × النسبة'),
            trailing: Text('${_settings['topup_pct']}%', style: const TextStyle(fontWeight: FontWeight.w900)),
            onTap: () => _setSetting('fam_topup_pct', 'النسبة المئوية لنقاط الشحن', _settings['topup_pct']),
          ),
        ),
        Card(
          child: ListTile(
            title: const Text('فترة التهدئة بعد المغادرة (ساعات)', style: TextStyle(fontWeight: FontWeight.w800)),
            trailing: Text('${_settings['cooldown_hours']}', style: const TextStyle(fontWeight: FontWeight.w900)),
            onTap: () => _setSetting('fam_cooldown_hours', 'فترة التهدئة بالساعات', _settings['cooldown_hours']),
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('نقاط الهدايا ثابتة: كل جوهرة تُصرف في إهداء = نقطة. شارات المستويات والتصاميم ثابتة داخل التطبيق ومرتبطة بكل مستوى ورتبة.',
              style: TextStyle(color: Color(0xFF6B7280), fontSize: 12, height: 1.5)),
        ),
      ]);
}

class _FamilyAdminDetail extends StatefulWidget {
  final String familyId;
  final List<Map<String, dynamic>> levels;
  const _FamilyAdminDetail({required this.familyId, required this.levels});
  @override
  State<_FamilyAdminDetail> createState() => _FamilyAdminDetailState();
}

class _FamilyAdminDetailState extends State<_FamilyAdminDetail> {
  Map<String, dynamic>? _d;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('admin_family_detail', params: {'p_family': widget.familyId});
      if (!mounted) return;
      if (r == null) {
        Navigator.pop(context);
        return;
      }
      setState(() => _d = Map<String, dynamic>.from(r as Map));
    } catch (e) {
      if (mounted) toast(context, _err(e));
    }
  }

  Future<void> _do(Future<dynamic> Function() f, {String ok = 'تم', bool pop = false}) async {
    try {
      await f();
      if (!mounted) return;
      toast(context, ok);
      if (pop) {
        Navigator.pop(context);
      } else {
        await _load();
      }
    } catch (e) {
      if (mounted) toast(context, _err(e));
    }
  }

  Future<void> _setRank() async {
    var pick = (_d!['rank_idx'] as num).toInt();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('تغيير رتبة العائلة', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
          content: DropdownButton<int>(
            isExpanded: true,
            value: pick,
            items: [for (final l in widget.levels) DropdownMenuItem(value: (l['rank_idx'] as num).toInt(), child: Text('${l['name_ar']}'))],
            onChanged: (v) => setS(() => pick = v ?? pick),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تطبيق')),
          ],
        ),
      ),
    );
    if (ok == true) await _do(() => supa.rpc('admin_family_set_rank', params: {'p_family': widget.familyId, 'p_rank': pick}));
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator(color: C.pink)));
    final members = (d['members'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final log = (d['log'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final ev = (d['all_events'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final susp = d['suspended'] == true;
    return Scaffold(
      appBar: AppBar(title: Text('${d['emblem']} ${d['name']}', style: const TextStyle(fontWeight: FontWeight.w900))),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 30), children: [
        Row(children: [
          FamilyLevelBadge(tier: d['tier'] as String, sub: d['sub'] as String, size: 90, glow: d['glow'] == true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${d['level_name']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
              Text('إجمالي النقاط: ${fmtNum(d['total_points'] as num)}'),
              Text('نقاط المستوى: ${fmtNum(d['rank_points'] as num)}'),
              Text('هذا الأسبوع: ${fmtNum(d['week_points'] as num)} / ${fmtNum(d['weekly_keep'] as num)}'),
              Text('الأعضاء: ${d['member_count']}/${d['max_members']}'),
              if (susp) Text('موقوفة: ${d['suspended_reason'] ?? ''}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w800)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: _setRank, icon: const Icon(Icons.military_tech_rounded), label: const Text('تغيير الرتبة')),
          OutlinedButton.icon(
            onPressed: () async {
              final v = await _askLine(context, 'تعديل النقاط (موجب أو سالب)', number: true, hint: 'مثال: 500 أو -500');
              final n = int.tryParse(v ?? '');
              if (n == null) return;
              if (!mounted) return;
              final why = await _askLine(context, 'السبب (يُسجَّل)') ?? '';
              await _do(() => supa.rpc('admin_family_adjust_points', params: {'p_family': widget.familyId, 'p_delta': n, 'p_reason': why}));
            },
            icon: const Icon(Icons.exposure_rounded),
            label: const Text('تعديل النقاط'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              String why = '';
              if (!susp) {
                final r = await _askLine(context, 'سبب الإيقاف');
                if (r == null) return;
                why = r;
              }
              await _do(() => supa.rpc('admin_family_suspend', params: {'p_family': widget.familyId, 'p_on': !susp, 'p_reason': why}), ok: susp ? 'رُفع الإيقاف' : 'أُوقفت العائلة');
            },
            icon: Icon(susp ? Icons.play_circle_rounded : Icons.block_rounded),
            label: Text(susp ? 'رفع الإيقاف' : 'إيقاف العائلة'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () async {
              if (await _sure(context, 'حذف العائلة نهائياً مع سجلها؟')) {
                await _do(() => supa.rpc('admin_family_delete', params: {'p_family': widget.familyId}), ok: 'حُذفت العائلة', pop: true);
              }
            },
            icon: const Icon(Icons.delete_forever_rounded),
            label: const Text('حذف'),
          ),
        ]),
        const SizedBox(height: 14),
        const Text('الأعضاء', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        for (final m in members)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: rowAvatar(m, '${m['name']}', 36),
            title: Text('${m['name']} ${m['role'] == 'owner' ? '(الرئيس)' : m['role'] == 'admin' ? '(نائب)' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('إجمالي: ${fmtNum(m['total_pts'] as num)} · أسبوعي: ${fmtNum(m['week_pts'] as num)}', style: const TextStyle(fontSize: 11)),
            trailing: m['role'] == 'owner'
                ? null
                : IconButton(
                    icon: const Icon(Icons.person_remove_rounded, color: Colors.red),
                    onPressed: () async {
                      if (await _sure(context, 'طرد ${m['name']} من العائلة؟')) {
                        await _do(() => supa.rpc('admin_family_kick', params: {'p_family': widget.familyId, 'p_user': m['id']}), ok: 'تم الطرد');
                      }
                    },
                  ),
          ),
        const SizedBox(height: 10),
        const Text('آخر المساهمات والنقاط', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        for (final l in log)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('${l['user_name'] ?? 'الإدارة'} · ${l['source'] == 'gift' ? 'إهداء' : l['source'] == 'topup' ? 'شحن' : l['source'] == 'topup_refund' ? 'استرداد شحن' : 'إدارة'}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            trailing: Text('${(l['points'] as num) > 0 ? '+' : ''}${fmtNum(l['points'] as num)}',
                style: TextStyle(fontWeight: FontWeight.w900, color: (l['points'] as num) >= 0 ? const Color(0xFF16A34A) : Colors.red)),
            subtitle: Text('${l['at']}'.substring(0, 16).replaceFirst('T', ' '), style: const TextStyle(fontSize: 10.5)),
          ),
        const SizedBox(height: 10),
        const Text('سجل العمليات', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        for (final e in ev)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('${e['kind']}${e['user_name'] != null ? ' · ${e['user_name']}' : ''}${e['actor_name'] != null ? ' · بواسطة ${e['actor_name']}' : ''}', style: const TextStyle(fontSize: 12.5)),
            subtitle: Text('${e['at']}'.substring(0, 16).replaceFirst('T', ' ') + ((e['detail'] as Map).isEmpty ? '' : '  ${e['detail']}'), style: const TextStyle(fontSize: 10.5)),
          ),
      ]),
    );
  }
}
