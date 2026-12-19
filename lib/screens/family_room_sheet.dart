import 'package:flutter/material.dart';

import '../honor.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/activity_badge.dart';
import '../widgets/family_badges.dart';
import 'family_screen.dart';
import 'profile_screen.dart';
import 'vip_tools.dart';

Future<void> showFamilyRoomSheet(BuildContext context, String familyId) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.86,
        child: _FamilyRoomSheet(familyId: familyId),
      ),
    );

class _FamilyRoomSheet extends StatefulWidget {
  final String familyId;
  const _FamilyRoomSheet({required this.familyId});
  @override
  State<_FamilyRoomSheet> createState() => _FamilyRoomSheetState();
}

class _FamilyRoomSheetState extends State<_FamilyRoomSheet> with SingleTickerProviderStateMixin {
  late final TabController _tc = TabController(length: 3, vsync: this);
  Map<String, dynamic>? _info;
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _contrib = [];
  String _period = 'week';
  bool _busy = false;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _list(dynamic r) => ((r as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  Future<void> _load() async {
    try {
      final r = await supa.rpc('family_room_info', params: {'p_family': widget.familyId});
      final m = await supa.rpc('family_room_members', params: {'p_family': widget.familyId});
      final c = await supa.rpc('family_room_contrib', params: {'p_family': widget.familyId, 'p_period': _period});
      if (!mounted) return;
      setState(() {
        _info = r == null ? null : Map<String, dynamic>.from(r as Map);
        _members = _list(m);
        _contrib = _list(c);
        _err = _info == null ? 'العائلة غير موجودة' : null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = 'تعذر التحميل');
    }
  }

  Future<void> _loadContrib() async {
    final c = await supa.rpc('family_room_contrib', params: {'p_family': widget.familyId, 'p_period': _period});
    if (mounted) setState(() => _contrib = _list(c));
  }

  Future<void> _toggleGuest(bool join) async {
    setState(() => _busy = true);
    try {
      await supa.rpc(join ? 'join_family_room' : 'leave_family_room', params: {'p_family': widget.familyId});
      await _load();
      if (mounted) toast(context, join ? 'انضممت إلى الغرفة كضيف' : 'غادرت قائمة الغرفة');
    } catch (e) {
      final s = '$e';
      if (mounted) {
        toast(context, s.contains('room full') ? 'الغرفة ممتلئة حسب مستوى نشاطها' : s.contains('suspended') ? 'العائلة موقوفة' : s.contains('already member') ? 'أنت عضو في العائلة' : 'تعذر التنفيذ');
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  void _help() {
    final i = _info!;
    final act = Map<String, dynamic>.from(i['act'] as Map);
    final today = Map<String, dynamic>.from(i['today'] as Map);
    final lv = _list(i['levels']);
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Dialog(
          backgroundColor: Colors.white,
          child: DefaultTabController(
            length: 2,
            child: SizedBox(
              height: 460,
              child: Column(children: [
                const TabBar(tabs: [Tab(text: 'المهمة اليوم'), Tab(text: 'شرح المستوى')]),
                Expanded(
                  child: TabBarView(children: [
                    ListView(padding: const EdgeInsets.all(16), children: [
                      Text('كل 1000 ماسة تُنفق على الهدايا داخل غرفة العائلة (من أي شخص حتى الضيوف) أو ينفقها أعضاء العائلة في أي غرفة = نقطة نشاط واحدة. مستوى النشاط لا ينزل أبداً.',
                          style: const TextStyle(height: 1.7)),
                      const SizedBox(height: 14),
                      _kv('ماسات الغرفة اليوم', fmtNum(today['room_gems'] as num)),
                      _kv('ماساتي اليوم', fmtNum(today['my_gems'] as num)),
                      _kv('إجمالي ماسات النشاط', fmtNum(act['gems'] as num)),
                    ]),
                    ListView(padding: const EdgeInsets.all(12), children: [
                      for (final l in lv)
                        ListTile(
                          dense: true,
                          leading: ActivityLevelBadge(lvl: l['lvl'] as int, size: 36),
                          title: Text('المستوى ${l['lvl']}'),
                          subtitle: Text('${fmtNum(l['points_required'] as num)} نقطة · حتى ${fmtNum(l['guest_cap'] as num)} شخص'),
                          selected: l['lvl'] == act['lvl'],
                        ),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [Expanded(child: Text(k)), Text(v, style: const TextStyle(fontWeight: FontWeight.w800))]),
      );

  @override
  Widget build(BuildContext context) {
    final i = _info;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(children: [
        const SizedBox(height: 8),
        Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(2))),
        TabBar(controller: _tc, tabs: const [Tab(text: 'معلومات الغرفة'), Tab(text: 'أعضاء الغرفة'), Tab(text: 'المساهمة')]),
        Expanded(
          child: i == null
              ? Center(child: _err == null ? const CircularProgressIndicator() : Text(_err!))
              : TabBarView(controller: _tc, children: [_infoTab(i), _membersTab(i), _contribTab()]),
        ),
      ]),
    );
  }

  Widget _infoTab(Map<String, dynamic> i) {
    final act = Map<String, dynamic>.from(i['act'] as Map);
    final fam = Map<String, dynamic>.from(i['family'] as Map);
    final room = i['room'] == null ? null : Map<String, dynamic>.from(i['room'] as Map);
    final lvl = act['lvl'] as int;
    final gems = (act['gems'] as num).toInt();
    final cur = (act['cur_gems'] as num).toInt();
    final next = act['next_gems'] as num?;
    final prog = next == null ? 1.0 : ((gems - cur) / (next.toInt() - cur)).clamp(0.0, 1.0);
    final role = i['my_role'] as String?;
    final isMember = role != null && role != 'none' && role != 'guest';
    final amGuest = i['am_guest'] == true;
    final text = ((room?['welcome'] ?? room?['bio']) as String?)?.trim();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: actColor(lvl).withValues(alpha: .1), borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Row(children: [
            ActivityLevelBadge(lvl: lvl, size: 64),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('مستوى النشاط $lvl', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                Text('${fmtNum(gems ~/ 1000)} نقطة', style: const TextStyle(color: Colors.black54)),
              ]),
            ),
            IconButton(onPressed: _help, icon: const Icon(Icons.help_outline_rounded)),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: prog, minHeight: 10, color: actColor(lvl), backgroundColor: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(next == null ? 'وصلت الغرفة لأعلى مستوى' : 'المستوى التالي عند ${fmtNum(next.toInt() ~/ 1000)} نقطة',
              style: const TextStyle(fontSize: 12, color: Colors.black54)),
        ]),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.black12)),
        child: Row(children: [
          FamilyLevelBadge(tier: fam['tier'] as String, sub: fam['sub'] as String, size: 56, animate: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('مستوى الشحن', style: TextStyle(fontSize: 12, color: Colors.black54)),
              Text('${fam['level_name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      ListTile(
        tileColor: const Color(0xFFF8FAFC),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Text('${fam['emblem'] ?? '🛡️'}', style: const TextStyle(fontSize: 28)),
        title: Text('${fam['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('${fam['members']} / ${fam['max_members']} عضو'),
        trailing: const Icon(Icons.chevron_left_rounded),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FamilyPage(familyId: widget.familyId))),
      ),
      if (room != null) ...[
        const SizedBox(height: 12),
        ListTile(
          tileColor: const Color(0xFFF8FAFC),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          leading: const Icon(Icons.mic_rounded),
          title: Text('${room['title']}', style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text('${room['live_count']} متواجد الآن'),
        ),
        if (text != null && text.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(16)),
            child: Text(text, style: const TextStyle(height: 1.7)),
          ),
        ],
      ],
      const SizedBox(height: 18),
      if (!isMember)
        FilledButton.icon(
          onPressed: _busy ? null : () => _toggleGuest(!amGuest),
          icon: Icon(amGuest ? Icons.logout_rounded : Icons.add_rounded),
          label: Text(amGuest ? 'مغادرة الغرفة المتقدمة' : 'الانضمام إلى الغرفة المتقدمة'),
        ),
    ]);
  }

  String _roleLabel(String r) => switch (r) { 'owner' => 'رئيس', 'admin' => 'نائب', 'guest' => 'ضيف', _ => 'عضو' };
  Color _roleColor(String r) => switch (r) { 'owner' => const Color(0xFFF59E0B), 'admin' => const Color(0xFF3B82F6), 'guest' => const Color(0xFF9CA3AF), _ => const Color(0xFF10B981) };

  Widget _membersTab(Map<String, dynamic> i) {
    final cap = (i['act'] as Map)['guest_cap'];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Text('أعضاء الغرفة: ${_members.length}/$cap', style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      Expanded(
        child: _members.isEmpty
            ? const Center(child: Text('لا يوجد أعضاء بعد'))
            : ListView.builder(
                itemCount: _members.length,
                itemBuilder: (_, k) {
                  final m = _members[k];
                  final r = m['role'] as String? ?? 'member';
                  return ListTile(
                    leading: rowAvatar(m, '${m['name']}', 44),
                    title: Text('${m['name']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: _roleColor(r).withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
                      child: Text(_roleLabel(r), style: TextStyle(color: _roleColor(r), fontWeight: FontWeight.w800, fontSize: 12)),
                    ),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: m['id'] as String))),
                  );
                },
              ),
      ),
    ]);
  }

  Widget _contribTab() {
    const medals = ['🥇', '🥈', '🥉'];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'week', label: Text('هذا الأسبوع')), ButtonSegment(value: 'all', label: Text('الكل'))],
          selected: {_period},
          onSelectionChanged: (s) {
            setState(() => _period = s.first);
            _loadContrib();
          },
        ),
      ),
      Expanded(
        child: _contrib.isEmpty
            ? const Center(child: Text('لا توجد مساهمات بعد'))
            : ListView.builder(
                itemCount: _contrib.length,
                itemBuilder: (_, k) {
                  final m = _contrib[k];
                  return ListTile(
                    leading: SizedBox(
                      width: 70,
                      child: Row(children: [
                        SizedBox(width: 26, child: Text(k < 3 ? medals[k] : '${k + 1}', style: const TextStyle(fontSize: 18), textAlign: TextAlign.center)),
                        rowAvatar(m, '${m['name']}', 38),
                      ]),
                    ),
                    title: Text('${m['name']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Text('${fmtNum(m['gems'] as num)} 💎', style: const TextStyle(fontWeight: FontWeight.w800)),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: m['id'] as String))),
                  );
                },
              ),
      ),
    ]);
  }
}
