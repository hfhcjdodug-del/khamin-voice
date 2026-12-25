import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
import '../play_gate.dart';
import '../theme.dart';
import 'vip_tools.dart';

const _seatColors = [Color(0xFFE53935), Color(0xFF43A047), Color(0xFFFBC02D), Color(0xFF1E88E5)];
const _seatNames = ['الأحمر', 'الأخضر', 'الأصفر', 'الأزرق'];

/// مسار الحلقة الخارجية: 52 خانة تبدأ من بداية الأحمر وتدور مع عقارب الساعة.
const List<List<int>> _ring = [
  [1, 6], [2, 6], [3, 6], [4, 6], [5, 6], [6, 5], [6, 4], [6, 3], [6, 2], [6, 1], [6, 0], [7, 0], [8, 0],
  [8, 1], [8, 2], [8, 3], [8, 4], [8, 5], [9, 6], [10, 6], [11, 6], [12, 6], [13, 6], [14, 6], [14, 7], [14, 8],
  [13, 8], [12, 8], [11, 8], [10, 8], [9, 8], [8, 9], [8, 10], [8, 11], [8, 12], [8, 13], [8, 14], [7, 14], [6, 14],
  [6, 13], [6, 12], [6, 11], [6, 10], [6, 9], [5, 8], [4, 8], [3, 8], [2, 8], [1, 8], [0, 8], [0, 7], [0, 6],
];
const _safe = {0, 8, 13, 21, 26, 34, 39, 47};

/// مركز خانة توكن (بوحدات الخانة) حسب المقعد وموضعه النسبي.
Offset _tokenPos(int seat, int r, int tok) {
  if (r == -1) {
    const o = [Offset(0, 0), Offset(9, 0), Offset(9, 9), Offset(0, 9)];
    const s = [Offset(1.5, 1.5), Offset(4.5, 1.5), Offset(1.5, 4.5), Offset(4.5, 4.5)];
    return o[seat] + s[tok] + const Offset(0.5, 0.5) - const Offset(0.5, 0.5);
  }
  if (r <= 50) {
    final c = _ring[(seat * 13 + r) % 52];
    return Offset(c[0] + 0.5, c[1] + 0.5);
  }
  if (r <= 55) {
    final k = r - 50;
    switch (seat) {
      case 0:
        return Offset(k + 0.5, 7.5);
      case 1:
        return Offset(7.5, k + 0.5);
      case 2:
        return Offset(14 - k + 0.5, 7.5);
      default:
        return Offset(7.5, 14 - k + 0.5);
    }
  }
  const f = [Offset(6.45, 7.5), Offset(7.5, 6.45), Offset(8.55, 7.5), Offset(7.5, 8.55)];
  return f[seat] + Offset(0, (tok - 1.5) * 0.12);
}

class _Tok {
  final int seat, tok, r;
  const _Tok(this.seat, this.tok, this.r);
}

class _BoardPainter extends CustomPainter {
  final Map<int, List<int>> pos;
  final Set<int> movable; // رموز seat*4+tok
  final int turnSeat;
  final double pulse;
  _BoardPainter(this.pos, this.movable, this.turnSeat, this.pulse);

