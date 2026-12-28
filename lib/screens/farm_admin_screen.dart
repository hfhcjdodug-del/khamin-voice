import 'dart:async';

import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';

/// تبويب «المزرعة» في لوحة التحكم: وضع البوت/الأدمن، اختيار العنصر الفائز، ومتابعة اللاعبين وأرباحهم.
class FarmAdminTab extends StatefulWidget {
  const FarmAdminTab({super.key});
  @override
  State<FarmAdminTab> createState() => _FarmAdminTabState();
}

class _FarmAdminTabState extends State<FarmAdminTab> {
  Map<String, dynamic>? _p, _cur;
  List<Map<String, dynamic>> _today = [];
  String? _err;
  Timer? _t;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
    _t = Timer.periodic(const Duration(seconds: 2), (_) => _load());
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  int _n(dynamic v) => (v as num?)?.toInt() ?? 0;

  Future<void> _load() async {
    try {
      // نحرّك الجولة أيضاً (يسحب النتيجة عند انتهاء الوقت)
      await supa.rpc('farm_state');
      final p = Map<String, dynamic>.from(await supa.rpc('farm_admin_panel') as Map);
      final cur = Map<String, dynamic>.from(await supa.rpc('farm_admin_players') as Map);
      final td = List<Map<String, dynamic>>.from(await supa.rpc('farm_admin_today') as List);
      if (mounted) {
        setState(() {
          _p = p;
          _cur = cur;
          _today = td;
          _err = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  Future<void> _run(Future<dynamic> Function() f) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await f();
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _roundDetails(int id) async {
    try {
      final d = Map<String, dynamic>.from(await supa.rpc('farm_admin_players', params: {'p_round': id}) as Map);
      if (!mounted) return;
      final pl = List<Map<String, dynamic>>.from((d['players'] as List?) ?? const []);
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('جولة $id'),
          content: SizedBox(
            width: double.maxFinite,
            child: pl.isEmpty
                ? const Text('لم يلعب أحد في هذه الجولة')
                : ListView(shrinkWrap: true, children: [for (final x in pl) _playerRow(x)]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('إغلاق'))],
        ),
      );
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Map<int, Map<String, dynamic>> get _items {
    final live = List<Map<String, dynamic>>.from((_p?['live'] as List?) ?? const []);
    return {for (final l in live) _n(l['item']): l};
  }

  Widget _netText(int net) => Text(net > 0 ? 'ربح +$net' : (net == 0 ? 'تعادل' : 'خسر $net'),
      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: net > 0 ? const Color(0xFF16A34A) : (net == 0 ? Colors.grey : const Color(0xFFDC2626))));

  Widget _playerRow(Map<String, dynamic> x) {
    final bets = x['bets'] is Map ? Map<String, dynamic>.from(x['bets'] as Map) : <String, dynamic>{};
    final it = _items;
    final betsTxt = bets.entries.map((e) => '${it[int.tryParse(e.key)]?['emoji'] ?? e.key}${e.value}').join('  ');
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.04), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Avatar(name: '${x['name'] ?? '?'}', url: x['avatar_url'] as String?, size: 34),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${x['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
            Text('وضع ${x['staked']} · رفع ${x['paid'] ?? 0}', style: const TextStyle(fontSize: 11, color: C.inkSoft)),
            if (betsTxt.isNotEmpty) Text(betsTxt, style: const TextStyle(fontSize: 11)),
          ]),
        ),
        _netText(_n(x['net'])),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    if (p == null) {
      return Center(child: _err != null ? Text(_err!) : const CircularProgressIndicator(color: C.pink));
    }
    final human = p['human_mode'] == true;
    final forced = p['forced'] as int?;
    final left = ((p['ends_in'] as num?)?.toDouble() ?? 0).ceil();
    final items = _items;
    final totalStaked = items.values.fold<int>(0, (a, l) => a + _n(l['staked']));
    final rounds = List<Map<String, dynamic>>.from((p['rounds'] as List?) ?? const []);
    final curPlayers = List<Map<String, dynamic>>.from((_cur?['players'] as List?) ?? const []);
    Widget h(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 14, 2, 6), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)));
    return ListView(padding: const EdgeInsets.all(12), children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: human ? const Color(0x22F59E0B) : Colors.black.withValues(alpha: 0.04), borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Text(human ? '🎙️ أنت تسحب النتيجة (بدل البوت)' : '🤖 البوت يسحب عشوائياً', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            ),
            Switch(value: human, onChanged: _busy ? null : (v) => _run(() => supa.rpc('farm_admin_mode', params: {'p_on': v}))),
          ]),
          Text('الجولة ${p['round_id'] ?? '-'} · تنتهي بعد $left ث · إجمالي الرهانات الآن $totalStaked 💎',
              style: const TextStyle(fontSize: 12, color: C.inkSoft)),
          const SizedBox(height: 4),
          Text(
              human
                  ? (forced == null ? 'لم تختر بعد — إن انتهى الوقت دون اختيارك يسحب البوت تلقائياً.' : 'اخترت ${items[forced]?['emoji'] ?? forced} وسيُسحب عند انتهاء الوقت.')
                  : 'فعّل المفتاح لتختار أنت العنصر الفائز في كل جولة. يرى اللاعبون شارة «المضيف يختار النتيجة» أثناء ذلك.',
              style: const TextStyle(fontSize: 12)),
        ]),
      ),
      h('العناصر (اضغط لتختار الفائز)'),
      GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
        childAspectRatio: 0.78,
        children: [
          for (var i = 0; i < 8; i++)
            () {
              final l = items[i];
              if (l == null) return const SizedBox();
              final staked = _n(l['staked']), mult = _n(l['mult']);
              final payout = (staked * mult * 0.9).floor();
              final on = forced == i;
              final profit = totalStaked - payout;
              return GestureDetector(
                onTap: !human || _busy ? null : () => _run(() => supa.rpc('farm_admin_pick', params: {'p_item': on ? null : i})),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: on ? const Color(0xFFFDE047) : Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: on ? const Color(0xFFF59E0B) : Colors.transparent, width: 2),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('${l['emoji']}', style: const TextStyle(fontSize: 22)),
                    Text('×$mult', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                    Text('${_n(l['players'])} لاعب', style: const TextStyle(fontSize: 10)),
                    Text('وُضع $staked', style: const TextStyle(fontSize: 10)),
                    Text('يُدفع $payout', style: const TextStyle(fontSize: 10, color: Color(0xFFDC2626))),
                    Text(profit >= 0 ? 'لك +$profit' : 'عليك $profit', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: profit >= 0 ? const Color(0xFF16A34A) : const Color(0xFFDC2626))),
                  ]),
                ),
              );
            }(),
        ],
      ),
      h('لاعبو الجولة الحالية'),
      if (curPlayers.isEmpty) const Text('لا أحد لعب بعد في هذه الجولة', style: TextStyle(color: C.inkSoft)) else for (final x in curPlayers) _playerRow(x),
      h('ملخص اليوم (كل لاعب)'),
      if (_today.isEmpty) const Text('لا توجد جولات منتهية اليوم', style: TextStyle(color: C.inkSoft)),
      for (final x in _today)
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.04), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Avatar(name: '${x['name'] ?? '?'}', url: x['avatar_url'] as String?, size: 34),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${x['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${x['rounds']} جولة · وضع ${x['staked']} · رفع ${x['paid']}', style: const TextStyle(fontSize: 11, color: C.inkSoft)),
              ]),
            ),
            _netText(_n(x['net'])),
          ]),
        ),
      h('آخر الجولات (اضغط لترى لاعبيها)'),
      for (final r in rounds)
        ListTile(
          dense: true,
          onTap: () => _roundDetails(_n(r['id'])),
          title: Text('جولة ${r['id']} · الفائز ${items[_n(r['result'])]?['emoji'] ?? r['result']}'),
          subtitle: Text('وُضع ${r['staked']} · دُفع ${r['paid']}'),
          trailing: Text(_n(r['staked']) - _n(r['paid']) >= 0 ? 'لك +${_n(r['staked']) - _n(r['paid'])}' : 'عليك ${_n(r['staked']) - _n(r['paid'])}',
              style: TextStyle(fontWeight: FontWeight.w800, color: _n(r['staked']) - _n(r['paid']) >= 0 ? const Color(0xFF16A34A) : const Color(0xFFDC2626))),
        ),
    ]);
  }
}
