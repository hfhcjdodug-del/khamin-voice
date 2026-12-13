import 'package:flutter/material.dart';

import '../honor.dart';
import '../main.dart';
import '../theme.dart';
import 'profile_screen.dart';
import 'rooms_tab.dart' show openRoom;
import 'vip_tools.dart';

const _emblems = ['🛡️', '👑', '🦅', '🦁', '🐺', '🔥', '⭐', '🌙', '💎', '⚔️', '🌹', '🚀'];

String _famErr(Object e) {
  final s = '$e';
  if (s.contains('not enough gems')) return 'رصيدك من الجواهر لا يكفي';
  if (s.contains('name taken')) return 'اسم العائلة مستخدم، اختر اسماً آخر';
  if (s.contains('already in family')) return 'أنت في عائلة بالفعل';
  if (s.contains('bad name')) return 'اسم العائلة من 2 إلى 24 حرفاً';
  if (s.contains('too many requests')) return 'وصلت للحد الأقصى من طلبات الانضمام (5)';
  if (s.contains('family full')) return 'العائلة ممتلئة (50 عضواً)';
  if (s.contains('owner must transfer')) return 'أنت المالك: انقل الإدارة أو أخرج الأعضاء أولاً';
  if (s.contains('forbidden')) return 'لا تملك الصلاحية';
  return friendlyError(e);
}