  static List<_Tok> tokens(Map<int, List<int>> pos) => [
        for (final e in pos.entries)
          for (var t = 0; t < 4; t++) _Tok(e.key, t, e.value[t]),
      ];

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 15;
    final bg = Paint()..color = const Color(0xFFFFFBF2);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(u * 0.6)), bg);
    final line = Paint()
      ..color = const Color(0xFFBDB5A0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    // القواعد
    const origins = [Offset(0, 0), Offset(9, 0), Offset(9, 9), Offset(0, 9)];
    for (var s = 0; s < 4; s++) {
      final o = origins[s] * u;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx, o.dy, 6 * u, 6 * u), Radius.circular(u * 0.5)), Paint()..color = _seatColors[s]);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(o.dx + u, o.dy + u, 4 * u, 4 * u), Radius.circular(u * 0.5)), Paint()..color = const Color(0xFFFFFBF2));
      for (var t = 0; t < 4; t++) {
        final p = _tokenPos(s, -1, t) * u;
        canvas.drawCircle(p, u * 0.5, Paint()..color = _seatColors[s].withOpacity(0.22));
        canvas.drawCircle(p, u * 0.5, line);
      }
    }
    // الحلقة
    for (var i = 0; i < 52; i++) {
      final c = _ring[i];
      final rect = Rect.fromLTWH(c[0] * u, c[1] * u, u, u);
      var fill = Colors.white;
      for (var s = 0; s < 4; s++) {
        if (i == s * 13) fill = _seatColors[s];
      }
      canvas.drawRect(rect, Paint()..color = fill);
      canvas.drawRect(rect, line);
      if (_safe.contains(i) && i % 13 != 0) {
        _star(canvas, rect.center, u * 0.3, const Color(0xFF9A8F78));
      }
    }
    // أعمدة البيت
    for (var s = 0; s < 4; s++) {
      for (var k = 1; k <= 5; k++) {
        final p = _tokenPos(s, 50 + k, 0);
        final rect = Rect.fromCenter(center: p * u, width: u, height: u);
        canvas.drawRect(rect, Paint()..color = _seatColors[s].withOpacity(0.85));
        canvas.drawRect(rect, line);
      }
    }
    // المركز: أربعة مثلثات
    final c = Offset(7.5 * u, 7.5 * u);
    final a = Offset(6 * u, 6 * u), b = Offset(9 * u, 6 * u), d = Offset(9 * u, 9 * u), e = Offset(6 * u, 9 * u);
    void tri(Offset p, Offset q, Color col) => canvas.drawPath(Path()..moveTo(p.dx, p.dy)..lineTo(q.dx, q.dy)..lineTo(c.dx, c.dy)..close(), Paint()..color = col);
    tri(a, e, _seatColors[0]);
    tri(a, b, _seatColors[1]);
    tri(b, d, _seatColors[2]);
    tri(e, d, _seatColors[3]);
    // التوكنات
    final all = tokens(pos);
    final groups = <String, List<_Tok>>{};
    for (final t in all) {
      final p = _tokenPos(t.seat, t.r, t.tok);
      (groups['${(p.dx * 100).round()}_${(p.dy * 100).round()}'] ??= []).add(t);
    }
    for (final g in groups.values) {
      for (var i = 0; i < g.length; i++) {
        final t = g[i];
        var p = _tokenPos(t.seat, t.r, t.tok) * u;
        if (g.length > 1 && t.r >= 0 && t.r < 56) {
          final ang = i * 2 * math.pi / g.length;
          p += Offset(math.cos(ang), math.sin(ang)) * u * 0.18;
        }
        final rad = u * (g.length > 1 && t.r >= 0 && t.r < 56 ? 0.34 : 0.4);
        final isMovable = movable.contains(t.seat * 4 + t.tok);
        if (isMovable) {
          canvas.drawCircle(p, rad + u * (0.12 + 0.1 * pulse), Paint()..color = Colors.white.withOpacity(0.9));
          canvas.drawCircle(
              p,
              rad + u * (0.12 + 0.1 * pulse),
              Paint()
                ..color = _seatColors[t.seat]
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.5);
        }
        canvas.drawCircle(p + Offset(0, u * 0.05), rad, Paint()..color = Colors.black26);
        canvas.drawCircle(p, rad, Paint()..color = _seatColors[t.seat]);
        canvas.drawCircle(p, rad * 0.55, Paint()..color = Colors.white.withOpacity(0.85));
        canvas.drawCircle(p, rad * 0.32, Paint()..color = _seatColors[t.seat]);
      }
    }
  }

  void _star(Canvas canvas, Offset c, double r, Color col) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? r : r * 0.45;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = c + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path..close(), Paint()..color = col);
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}

class _DiceFace extends StatelessWidget {
  final int? value;
  final double size;
  final bool rolling;
  const _DiceFace({this.value, this.size = 64, this.rolling = false});

  @override
  Widget build(BuildContext context) {
    final v = value ?? 0;
    const dots = {
      1: [4],
      2: [0, 8],
      3: [0, 4, 8],
      4: [0, 2, 6, 8],
      5: [0, 2, 4, 6, 8],
      6: [0, 2, 3, 5, 6, 8],
    };
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.12),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * 0.2),
          border: Border.all(color: const Color(0xFFBDB5A0), width: 2),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 3))]),
      child: v == 0
          ? Icon(Icons.casino_rounded, color: rolling ? C.pink : C.inkSoft, size: size * 0.6)
          : GridView.count(
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 3,
              children: [for (var i = 0; i < 9; i++) Center(child: (dots[v]!.contains(i)) ? Container(width: size * 0.17, height: size * 0.17, decoration: const BoxDecoration(color: Color(0xFF1F2937), shape: BoxShape.circle)) : null)],
            ),
    );
  }
}

