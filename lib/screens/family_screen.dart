import '../flavor.dart';
import 'package:flutter/material.dart';

import '../honor.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/family_badges.dart';
import '../shop_screen.dart' show ShopScreen, fetchWallet;
import 'chat_screen.dart';
import 'family_affairs.dart' show AgentsScreen;
import 'family_room_sheet.dart';
import 'family_rules_screen.dart';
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
  if (s.contains('family full')) return 'العائلة ممتلئة حسب سعة مستواها';
  if (s.contains('cooldown')) return 'لا يمكنك الانضمام أو الإنشاء قبل انتهاء فترة التهدئة بعد مغادرتك';
  if (s.contains('deputies full')) return 'وصلت لأقصى عدد من النواب في مستوى العائلة';
  if (s.contains('family suspended')) return 'العائلة موقوفة من الإدارة';
  if (s.contains('user not found')) return 'لا يوجد مستخدم بهذا الرقم';
  if (s.contains('too many invites')) return 'وصلت للحد الأقصى من الدعوات المعلّقة';
  if (s.contains('no invite')) return 'الدعوة غير موجودة';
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
  List<Map<String, dynamic>> _invites = [];
  int _cost = 500;

  @override
  void initState() {
    super.initState();
    _search();
    _loadBoard();
    _loadInvites();
    _loadCost();
  }

  Future<void> _loadCost() async {
    try {
      final r = Map<String, dynamic>.from(await supa.rpc('family_rules') as Map);
      if (mounted) setState(() => _cost = (r['create_cost'] as num).toInt());
    } catch (_) {}
  }

  Future<void> _loadInvites() async {
    try {
      final r = await supa.rpc('my_family_invites') as List;
      if (mounted) setState(() => _invites = r.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (_) {}
  }

  Future<void> _answer(String fid, bool ok) async {
    try {
      await supa.rpc('respond_family_invite', params: {'p_family': fid, 'p_accept': ok});
      if (ok) {
        if (mounted) toast(context, 'انضممت إلى العائلة 🎉');
        widget.onChanged();
        return;
      }
    } catch (e) {
      if (mounted) toast(context, _famErr(e));
    }
    _loadInvites();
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
    // 1) القواعد
    final agree = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF1F1A33),
        insetPadding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              GestureDetector(onTap: () => Navigator.pop(ctx, false), child: const Icon(Icons.close_rounded, color: Colors.white70)),
              const Expanded(child: Text('القواعد', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17))),
              const SizedBox(width: 24),
            ]),
            const SizedBox(height: 14),
            Text('1. يلزم $_cost ماسة لإنشاء العائلة، وتُخصم عند الإنشاء.', style: const TextStyle(color: Color(0xFFE6E3F5), height: 1.8, fontSize: 13.5, fontWeight: FontWeight.w600)),
            const Text('2. غرفتك الحالية تتحول إلى غرفة متقدمة فيها مجمّع أفراد العائلة، مع زر الانضمام ومايك العشيق ونشر الحشد.', style: TextStyle(color: Color(0xFFE6E3F5), height: 1.8, fontSize: 13.5, fontWeight: FontWeight.w600)),
            const Text('3. كل عضو ينضم للعائلة تصله أخبارها في محادثة «العائلة».', style: TextStyle(color: Color(0xFFE6E3F5), height: 1.8, fontSize: 13.5, fontWeight: FontWeight.w600)),
            const Text('4. بعد الإنشاء اجمع أكبر عدد من الأعضاء في أقرب وقت لرفع مستوى عائلتك.', style: TextStyle(color: Color(0xFFE6E3F5), height: 1.8, fontSize: 13.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 18),
            SizedBox(
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B5CF6), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('نعم، أنا متأكد', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              ),
            ),
          ]),
        ),
      ),
    );
    if (agree != true || !mounted) return;

    // 2) الرصيد: إن لم يكفِ نفتح نافذة الشحن
    int gems = 0;
    try {
      gems = (await fetchWallet()).gems;
    } catch (_) {}
    if (!mounted) return;
    if (gems < _cost) {
      await _chargeSheet(gems);
      return;
    }

    // 3) الاسم والنبذة فقط (بلا رموز تعبيرية)
    final name = TextEditingController(), about = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إنشاء العائلة', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, maxLength: 24, decoration: const InputDecoration(labelText: 'اسم العائلة')),
            TextField(controller: about, maxLength: 160, maxLines: 2, decoration: const InputDecoration(labelText: 'نبذة (اختياري)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('إنشاء ($_cost ماسة)')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('create_family', params: {'p_name': name.text.trim(), 'p_about': about.text.trim(), 'p_emblem': _emblems.first});
      if (mounted) toast(context, 'تم إنشاء العائلة 🎉');
      widget.onChanged();
    } catch (e) {
      if (mounted) toast(context, _famErr(e));
    }
  }

  Future<void> _chargeSheet(int gems) {
    Widget method(String title, String sub, IconData icon, VoidCallback? onTap) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(color: const Color(0xFFF6F5FB), borderRadius: BorderRadius.circular(14)),
          child: ListTile(
            enabled: onTap != null,
            onTap: onTap,
            leading: Icon(icon, color: onTap != null ? const Color(0xFF6D4AE0) : Colors.grey),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            subtitle: Text(sub, style: const TextStyle(fontSize: 11.5)),
            trailing: onTap != null ? const Icon(Icons.chevron_left_rounded) : null,
          ),
        );
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Center(child: Text('شحن', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17))),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFDECEF), borderRadius: BorderRadius.circular(12)),
            child: const Row(children: [
              Icon(Icons.account_balance_wallet_rounded, color: Color(0xFFE0436B), size: 20),
              SizedBox(width: 8),
              Expanded(child: Text('رصيد غير كاف. الرجاء إعادة الشحن أولاً.', style: TextStyle(color: Color(0xFFE0436B), fontWeight: FontWeight.w800, fontSize: 13))),
            ]),
          ),
          const SizedBox(height: 8),
          Text('ماساتي: $gems  ·  المطلوب: $_cost', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF6B7280), fontSize: 12.5)),
          const SizedBox(height: 12),
          const Text('طرق الشحن', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
          const SizedBox(height: 8),
          if (!kPlay) method('تحويل رصيد (آسياسيل / أثير)', 'اطلب باقة ماسات ويُضاف الرصيد بعد التأكيد', Icons.swap_horiz_rounded, () {
            Navigator.pop(ctx);
            Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopScreen()));
          }),
          if (!kPlay) method('وكالة الماسات', 'اشحن عند وكيل معتمد داخل التطبيق', Icons.support_agent_rounded, () {
            Navigator.pop(ctx);
            Navigator.push(context, MaterialPageRoute(builder: (_) => const AgentsScreen()));
          }),
          method('Google Play', 'قريباً', Icons.shop_rounded, null),
        ]),
      ),
    );
  }

  Widget _row(Map<String, dynamic> f, {int? rank, bool board = false}) => ListTile(
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => FamilyPage(familyId: f['id'] as String, onChanged: widget.onChanged)));
          _search();
        },
        leading: Row(mainAxisSize: MainAxisSize.min, children: [
          if (rank != null) SizedBox(width: 24, child: Text('$rank', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF6B7280)))),
          if (f['tier'] != null)
            SizedBox(width: 46, child: FamilyLevelBadge(tier: f['tier'] as String, sub: f['sub'] as String, size: 46, animate: false))
          else
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(14)),
              child: Text('${f['emblem']}', style: const TextStyle(fontSize: 24)),
            ),
        ]),
        title: Row(children: [
          Text('${f['emblem']}  ', style: const TextStyle(fontSize: 15)),
          Flexible(child: Text('${f['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))),
        ]),
        subtitle: Text('${f['level_name'] ?? ''} · ${f['members']} عضو', style: const TextStyle(fontSize: 12)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.bolt_rounded, size: 16, color: Color(0xFFB45309)),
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
          actions: [
            IconButton(
              tooltip: 'قواعد ونظام العائلات',
              icon: const Icon(Icons.help_outline_rounded),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilyRulesScreen())),
            ),
          ],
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
                          : ListView(padding: const EdgeInsets.only(bottom: 90), children: [
                              for (final i in _invites)
                                Container(
                                  margin: const EdgeInsets.fromLTRB(12, 6, 12, 2),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(color: const Color(0xFFFFF7ED), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFFDBA74))),
                                  child: Row(children: [
                                    FamilyLevelBadge(tier: i['tier'] as String, sub: i['sub'] as String, size: 44, animate: false),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text('دعوة من «${i['name']}»', style: const TextStyle(fontWeight: FontWeight.w900)),
                                        Text('${i['level_name']} · ${i['members']}/${i['max_members']}', style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                                      ]),
                                    ),
                                    IconButton(onPressed: () => _answer(i['family_id'] as String, false), icon: const Icon(Icons.close_rounded, color: Colors.red)),
                                    IconButton(onPressed: () => _answer(i['family_id'] as String, true), icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A))),
                                  ]),
                                ),
                              for (final f in _list!) _row(f),
                            ]),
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
                      ? const Center(child: Text('لا توجد نقاط للعائلات في هذه الفترة', style: TextStyle(color: Color(0xFF6B7280))))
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
  Map<int, String> _lvNames = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (_lvNames.isEmpty) {
        try {
          final l = await supa.from('family_levels').select('rank_idx, name_ar') as List;
          _lvNames = {for (final e in l) (e['rank_idx'] as num).toInt(): e['name_ar'] as String};
        } catch (_) {}
      }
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
              title: Text(role == 'admin' ? 'إزالة من النواب' : 'تعيين نائب للرئيس'),
              onTap: () {
                Navigator.pop(ctx);
                _run(() => supa.rpc('set_family_role', params: {'p_user': id, 'p_role': role == 'admin' ? 'member' : 'admin'}));
              },
            ),
          if (id != myId && myRole == 'owner')
            ListTile(
              leading: const Icon(Icons.swap_horiz_rounded),
              title: const Text('نقل رئاسة العائلة إليه'),
              onTap: () async {
                Navigator.pop(ctx);
                if (await _confirm('نقل رئاسة العائلة إلى ${m['name']}؟ ستصبح نائباً للرئيس.')) {
                  await _run(() => supa.rpc('transfer_family_owner', params: {'p_user': id}), ok: 'انتقلت الرئاسة');
                }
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

  String _lvName(dynamic idx) => _lvNames[(idx as num?)?.toInt()] ?? '';

  String _fmtDate(dynamic v) {
    try {
      final d = DateTime.parse('$v').toLocal();
      return '${d.day}/${d.month}';
    } catch (_) {
      return '';
    }
  }

  Future<void> _invite() async {
    final numC = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('دعوة مستخدم', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        content: TextField(
          controller: numC,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'رقم المستخدم (ID)', hintText: 'مثال: 184197'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إرسال الدعوة')),
        ],
      ),
    );
    final n = int.tryParse(numC.text.trim());
    if (ok != true) return;
    if (n == null) {
      toast(context, 'أدخل رقماً صحيحاً');
      return;
    }
    await _run(() => supa.rpc('invite_to_family', params: {'p_num': n}), ok: 'أُرسلت الدعوة');
  }

  Widget _levelCard(Map<String, dynamic> f) {
    final tier = f['tier'] as String, sub = f['sub'] as String;
    final cur = (f['thr_cur'] as num).toInt();
    final nxt = (f['thr_next'] as num?)?.toInt();
    final rp = (f['rank_points'] as num).toInt();
    final prog = nxt == null ? 1.0 : ((rp - cur) / (nxt - cur)).clamp(0.0, 1.0).toDouble();
    final left = nxt == null ? 0 : (nxt - rp).clamp(0, 1 << 50);
    final keep = (f['weekly_keep'] as num).toInt();
    final wk = (f['week_points'] as num).toInt();
    final col = famTierColor(tier);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [col.withValues(alpha: 0.20), const Color(0xFFFFFFFF), col.withValues(alpha: 0.10)], begin: Alignment.topRight, end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: col.withValues(alpha: 0.55), width: 1.4),
      ),
      child: Column(children: [
        Row(children: [
          FamilyLevelBadge(tier: tier, sub: sub, size: 120, glow: f['glow'] == true),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${f['emblem']} ${f['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19)),
              const SizedBox(height: 2),
              Text('${f['level_name']}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: Color.lerp(col, Colors.black, 0.35))),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(nxt == null ? 'أعلى مستوى' : '${f['next_name']}', style: const TextStyle(fontSize: 11.5, color: Color(0xFF6B7280), fontWeight: FontWeight.w700)),
                Text(nxt == null ? fmtNum(rp) : '${fmtNum(rp)} / ${fmtNum(nxt)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 4),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: prog),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(value: v, minHeight: 10, backgroundColor: const Color(0xFFE5E7EB), valueColor: AlwaysStoppedAnimation(col)),
                ),
              ),
              const SizedBox(height: 4),
              Text(nxt == null ? 'وصلتم إلى أعلى مستوى 🏆' : 'المتبقي للترقية: ${fmtNum(left)} نقطة',
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF4B5563), fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
        if ('${f['about']}'.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text('${f['about']}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF4B5563), height: 1.4))),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(14)),
          child: keep == 0
              ? const Text('لا يوجد حد أسبوعي للمحافظة على هذا المستوى', style: TextStyle(fontSize: 12, color: Color(0xFF4B5563), fontWeight: FontWeight.w700))
              : Column(children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('الحد الأسبوعي للمحافظة', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                    Text('${fmtNum(wk)} / ${fmtNum(keep)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: wk >= keep ? const Color(0xFF16A34A) : const Color(0xFFDC2626))),
                  ]),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(value: (wk / keep).clamp(0.0, 1.0).toDouble(), minHeight: 6, backgroundColor: const Color(0xFFE5E7EB), valueColor: AlwaysStoppedAnimation(wk >= keep ? const Color(0xFF16A34A) : const Color(0xFFF59E0B))),
                  ),
                  const SizedBox(height: 4),
                  Align(alignment: AlignmentDirectional.centerStart, child: Text('يُحتسب حتى ${_fmtDate(f['week_end'])}', style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)))),
                ]),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _stat('الأعضاء', '${f['member_count']}/${f['max_members']}'),
          _stat('النواب', '${f['deputy_count']}/${f['max_deputies']}'),
          _stat('إجمالي النقاط', fmtNum((f['total_points'] as num?) ?? 0)),
        ]),
      ]),
    );
  }

  Widget _memberBadge(String label, Color c) => Container(
        margin: const EdgeInsetsDirectional.only(start: 4),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8), border: Border.all(color: c.withValues(alpha: 0.5))),
        child: Text(label, style: TextStyle(color: c, fontSize: 10, fontWeight: FontWeight.w800)),
      );

  String _evText(Map<String, dynamic> e) {
    final d = Map<String, dynamic>.from((e['detail'] ?? {}) as Map);
    switch (e['kind']) {
      case 'promote':
        return 'ارتقت العائلة من ${_lvName(d['from'])} إلى ${_lvName(d['to'])} 🎉';
      case 'demote':
        return 'انخفضت العائلة من ${_lvName(d['from'])} إلى ${_lvName(d['to'])} (لم تبلغ الحد الأسبوعي)';
      case 'created':
        return 'تأسيس العائلة';
      case 'owner_transfer':
        return 'انتقلت الرئاسة إلى ${e['user_name'] ?? 'عضو'}';
    }
    return '${e['kind']}';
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
    final events = List<Map<String, dynamic>>.from((f['events'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
    final staff = myRole == 'owner' || myRole == 'admin';
    final byPts = [...members]..sort((a, b) => ((b['total_pts'] as num?) ?? 0).compareTo((a['total_pts'] as num?) ?? 0));
    final stars = {for (final m in byPts.take(3)) if (((m['total_pts'] as num?) ?? 0) > 0) m['id'] as String};
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final suspended = f['suspended'] == true;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('${f['name']}', style: const TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          IconButton(
            tooltip: 'قواعد ونظام العائلات',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilyRulesScreen())),
            icon: const Icon(Icons.help_outline_rounded),
          ),
          if (staff) IconButton(tooltip: 'تعديل', onPressed: _edit, icon: const Icon(Icons.edit_rounded)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 30), children: [
          if (suspended)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(12)),
              child: Text('هذه العائلة موقوفة من الإدارة${'${f['suspended_reason'] ?? ''}'.isNotEmpty ? ': ${f['suspended_reason']}' : ''}',
                  style: const TextStyle(color: Color(0xFFB91C1C), fontWeight: FontWeight.w800)),
            ),
          _levelCard(f),
          const SizedBox(height: 12),
          if (myRole == null && f['invited'] == true)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A), padding: const EdgeInsets.symmetric(vertical: 13)),
                onPressed: _busy
                    ? null
                    : () async {
                        await _run(() => supa.rpc('respond_family_invite', params: {'p_family': widget.familyId, 'p_accept': true}), ok: 'انضممت إلى العائلة 🎉', refreshParent: true);
                      },
                child: const Text('قبول الدعوة والانضمام', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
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
                onPressed: _busy || suspended ? null : _openRoom,
                icon: const Icon(Icons.mic_rounded),
                label: const Text('غرفة العائلة', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: OutlinedButton.icon(
              onPressed: () => showFamilyRoomSheet(context, widget.familyId),
              icon: const Icon(Icons.workspace_premium_rounded),
              label: const Text('الغرفة المتقدمة ومستوى النشاط', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
          Builder(builder: (_) {
            final owner = members.where((m) => m['role'] == 'owner').toList();
            if (owner.isEmpty || owner.first['id'] == myId) return const SizedBox.shrink();
            final o = owner.first;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => ChatScreen(peerId: o['id'] as String, peerName: '${o['name']}', peerAvatar: o['avatar_url'] as String?))),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('اتصل برئيس العائلة', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            );
          }),
          if (staff)
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _requests,
                  icon: const Icon(Icons.how_to_reg_rounded),
                  label: const Text('طلبات الانضمام', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy || suspended ? null : _invite,
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: const Text('دعوة عضو', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
          if (myRole != null)
            TextButton(
              onPressed: _busy
                  ? null
                  : () async {
                      if (!await _confirm(myRole == 'owner' && members.length == 1 ? 'ستُحذف العائلة لأنك العضو الوحيد. متأكد؟' : 'مغادرة العائلة؟ ستُسحب منك شارتها وتنتظر فترة التهدئة قبل الانضمام لأخرى.')) return;
                      await _run(() => supa.rpc('leave_family'), ok: 'غادرت العائلة', refreshParent: true);
                      if (mounted && _f?['my_role'] == null) Navigator.pop(context);
                    },
              child: const Text('مغادرة العائلة', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w800)),
            ),
          const SizedBox(height: 8),
          Text('الأعضاء (${members.length})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          const SizedBox(height: 6),
          for (final m in members)
            Builder(builder: (_) {
              DateTime? joined;
              try {
                joined = DateTime.parse('${m['joined_at']}');
              } catch (_) {}
              final star = stars.contains(m['id']);
              final active = ((m['week_pts'] as num?) ?? 0) > 0;
              final isNew = joined != null && joined.isAfter(weekAgo);
              return ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () => myRole == null
                    ? Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: m['id'] as String)))
                    : _memberMenu(m, myRole),
                leading: rowAvatar(m, '${m['name']}', 44),
                title: Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 2, children: [
                  Text('${m['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (m['role'] != 'member') _memberBadge(m['role'] == 'owner' ? 'رئيس العائلة' : 'نائب الرئيس', m['role'] == 'owner' ? const Color(0xFFD97706) : const Color(0xFF2563EB)),
                  if (star) _memberBadge('عضو مميز', const Color(0xFF9333EA)),
                  if (active && !star) _memberBadge('عضو نشط', const Color(0xFF16A34A)),
                  if (isNew) _memberBadge('عضو جديد', const Color(0xFF0891B2)),
                ]),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FamilyMemberStrip(tier: f['tier'] as String, sub: f['sub'] as String, familyName: '${f['name']}', height: 26),
                  ),
                ),
                trailing: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.bolt_rounded, size: 14, color: Color(0xFFB45309)),
                    Text(fmtNum((m['total_pts'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFB45309), fontSize: 13)),
                  ]),
                  Text('+${fmtNum((m['week_pts'] as num?) ?? 0)} أسبوعياً', style: const TextStyle(fontSize: 10, color: Color(0xFF6B7280))),
                ]),
              );
            }),
          if (events.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('سجل الترقيات والإنجازات', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            const SizedBox(height: 6),
            for (final e in events)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(e['kind'] == 'promote' ? Icons.trending_up_rounded : e['kind'] == 'demote' ? Icons.trending_down_rounded : Icons.flag_rounded,
                    color: e['kind'] == 'promote' ? const Color(0xFF16A34A) : e['kind'] == 'demote' ? const Color(0xFFDC2626) : const Color(0xFF6B7280)),
                title: Text(_evText(e), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                trailing: Text(_fmtDate(e['at']), style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
              ),
          ],
        ]),
      ),
    );
  }

  Widget _stat(String l, String v) => Column(children: [
        Text(v, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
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