/// العائلات: إن كنت في عائلة تُفتح صفحتها، وإلا شاشة الاستعراض والإنشاء.
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});
  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  String? _mine;
  bool _loading = true, _err = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _err = false;
    });
    try {
      final r = await supa.rpc('my_family');
      if (!mounted) return;
      setState(() {
        _mine = r as String?;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _err = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return Scaffold(appBar: AppBar(title: const Text('العائلة')), body: const Center(child: CircularProgressIndicator(color: C.pink)));
    if (_err) {
      return Scaffold(appBar: AppBar(title: const Text('العائلة')), body: Center(child: TextButton(onPressed: _load, child: const Text('تعذّر التحميل، أعد المحاولة'))));
    }
    if (_mine != null) return FamilyPage(familyId: _mine!, onChanged: _load);
    return _BrowseFamilies(onChanged: _load);
  }
}

class _BrowseFamilies extends StatefulWidget {
  final VoidCallback onChanged;
  const _BrowseFamilies({required this.onChanged});
  @override
  State<_BrowseFamilies> createState() => _BrowseFamiliesState();
}

class _BrowseFamiliesState extends State<_BrowseFamilies> {
  List<Map<String, dynamic>>? _list;
  List<Map<String, dynamic>>? _board;
  String _period = 'week';
  final _q = TextEditingController();
  bool _err = false;

  @override
  void initState() {
    super.initState();
    _search();
    _loadBoard();
  }

  Future<void> _search() async {
    try {
      final r = await supa.rpc('list_families', params: {'p_q': _q.text.trim()}) as List;
      if (mounted) setState(() => _list = r.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (_) {
      if (mounted) setState(() => _err = true);
    }
  }

  Future<void> _loadBoard() async {
    try {
      final r = await supa.rpc('family_leaderboard', params: {'p_period': _period}) as List;
      if (mounted) setState(() => _board = r.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (_) {}
  }

  Future<void> _create() async {
    final name = TextEditingController(), about = TextEditingController();
    var emblem = _emblems.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('إنشاء عائلة (500 جوهرة)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, maxLength: 24, decoration: const InputDecoration(labelText: 'اسم العائلة')),
              TextField(controller: about, maxLength: 160, maxLines: 2, decoration: const InputDecoration(labelText: 'نبذة (اختياري)')),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in _emblems)
                  GestureDetector(
                    onTap: () => setS(() => emblem = e),
                    child: Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: emblem == e ? const Color(0xFFFEF3C7) : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: emblem == e ? const Color(0xFFF59E0B) : Colors.transparent, width: 2),
                      ),
                      child: Text(e, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
              ]),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إنشاء')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('create_family', params: {'p_name': name.text.trim(), 'p_about': about.text.trim(), 'p_emblem': emblem});
      if (mounted) toast(context, 'تم إنشاء العائلة 🎉');
      widget.onChanged();
    } catch (e) {
      if (mounted) toast(context, _famErr(e));
    }
  }

  Widget _row(Map<String, dynamic> f, {int? rank, bool board = false}) => ListTile(
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => FamilyPage(familyId: f['id'] as String, onChanged: widget.onChanged)));
          _search();
        },
        leading: Row(mainAxisSize: MainAxisSize.min, children: [
          if (rank != null) SizedBox(width: 24, child: Text('$rank', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF6B7280)))),
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(14)),
            child: Text('${f['emblem']}', style: const TextStyle(fontSize: 24)),
          ),
        ]),
        title: Text('${f['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('${f['members']} عضو', style: const TextStyle(fontSize: 12)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          const Text('💎', style: TextStyle(fontSize: 13)),
          const SizedBox(width: 3),
          Text(fmtNum((f['total'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFB45309))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: const Text('العائلات', style: TextStyle(fontWeight: FontWeight.w900)),
          bottom: const TabBar(tabs: [Tab(text: 'استعراض'), Tab(text: 'التصنيف')]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: C.pink,
          onPressed: _create,
          icon: const Icon(Icons.add_rounded, color: Colors.white),
          label: const Text('إنشاء عائلة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        ),
        body: TabBarView(children: [
          Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: TextField(
                controller: _q,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  hintText: 'ابحث عن عائلة',
                  prefixIcon: const Icon(Icons.search_rounded),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  isDense: true,
                ),
              ),
            ),
            Expanded(
              child: _err
                  ? Center(child: TextButton(onPressed: _search, child: const Text('تعذّر التحميل، أعد المحاولة')))
                  : _list == null
                      ? const Center(child: CircularProgressIndicator(color: C.pink))
                      : _list!.isEmpty
                          ? const Center(child: Text('لا توجد عائلات بعد، كن أول من ينشئ واحدة', style: TextStyle(color: Color(0xFF6B7280))))
                          : ListView(padding: const EdgeInsets.only(bottom: 90), children: [for (final f in _list!) _row(f)]),
            ),
          ]),
          Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: Row(children: [
                for (final p in const [['day', 'اليوم'], ['week', 'الأسبوع'], ['month', 'الشهر'], ['all', 'الكل']])
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _period = p[0];
                          _board = null;
                        });
                        _loadBoard();
                      },
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: _period == p[0] ? C.pink : const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(18)),
                        child: Text(p[1], style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: _period == p[0] ? Colors.white : const Color(0xFF374151))),
                      ),
                    ),
                  ),
              ]),
            ),
            Expanded(
              child: _board == null
                  ? const Center(child: CircularProgressIndicator(color: C.pink))
                  : _board!.isEmpty
                      ? const Center(child: Text('لا توجد إهداءات من العائلات في هذه الفترة', style: TextStyle(color: Color(0xFF6B7280))))
                      : ListView(padding: const EdgeInsets.only(bottom: 90), children: [for (var i = 0; i < _board!.length; i++) _row(_board![i], rank: i + 1)]),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// صفحة عائلة: الأعضاء، الطلبات، الانضمام والمغادرة والإدارة.
class FamilyPage extends StatefulWidget {
  final String familyId;
  final VoidCallback? onChanged;
  const FamilyPage({super.key, required this.familyId, this.onChanged});
  @override
  State<FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends State<FamilyPage> {
  Map<String, dynamic>? _f;
  bool _err = false, _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('family_overview', params: {'p_family': widget.familyId});
      if (!mounted) return;
      if (r == null) {
        Navigator.pop(context);
        return;
      }
      setState(() => _f = Map<String, dynamic>.from(r as Map));
    } catch (_) {
      if (mounted) setState(() => _err = true);
    }
  }

  Future<void> _run(Future<dynamic> Function() f, {String? ok, bool refreshParent = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await f();
      if (ok != null && mounted) toast(context, ok);
      await _load();
      if (refreshParent) widget.onChanged?.call();
    } catch (e) {
      if (mounted) toast(context, _famErr(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<bool> _confirm(String msg) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(msg),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لا')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('نعم')),
          ],
        ),
      ) ==
      true;

  Future<void> _openRoom() async {
    setState(() => _busy = true);
    try {
      final r = await supa.rpc('open_family_room');
      final room = Map<String, dynamic>.from(r as Map);
      if (!mounted) return;
      await openRoom(context, room);
    } catch (e) {
      if (mounted) toast(context, '$e'.contains('room not created yet') ? 'لم ينشئ المالك أو المشرف غرفة العائلة بعد' : _famErr(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _requests() async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (ctx) => _RequestsSheet(familyId: widget.familyId, onDone: _load),
    );
  }

  Future<void> _edit() async {
    final about = TextEditingController(text: '${_f!['about']}');
    var emblem = '${_f!['emblem']}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('تعديل العائلة', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: about, maxLength: 160, maxLines: 2, decoration: const InputDecoration(labelText: 'النبذة')),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in _emblems)
                  GestureDetector(
                    onTap: () => setS(() => emblem = e),
                    child: Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: emblem == e ? const Color(0xFFFEF3C7) : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: emblem == e ? const Color(0xFFF59E0B) : Colors.transparent, width: 2),
                      ),
                      child: Text(e, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
              ]),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await _run(() => supa.rpc('update_family', params: {'p_about': about.text.trim(), 'p_emblem': emblem}), ok: 'تم الحفظ');
    }
  }

  void _memberMenu(Map<String, dynamic> m, String myRole) {
    final id = m['id'] as String;
    final role = m['role'] as String;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.person_rounded),
            title: const Text('الملف الشخصي'),
            onTap: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: id)));
            },
          ),
          if (id != myId && myRole == 'owner' && role != 'owner')
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_rounded),
              title: Text(role == 'admin' ? 'إزالة من المشرفين' : 'ترقية لمشرف'),
              onTap: () {
                Navigator.pop(ctx);
                _run(() => supa.rpc('set_family_role', params: {'p_user': id, 'p_role': role == 'admin' ? 'member' : 'admin'}));
              },
            ),
          if (id != myId && ((myRole == 'owner' && role != 'owner') || (myRole == 'admin' && role == 'member')))
            ListTile(
              leading: const Icon(Icons.person_remove_rounded, color: Colors.red),
              title: const Text('طرد من العائلة', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(ctx);
                if (await _confirm('طرد ${m['name']} من العائلة؟')) {
                  await _run(() => supa.rpc('kick_family_member', params: {'p_user': id}), ok: 'تم الطرد');
                }
              },
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = _f;
    if (f == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('العائلة')),
        body: Center(child: _err ? TextButton(onPressed: () { setState(() => _err = false); _load(); }, child: const Text('تعذّر التحميل، أعد المحاولة')) : const CircularProgressIndicator(color: C.pink)),
      );
    }
    final myRole = f['my_role'] as String?;
    final members = List<Map<String, dynamic>>.from((f['members'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
    final staff = myRole == 'owner' || myRole == 'admin';
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('${f['name']}', style: const TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          if (staff) IconButton(tooltip: 'تعديل', onPressed: _edit, icon: const Icon(Icons.edit_rounded)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 30), children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFFEF3C7), Color(0xFFFFE4E6)], begin: Alignment.topRight, end: Alignment.bottomLeft),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(children: [
              Text('${f['emblem']}', style: const TextStyle(fontSize: 54)),
              const SizedBox(height: 6),
              Text('${f['name']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
              if ('${f['about']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${f['about']}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF4B5563), height: 1.4))),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _stat('الأعضاء', '${members.length}/50'),
                _stat('إهداءات العائلة 💎', fmtNum((f['total'] as num?) ?? 0)),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          if (myRole == null)
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: f['requested'] == true ? Colors.grey : C.pink, padding: const EdgeInsets.symmetric(vertical: 13)),
              onPressed: _busy
                  ? null
                  : () => _run(
                      () => supa.rpc(f['requested'] == true ? 'cancel_family_request' : 'request_join_family', params: {'p_family': widget.familyId}),
                      ok: f['requested'] == true ? 'أُلغي الطلب' : 'أُرسل طلب الانضمام'),
              child: Text(f['requested'] == true ? 'إلغاء طلب الانضمام' : 'طلب الانضمام', style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
          if (myRole != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0A2A66), padding: const EdgeInsets.symmetric(vertical: 13)),
                onPressed: _busy ? null : _openRoom,
                icon: const Icon(Icons.mic_rounded),
                label: const Text('غرفة العائلة', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          if (staff)
            OutlinedButton.icon(
              onPressed: _requests,
              icon: const Icon(Icons.how_to_reg_rounded),
              label: const Text('طلبات الانضمام', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          if (myRole != null)
            TextButton(
              onPressed: _busy
                  ? null
                  : () async {
                      if (!await _confirm(myRole == 'owner' && members.length == 1 ? 'ستُحذف العائلة لأنك العضو الوحيد. متأكد؟' : 'مغادرة العائلة؟')) return;
                      await _run(() => supa.rpc('leave_family'), ok: 'غادرت العائلة', refreshParent: true);
                      if (mounted && _f?['my_role'] == null) Navigator.pop(context);
                    },
              child: const Text('مغادرة العائلة', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w800)),
            ),
          const SizedBox(height: 8),
          const Text('الأعضاء', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          const SizedBox(height: 6),
          for (final m in members)
            ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: () => myRole == null
                  ? Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: m['id'] as String)))
                  : _memberMenu(m, myRole),
              leading: rowAvatar(m, '${m['name']}', 44),
              title: Row(children: [
                Flexible(child: Text('${m['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                const SizedBox(width: 6),
                if (m['role'] != 'member')
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: m['role'] == 'owner' ? const Color(0xFFF59E0B) : const Color(0xFF2563EB), borderRadius: BorderRadius.circular(8)),
                    child: Text(m['role'] == 'owner' ? 'المالك' : 'مشرف', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                  ),
              ]),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                const Text('💎', style: TextStyle(fontSize: 12)),
                const SizedBox(width: 3),
                Text(fmtNum((m['sent'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFB45309), fontSize: 13)),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _stat(String l, String v) => Column(children: [
        Text(v, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
        const SizedBox(height: 2),
        Text(l, style: const TextStyle(fontSize: 11.5, color: Color(0xFF6B7280))),
      ]);
}

class _RequestsSheet extends StatefulWidget {
  final String familyId;
  final VoidCallback onDone;
  const _RequestsSheet({required this.familyId, required this.onDone});
  @override
  State<_RequestsSheet> createState() => _RequestsSheetState();
}

class _RequestsSheetState extends State<_RequestsSheet> {
  List<Map<String, dynamic>>? _rows;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('family_requests_list', params: {'p_family': widget.familyId}) as List;
      if (mounted) setState(() => _rows = r.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (e) {
      if (mounted) {
        toast(context, _famErr(e));
        Navigator.pop(context);
      }
    }
  }

  Future<void> _handle(String id, bool accept) async {
    try {
      await supa.rpc('handle_family_request', params: {'p_family': widget.familyId, 'p_user': id, 'p_accept': accept});
      widget.onDone();
    } catch (e) {
      if (mounted) toast(context, _famErr(e));
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: _rows == null
            ? const SizedBox(height: 160, child: Center(child: CircularProgressIndicator(color: C.pink)))
            : _rows!.isEmpty
                ? const SizedBox(height: 160, child: Center(child: Text('لا توجد طلبات', style: TextStyle(color: Color(0xFF6B7280)))))
                : ListView(shrinkWrap: true, children: [
                    for (final r in _rows!)
                      ListTile(
                        leading: rowAvatar(r, '${r['name']}', 42),
                        title: Text('${r['name']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(onPressed: () => _handle(r['id'] as String, false), icon: const Icon(Icons.close_rounded, color: Colors.red)),
                          IconButton(onPressed: () => _handle(r['id'] as String, true), icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A))),
                        ]),
                      ),
                  ]),
      ),
    );
  }
}