/// طاولة لودو: انتظار اللاعبين ثم اللعب، والمتفرجون في الغرفة يشاهدون.
class LudoScreen extends StatefulWidget {
  final String gameId;
  const LudoScreen({super.key, required this.gameId});
  @override
  State<LudoScreen> createState() => _LudoScreenState();
}

class _LudoScreenState extends State<LudoScreen> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _g;
  Timer? _poll, _clock;
  RealtimeChannel? _ch;
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);
  Duration _skew = Duration.zero;
  int _left = 0;
  bool _busy = false, _gone = false;
  String? _lastToast;
  int? _shownDice;
  bool _rolling = false;

  String get _me => supa.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
    _clock = Timer.periodic(const Duration(milliseconds: 500), (_) => _tickClock());
    _ch = supa
        .channel('ludo_${widget.gameId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'ludo_games',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: widget.gameId),
          callback: (_) => _refresh(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'ludo_players',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'game_id', value: widget.gameId),
          callback: (_) => _refresh(),
        )
        .subscribe();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _clock?.cancel();
    _pulse.dispose();
    if (_ch != null) supa.removeChannel(_ch!);
    super.dispose();
  }

  void _tickClock() {
    final g = _g;
    if (g == null || g['deadline'] == null || g['status'] != 'playing') {
      if (_left != 0 && mounted) setState(() => _left = 0);
      return;
    }
    final dl = DateTime.parse(g['deadline'] as String).toLocal();
    final left = dl.difference(DateTime.now().add(_skew)).inSeconds.clamp(0, 99);
    if (left != _left && mounted) setState(() => _left = left);
  }

  Future<void> _refresh() async {
    if (_gone) return;
    try {
      final r = await supa.rpc('ludo_view', params: {'p_game': widget.gameId});
      if (!mounted) return;
      if (r == null) {
        setState(() => _gone = true);
        return;
      }
      final g = Map<String, dynamic>.from(r as Map);
      final srv = DateTime.parse(g['now'] as String).toLocal();
      _skew = srv.difference(DateTime.now());
      final st = Map<String, dynamic>.from(g['state'] as Map);
      final last = st['last'] is Map ? Map<String, dynamic>.from(st['last'] as Map) : null;
      if (last != null && last['cap'] == true && _lastToast != '${st['pos']}') {
        _lastToast = '${st['pos']}';
        toast(context, 'تم أكل حجر!');
      }
      setState(() {
        _g = g;
        _shownDice = (st['dice'] as num?)?.toInt();
      });
      _tickClock();
    } catch (_) {}
  }

  Future<void> _call(String fn, Map<String, dynamic> p) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await supa.rpc(fn, params: p);
      await _refresh();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Map<String, dynamic>? _player(int seat) {
    for (final p in List<Map<String, dynamic>>.from((_g?['players'] as List? ?? const []).map((e) => Map<String, dynamic>.from(e as Map)))) {
      if (p['seat'] == seat) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final g = _g;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F1E4),
      appBar: AppBar(
        title: const Text('لودو'),
        actions: [
          if (g != null && (g['players'] as List).any((p) => p['user_id'] == _me && p['out'] != true))
            TextButton(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: const Text('مغادرة الطاولة؟'),
                    content: Text(g['status'] == 'playing' ? 'ستخسر المباراة إن غادرت أثناء اللعب.' : 'ستخرج من الطاولة.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('بقاء')),
                      FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('مغادرة')),
                    ],
                  ),
                );
                if (ok == true) {
                  try {
                    await supa.rpc('ludo_leave', params: {'p_game': widget.gameId});
                  } catch (_) {}
                  if (mounted) Navigator.pop(context);
                }
              },
              child: const Text('مغادرة', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w800)),
            ),
        ],
      ),
      body: _gone
          ? const Center(child: Text('انتهت هذه الطاولة'))
          : g == null
              ? const Center(child: CircularProgressIndicator(color: C.pink))
              : g['status'] == 'waiting'
                  ? _waiting(g)
                  : _play(g),
    );
  }

  Widget _chip(Map<String, dynamic> p, {bool turn = false, bool win = false, int? seat}) {
    final out = p['out'] == true;
    final col = seat == null ? C.pink : _seatColors[seat];
    return Opacity(
      opacity: out ? 0.4 : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
            color: turn ? col.withOpacity(0.16) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: turn || win ? col : C.glassBorder, width: turn || win ? 2.5 : 1)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          rowAvatar(p, '${p['name'] ?? ''}', 34),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 84),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('${p['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
              if (seat != null) Text(out ? 'غادر' : _seatNames[seat], style: TextStyle(fontSize: 10.5, color: col, fontWeight: FontWeight.w800)),
            ]),
          ),
          if (win) const Padding(padding: EdgeInsets.only(left: 4), child: Text('🏆', style: TextStyle(fontSize: 18))),
        ]),
      ),
    );
  }

  Widget _waiting(Map<String, dynamic> g) {
    final players = List<Map<String, dynamic>>.from((g['players'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
    final max = (g['max'] as num).toInt();
    final iAm = players.any((p) => p['user_id'] == _me);
    final host = g['host'] == _me;
    return ListView(padding: const EdgeInsets.all(16), children: [
      const SizedBox(height: 8),
      Center(child: Text('بانتظار اللاعبين  ${players.length}/$max', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
      const SizedBox(height: 4),
      const Center(child: Text('اللعبة من 2 إلى 4 لاعبين. يبدأها صاحب الطاولة.', style: TextStyle(color: C.inkSoft, fontSize: 12.5))),
      const SizedBox(height: 18),
      Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [for (final p in players) _chip(p)]),
      for (var i = players.length; i < max; i++)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Center(child: Container(width: 160, padding: const EdgeInsets.all(12), decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: C.glassBorder)), child: const Center(child: Text('مقعد فارغ', style: TextStyle(color: C.inkSoft))))),
        ),
      const SizedBox(height: 26),
      if (!iAm)
        FilledButton(onPressed: _busy ? null : () async {
              if (!await ensureCanPlay(context)) return;
              await _call('ludo_join', {'p_game': widget.gameId});
            }, child: const Padding(padding: EdgeInsets.all(10), child: Text('انضمام إلى الطاولة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)))),
      if (iAm && host)
        FilledButton(
            onPressed: _busy || players.length < 2 ? null : () => _call('ludo_start', {'p_game': widget.gameId}),
            child: Padding(padding: const EdgeInsets.all(10), child: Text(players.length < 2 ? 'تحتاج لاعبًا ثانيًا على الأقل' : 'ابدأ اللعب', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)))),
      if (iAm && !host) const Center(child: Text('بانتظار أن يبدأ صاحب الطاولة...', style: TextStyle(color: C.inkSoft))),
    ]);
  }

  Widget _play(Map<String, dynamic> g) {
    final st = Map<String, dynamic>.from(g['state'] as Map);
    final posRaw = Map<String, dynamic>.from(st['pos'] as Map);
    final pos = <int, List<int>>{for (final e in posRaw.entries) int.parse(e.key): List<int>.from((e.value as List).map((x) => (x as num).toInt()))};
    final turn = (st['turn'] as num?)?.toInt() ?? 0;
    final rolled = st['rolled'] == true;
    final legal = List<int>.from(((st['legal'] as List?) ?? const []).map((x) => (x as num).toInt()));
    final finished = g['status'] == 'finished';
    final winner = (st['winner'] as num?)?.toInt();
    final turnP = _player(turn);
    final myTurn = !finished && turnP != null && turnP['user_id'] == _me;
    final movable = <int>{if (myTurn && rolled) for (final t in legal) turn * 4 + t};
    final seatsPlaying = pos.keys.toList()..sort();
    return LayoutBuilder(builder: (context, c) {
      final side = math.min(c.maxWidth - 16, c.maxHeight - 190).clamp(240.0, 560.0);
      return Column(children: [
        const SizedBox(height: 6),
        SizedBox(
          height: 50,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
            for (final s in seatsPlaying)
              if (_player(s) != null)
                Padding(padding: const EdgeInsets.only(right: 8), child: _chip(_player(s)!, turn: !finished && s == turn, win: finished && s == winner, seat: s)),
          ]),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Center(
            child: SizedBox(
              width: side,
              height: side,
              child: GestureDetector(
                onTapDown: (d) {
                  if (!myTurn || !rolled || _busy) return;
                  final u = side / 15;
                  int? best;
                  var bd = 1e9;
                  for (final t in legal) {
                    final p = _tokenPos(turn, pos[turn]![t], t) * u;
                    final dist = (p - d.localPosition).distance;
                    if (dist < bd) {
                      bd = dist;
                      best = t;
                    }
                  }
                  if (best != null && bd < u * 1.2) _call('ludo_move', {'p_game': widget.gameId, 'p_token': best});
                },
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, __) => CustomPaint(painter: _BoardPainter(pos, movable, turn, _pulse.value)),
                ),
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
          child: finished
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(winner == null ? 'انتهت المباراة' : '🏆 فاز ${_player(winner)?['name'] ?? ''}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
                ])
              : Row(children: [
                  _DiceFace(value: _shownDice, rolling: _busy),
                  const SizedBox(width: 14),
                  Expanded(
                    child: myTurn
                        ? (rolled
                            ? const Text('اضغط على حجر يتلألأ لتحريكه', style: TextStyle(fontWeight: FontWeight.w800))
                            : FilledButton(
                                onPressed: _busy ? null : () => _call('ludo_roll', {'p_game': widget.gameId}),
                                child: const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('ارمِ النرد', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)))))
                        : Text('دور ${turnP?['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, color: C.inkMid)),
                  ),
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _left <= 5 ? Colors.red : C.glassBorder, width: 3)),
                    child: Text('$_left', style: TextStyle(fontWeight: FontWeight.w900, color: _left <= 5 ? Colors.red : C.ink)),
                  ),
                ]),
        ),
      ]);
    });
  }
}

