import 'package:flutter/material.dart';

import '../honor.dart';
import '../main.dart';
import '../theme.dart';
import 'profile_screen.dart';
import 'rooms_tab.dart';
import 'vip_tools.dart';

/// التصنيف: ترتيب الأثرياء (الأكثر إهداءً) والجاذبية (الأكثر استلاماً) حسب الفترة.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  static const _periods = [('day', 'اليوم'), ('week', 'الأسبوع'), ('month', 'الشهر'), ('all', 'الكل')];
  String _kind = 'rich';
  String _period = 'day';
  List<Map<String, dynamic>>? _rows;
  bool _err = false;
  int _req = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final my = ++_req;
    setState(() {
      _rows = null;
      _err = false;
    });
    try {
      final r = (_kind == 'rooms'
          ? await supa.rpc('room_leaderboard', params: {'p_period': _period})
          : await supa.rpc('leaderboard', params: {'p_kind': _kind, 'p_period': _period})) as List;
      if (!mounted || my != _req) return;
      setState(() => _rows = r.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (_) {
      if (mounted && my == _req) setState(() => _err = true);
    }
  }

  Future<void> _openRoomRow(Map<String, dynamic> r) async {
    try {
      final row = await supa.from('rooms').select().eq('id', r['id'] as String).maybeSingle();
      if (row == null) {
        if (mounted) toast(context, 'الغرفة لم تعد متاحة');
        return;
      }
      final room = Map<String, dynamic>.from(row);
      room['title'] = room['title'] ?? room['name'] ?? r['name'];
      if (!mounted) return;
      await openRoom(context, room);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  void _open(Map<String, dynamic> r) => _kind == 'rooms'
      ? _openRoomRow(r)
      : Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: r['id'] as String)));

  Widget _chip(String label, bool on, VoidCallback f) => Expanded(
        child: GestureDetector(
          onTap: f,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: on ? C.pink : const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(18),
            ),
            alignment: Alignment.center,
            child: Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: on ? Colors.white : const Color(0xFF4B5563))),
          ),
        ),
      );

  Widget _podium(Map<String, dynamic> r, int rank, double size) {
    const medals = ['🥇', '🥈', '🥉'];
    return GestureDetector(
      onTap: () => _open(r),
      child: SizedBox(
        width: 100,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(medals[rank - 1], style: const TextStyle(fontSize: 22)),
          SizedBox(width: size * 1.5, height: size * 1.3, child: Center(child: rowAvatar(r, '${r['name']}', size))),
          Text('${r['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF1F2937))),
          Row(mainAxisSize: MainAxisSize.min, children: [
            const Text('💎', style: TextStyle(fontSize: 12)),
            const SizedBox(width: 2),
            Text(fmtNum((r['total'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Color(0xFFB45309))),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('التصنيف', style: TextStyle(fontWeight: FontWeight.w800))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
          child: Row(children: [
            _chip('الأثرياء', _kind == 'rich', () {
              _kind = 'rich';
              _load();
            }),
            _chip('الجاذبية', _kind == 'charm', () {
              _kind = 'charm';
              _load();
            }),
            _chip('الغرف', _kind == 'rooms', () {
              _kind = 'rooms';
              _load();
            }),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
          child: Row(children: [
            for (final p in _periods)
              _chip(p.$2, _period == p.$1, () {
                _period = p.$1;
                _load();
              }),
          ]),
        ),
        Expanded(
          child: _err
              ? Center(child: TextButton(onPressed: _load, child: const Text('تعذّر التحميل، أعد المحاولة')))
              : rows == null
                  ? const Center(child: CircularProgressIndicator(color: C.pink))
                  : rows.isEmpty
                      ? Center(
                          child: Text(_kind == 'rich' ? 'لا توجد إهداءات في هذه الفترة بعد' : (_kind == 'rooms' ? 'لا توجد غرف مدعومة في هذه الفترة بعد' : 'لا توجد هدايا مستلمة في هذه الفترة بعد'),
                              style: const TextStyle(color: Color(0xFF6B7280))))
                      : ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 24), children: [
                          if (rows.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                                if (rows.length > 1) _podium(rows[1], 2, 52),
                                _podium(rows[0], 1, 64),
                                if (rows.length > 2) _podium(rows[2], 3, 52),
                              ]),
                            ),
                          for (var i = 3; i < rows.length; i++)
                            ListTile(
                              dense: true,
                              onTap: () => _open(rows[i]),
                              leading: Row(mainAxisSize: MainAxisSize.min, children: [
                                SizedBox(width: 26, child: Text('${i + 1}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF6B7280)))),
                                const SizedBox(width: 6),
                                rowAvatar(rows[i], '${rows[i]['name']}', 40),
                              ]),
                              title: Text('${rows[i]['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                const Text('💎', style: TextStyle(fontSize: 13)),
                                const SizedBox(width: 3),
                                Text(fmtNum((rows[i]['total'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFB45309))),
                              ]),
                            ),
                        ]),
        ),
      ]),
    );
  }
}