/// قائمة الطاولات: لغرفة معينة (roomId) أو كل الطاولات المفتوحة من تبويب الألعاب.
class LudoLobbyScreen extends StatefulWidget {
  final String? roomId;
  const LudoLobbyScreen({super.key, this.roomId});
  @override
  State<LudoLobbyScreen> createState() => _LudoLobbyScreenState();
}

class _LudoLobbyScreenState extends State<LudoLobbyScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true, _busy = false;
  int _max = 4;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _load();
    _t = Timer.periodic(const Duration(seconds: 4), (_) => _load());
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('ludo_list', params: {'p_room': widget.roomId});
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from((r as List).map((e) => Map<String, dynamic>.from(e as Map))));
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _open(String id) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => LudoScreen(gameId: id)));
    if (mounted) _load();
  }

  Future<void> _create() async {
    if (!await ensureCanPlay(context)) return;
    setState(() => _busy = true);
    try {
      final id = await supa.rpc('ludo_create', params: {'p_room': widget.roomId, 'p_max': _max});
      if (mounted) await _open('$id');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.roomId == null ? 'لودو' : 'لودو في الغرفة')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFFFFF4E0), borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            const Text('أنشئ طاولة جديدة', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 10),
            SegmentedButton<int>(
              segments: const [ButtonSegment(value: 2, label: Text('2 لاعبين')), ButtonSegment(value: 3, label: Text('3')), ButtonSegment(value: 4, label: Text('4'))],
              selected: {_max},
              onSelectionChanged: (s) => setState(() => _max = s.first),
            ),
            const SizedBox(height: 10),
            FilledButton(onPressed: _busy ? null : _create, child: const Padding(padding: EdgeInsets.all(8), child: Text('إنشاء الطاولة', style: TextStyle(fontWeight: FontWeight.w900)))),
          ]),
        ),
        const SizedBox(height: 16),
        const Text('الطاولات المفتوحة', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        const SizedBox(height: 8),
        if (_loading) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: C.pink))),
        if (!_loading && _rows.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('لا توجد طاولات الآن. أنشئ أول طاولة!', style: TextStyle(color: C.inkSoft)))),
        for (final r in _rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              tileColor: C.glass,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: const Icon(Icons.casino_rounded, color: Color(0xFFE53935), size: 30),
              title: Text('طاولة ${r['host_name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${r['count']}/${r['max']} لاعبين · ${r['status'] == 'playing' ? 'قيد اللعب (مشاهدة)' : 'بانتظار اللاعبين'}'),
              trailing: Text(r['status'] == 'playing' ? 'مشاهدة' : 'انضمام', style: const TextStyle(color: C.pink, fontWeight: FontWeight.w900)),
              onTap: () => _open('${r['id']}'),
            ),
          ),
      ]),
    );
  }
}
