import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../main.dart';
import '../shop_screen.dart' show fetchWallet;
import '../theme.dart';
import '../widgets/gem_icon.dart';

/// لعبة المزرعة: عجلة أكل، الرهان بالجواهر. كل شيء (النتيجة والدفع والحدود) يحدث في الخادم.
class FarmScreen extends StatefulWidget {
  const FarmScreen({super.key});

  @override
  State<FarmScreen> createState() => _FarmScreenState();
}

class _FarmScreenState extends State<FarmScreen> {
  Map<String, dynamic>? _s;
  String? _error;
  int _gems = 0;
  int _stake = 10;
  double _left = 0; // ثوانٍ متبقية محلياً
  DateTime _fetchedAt = DateTime.now();
  double _fetchedLeft = 0;
  Timer? _tick;
  Timer? _poll;
  bool _fetching = false;
  int? _lastSeenRound;
  int? _flash; // العنصر الفائز المعروض
  String? _banner;
  int _spin = 0;
  final Map<int, int> _extra = {}; // رهانات لم يؤكدها الخادم بعد
  int _inflight = 0;
  int _betSeq = 0;
  bool _errShown = false;
  Future<void> _q = Future.value();
  int? _pulse;
  Timer? _bannerTimer;
  bool? _admin; // null = لم نعرف بعد
  Map<String, dynamic>? _panel;

  @override
  void initState() {
    super.initState();
    _fetch();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _fetch());
    _tick = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted || _s == null) return;
      final el = DateTime.now().difference(_fetchedAt).inMilliseconds / 1000.0;
      final left = (_fetchedLeft - el).clamp(0, 999).toDouble();
      final closedNow = left <= 2;
      if (left.ceil() != _left.ceil() || closedNow) {
        setState(() {
          _left = left;
          if (closedNow) _spin = (_spin + 1) % 8;
        });
      } else {
        _left = left;
      }
      if (left <= 0 && _s!['round_id'] != null) _fetch();
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _poll?.cancel();
    _bannerTimer?.cancel();
    super.dispose();
  }

  int _n(dynamic v) => (v as num?)?.toInt() ?? 0;

  Future<void> _fetch() async {
    if (_fetching || _inflight > 0) return;
    _fetching = true;
    final seq = _betSeq;
    try {
      final r = await supa.rpc('farm_state');
      final s = Map<String, dynamic>.from(r as Map);
      final w = await fetchWallet();
      if (_admin != false) {
        try {
          final pr = await supa.rpc('farm_admin_panel');
          _panel = Map<String, dynamic>.from(pr as Map);
          _admin = true;
        } catch (e) {
          // نعتبره غير أدمن فقط إن رفض الخادم صراحة؛ أي خطأ شبكة مؤقت نعيد المحاولة في الجولة التالية
          if ('$e'.contains('admin only')) _admin = false;
          _panel = null;
        }
      }
      if (!mounted) {
        _fetching = false;
        return;
      }
      if (seq != _betSeq || _inflight > 0) {
        // وصلت نتيجة قديمة بعد رهان جديد: تجاهلها حتى لا تمسح الرهانات المعروضة
        _fetching = false;
        return;
      }
      final lastRound = s['last_round'] as int?;
      setState(() {
        _s = s;
        _extra.clear();
        _error = null;
        _gems = w.gems;
        _fetchedAt = DateTime.now();
        _fetchedLeft = ((s['ends_in'] as num?)?.toDouble()) ?? 0;
        _left = _fetchedLeft;
        final mn = _n(s['min_bet']), mx = _n(s['max_bet']);
        if (_stake < mn) _stake = mn;
        if (_stake > mx) _stake = mx;
        if (_lastSeenRound != null && lastRound != null && lastRound != _lastSeenRound) {
          _flash = s['last_result'] as int?;
          final st = _n(s['last_staked']), pay = _n(s['last_payout']);
          _banner = st == 0
              ? null
              : (pay > 0 ? '🎉 ربحت $pay 💎' : 'لم تربح هذه الجولة');
          _bannerTimer?.cancel();
          _bannerTimer = Timer(const Duration(seconds: 5), () {
            if (mounted) setState(() {
                  _flash = null;
                  _banner = null;
                });
          });
        }
        _lastSeenRound = lastRound;
      });
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
    _fetching = false;
  }

  /// كل نقرة على الطعام = رهان بقيمة المبلغ المختار. تُعرض فوراً وتُرسل للخادم بالتسلسل.
  void _tap(int item) {
    final s = _s;
    if (s == null || _left <= 2) return;
    final mine = Map<String, dynamic>.from(s['my_bets'] as Map);
    final used = <int>{
      for (final e in mine.keys) int.parse(e),
      ..._extra.keys,
    };
    final maxItems = _n(s['max_items']) == 0 ? 6 : _n(s['max_items']);
    if (!used.contains(item) && used.length >= maxItems) {
      toast(context, 'الحد الأقصى $maxItems عناصر في الجولة — اترك عنصرين فارغين');
      return;
    }
    if (_gems < _stake) {
      toast(context, 'جواهرك لا تكفي');
      return;
    }
    setState(() {
      _extra[item] = (_extra[item] ?? 0) + _stake;
      _gems -= _stake;
      _pulse = item;
    });
    Timer(const Duration(milliseconds: 140), () {
      if (mounted && _pulse == item) setState(() => _pulse = null);
    });
    final amount = _stake;
    _betSeq++;
    _inflight++;
    _q = _q.then((_) async {
      try {
        await supa.rpc('farm_bet', params: {'p_item': item, 'p_amount': amount});
      } catch (e) {
        if (mounted && !_errShown) {
          _errShown = true;
          toast(context, _farmError(e));
        }
      }
      _inflight--;
      if (_inflight == 0) {
        _errShown = false;
        await _fetch();
      }
    });
  }

  String _farmError(Object e) {
    final t = e.toString();
    if (t.contains('farm off')) return 'اللعبة متوقفة حالياً';
    if (t.contains('round closed')) return 'انتهى وقت الرهان، انتظر الجولة القادمة';
    if (t.contains('max items')) return 'الحد الأقصى 6 عناصر في الجولة';
    if (t.contains('bad amount')) return 'مبلغ الرهان خارج الحدود';
    if (t.contains('round limit')) return 'وصلت الحد الأعلى لهذه الجولة';
    if (t.contains('daily limit')) return 'وصلت الحد اليومي للّعب';
    if (t.contains('not enough gems')) return 'جواهرك لا تكفي';
    return friendlyError(e);
  }

  List<int> get _stakes {
    final mn = _n(_s?['min_bet']), mx = _n(_s?['max_bet']);
    final set = <int>{mn, mn * 5, mn * 10, mn * 50, mn * 100}..removeWhere((v) => v < mn || v > mx);
    set.add(mx);
    final l = set.toList()..sort();
    return l.length > 5 ? l.sublist(0, 5) : l;
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return Scaffold(
      backgroundColor: const Color(0xFF1B0F4A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1B0F4A),
        title: const Text('المزرعة', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(16)),
            alignment: Alignment.center,
            child: GemAmount(_gems, style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
      body: s == null
          ? Center(
              child: _error != null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('تعذّر التحميل\n$_error\n(هل شغّلت voice_v17.sql؟)',
                          textAlign: TextAlign.center))
                  : const CircularProgressIndicator(color: C.pink))
          : s['enabled'] != true
              ? const Center(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('اللعبة متوقفة حالياً', style: TextStyle(fontSize: 18))))
              : _game(s),
    );
  }

  Widget _adminBar(List<Map<String, dynamic>> items) {
    final p = _panel!;
    final human = p['human_mode'] == true;
    final forced = p['forced'] as int?;
    final live = List<Map<String, dynamic>>.from((p['live'] as List?) ?? const []);
    Map<String, dynamic>? liveOf(int idx) {
      for (final l in live) {
        if (_n(l['item']) == idx) return l;
      }
      return null;
    }
    final total = live.fold<int>(0, (a, l) => a + _n(l['staked']));
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x55FDE047))),
      child: Column(children: [
        Row(children: [
          const Text('لوحة المضيف', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
          const Spacer(),
          Text(human ? 'أنا أختار 🎙️' : 'بوت 🤖', style: const TextStyle(fontSize: 12)),
          Switch(
            value: human,
            onChanged: (v) async {
              try {
                await supa.rpc('farm_admin_mode', params: {'p_on': v});
                await _fetch();
              } catch (e) {
                if (mounted) toast(context, friendlyError(e));
              }
            },
          ),
        ]),
        if (human) ...[
          Text(forced == null ? 'لم تختر بعد (إن لم تختر يُسحب عشوائياً) — الرهانات الكلية: $total 💎' : 'اخترت العنصر وسيُسحب عند انتهاء الوقت',
              style: const TextStyle(fontSize: 11, color: Colors.white70)),
          const SizedBox(height: 6),
          SizedBox(
            height: 62,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final it in items)
                () {
                  final idx = _n(it['idx']);
                  final l = liveOf(idx);
                  final staked = _n(l?['staked']);
                  final payout = (staked * _n(it['mult']) * 0.9).floor();
                  final on = forced == idx;
                  return GestureDetector(
                    onTap: () async {
                      try {
                        await supa.rpc('farm_admin_pick', params: {'p_item': on ? null : idx});
                        await _fetch();
                      } catch (e) {
                        if (mounted) toast(context, friendlyError(e));
                      }
                    },
                    child: Container(
                      width: 78,
                      margin: const EdgeInsetsDirectional.only(end: 6),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: on ? const Color(0xFFFDE047) : const Color(0xFF3B2A7A),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text('${it['emoji']} ×${it['mult']}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: on ? Colors.black : Colors.white)),
                        Text('وُضع $staked', style: TextStyle(fontSize: 10, color: on ? Colors.black : Colors.white70)),
                        Text('يُدفع $payout', style: TextStyle(fontSize: 10, color: on ? Colors.black : const Color(0xFFFCA5A5))),
                      ]),
                    ),
                  );
                }(),
            ]),
          ),
        ],
      ]),
    );
  }

  Future<void> _board() async {
    Map<String, dynamic> b;
    try {
      b = Map<String, dynamic>.from(await supa.rpc('farm_board') as Map);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
      return;
    }
    if (!mounted) return;
    final items = List<Map<String, dynamic>>.from((_s?['items'] as List?) ?? const []);
    String emoji(int? r) => items.firstWhere((e) => _n(e['idx']) == r, orElse: () => {'emoji': '?'})['emoji'] as String;
    Widget row(Map<String, dynamic> x) {
      final net = _n(x['net']);
      final win = net > 0;
      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: x['me'] == true ? const Color(0x33FDE047) : Colors.white10,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Avatar(name: (x['name'] ?? '?') as String, url: x['avatar_url'] as String?, size: 34),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((x['name'] ?? '...') as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              Text('وضع ${x['staked']} · رفع ${x['paid']}', style: const TextStyle(fontSize: 11, color: Colors.white70)),
            ]),
          ),
          Text(win ? 'ربح +$net' : (net == 0 ? 'تعادل' : 'خسر $net'),
              style: TextStyle(fontWeight: FontWeight.w900, color: win ? const Color(0xFF4ADE80) : (net == 0 ? Colors.white70 : const Color(0xFFF87171)))),
        ]),
      );
    }
    final players = List<Map<String, dynamic>>.from((b['players'] as List?) ?? const []);
    final today = List<Map<String, dynamic>>.from((b['today'] as List?) ?? const []);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B0F4A),
      builder: (c) => DefaultTabController(
        length: 2,
        child: SizedBox(
          height: MediaQuery.of(c).size.height * 0.75,
          child: Column(children: [
            const SizedBox(height: 12),
            Text(b['round'] == null ? 'لا توجد جولات منتهية بعد' : 'الجولة ${b['round']} — الفائز ${emoji(b['result'] as int?)}',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            if (b['round'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('إجمالي الوضع ${b['total_staked']} · إجمالي الرفع ${b['total_paid']}', style: const TextStyle(fontSize: 12, color: Colors.white70)),
              ),
            const TabBar(tabs: [Tab(text: 'الجولة الأخيرة'), Tab(text: 'اليوم')]),
            Expanded(
              child: TabBarView(children: [
                players.isEmpty
                    ? const Center(child: Text('لم يلعب أحد'))
                    : ListView(padding: const EdgeInsets.all(12), children: [for (final x in players) row(x)]),
                today.isEmpty
                    ? const Center(child: Text('لا نتائج اليوم'))
                    : ListView(padding: const EdgeInsets.all(12), children: [for (final x in today) row(x)]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _help() => showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('طريقة اللعب'),
          content: const Text(
              '١) اختر مبلغ الرهان من الأسفل.\n'
              '٢) اضغط على الطعام نفسه: كل ضغطة ترمي المبلغ المختار عليه، وضغطتان تضاعفانه.\n'
              '٣) بعد انتهاء العدّاد يُسحب عنصر واحد، ومن راهن عليه يربح المبلغ × المضاعف المكتوب.\n'
              '٤) أقصى ما يمكنك تعبئته 6 عناصر من 8 في الجولة الواحدة.\n'
              '٥) زر «النتائج» يعرض كل لاعب: كم وضع وكم رفع وهل ربح أو خسر.\n'
              'إذا ظهرت شارة «المضيف يختار النتيجة» فالسحب في تلك الجولة يديره المضيف بنفسه وليس عشوائياً.\n'
              'العنصر ذو المضاعف الأعلى أندر ظهوراً.\n'
              'الجواهر تُخصم عند الرهان، والفوز يُضاف بعد السحب.'),
          actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('حسناً'))],
        ),
      );

  Widget _game(Map<String, dynamic> s) {
    final items = List<Map<String, dynamic>>.from(s['items'] as List);
    final mine = Map<String, dynamic>.from(s['my_bets'] as Map);
    final history = List<int>.from((s['history'] as List).map((e) => (e as num).toInt()));
    final closed = _left <= 2;
    final daily = _n(s['daily_limit']), staked = _n(s['today_staked']);
    int myBet(int idx) => _n(mine['$idx']) + (_extra[idx] ?? 0);
    return Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 14), child: Column(children: [
      Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
          child: Text('جولة ${s['round_id'] ?? '-'}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        ),
        if (s['human_mode'] == true)
          Container(
            margin: const EdgeInsetsDirectional.only(start: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: const Color(0x33FDE047), borderRadius: BorderRadius.circular(16)),
            child: const Text('🎙️ المضيف يختار النتيجة', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        const Spacer(),
        GestureDetector(
          onTap: _board,
          child: Container(
            margin: const EdgeInsetsDirectional.only(end: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: const Color(0xFF7C3AED), borderRadius: BorderRadius.circular(18)),
            child: const Text('النتائج 🏆', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
          ),
        ),
        GestureDetector(
          onTap: _help,
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Color(0xFFFDE047), shape: BoxShape.circle),
            child: const Text('؟', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900)),
          ),
        ),
      ]),
      if (_admin == true && _panel != null) _adminBar(items),
      const SizedBox(height: 8),
      // العجلة: 8 فقاعات حول دائرة العدّاد، والنقر على الفقاعة نفسها يرمي المبلغ
      Expanded(child: LayoutBuilder(builder: (ctx, c) {
        final w = math.min(c.maxWidth, c.maxHeight);
        final d = w * 0.27;
        final R = (w - d) / 2 - 2;
        final h = 2 * R + d + 4;
        final cx = w / 2, cy = h / 2;
        return Center(child: SizedBox(
          width: w,
          height: h,
          child: Stack(children: [
            Positioned(
              left: cx - R * 1.02,
              top: cy - R * 1.02,
              child: Container(
                width: R * 2.04,
                height: R * 2.04,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF7C3AED).withValues(alpha: 0.55), width: 10),
                ),
              ),
            ),
            Positioned(
              left: cx - R * 0.5,
              top: cy - R * 0.5,
              child: Container(
                width: R,
                height: R,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(colors: [Color(0xFFFDE047), Color(0xFFF59E0B)]),
                  border: Border.all(color: const Color(0xFFA855F7), width: 5),
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(closed ? 'جارٍ السحب' : 'الوقت المتبقي',
                      style: TextStyle(
                          fontSize: R * 0.11, fontWeight: FontWeight.w800, color: const Color(0xFF3B1D00))),
                  Text(closed ? '⏳' : '${_left.ceil()}',
                      style: TextStyle(
                          fontSize: R * 0.34, fontWeight: FontWeight.w900, color: const Color(0xFF3B1D00))),
                ]),
              ),
            ),
            for (var i = 0; i < items.length; i++)
              () {
                final a = -math.pi / 2 + i * 2 * math.pi / items.length;
                final it = items[i];
                final idx = _n(it['idx']);
                final lit = _flash != null ? _flash == idx : (closed && _spin == i);
                final bet = myBet(idx);
                return Positioned(
                  left: cx + R * math.cos(a) - d / 2,
                  top: cy + R * math.sin(a) - d / 2,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _tap(idx),
                    child: AnimatedScale(
                      scale: _pulse == idx ? 1.1 : 1,
                      duration: const Duration(milliseconds: 120),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: d,
                        height: d,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: lit
                                  ? const [Color(0xFFFDE047), Color(0xFFF59E0B)]
                                  : const [Color(0x33FFFFFF), Color(0xFFEC77C8)]),
                          border: Border.all(
                              color: lit ? Colors.white : Colors.white54, width: lit ? 3 : 1.5),
                          boxShadow: lit ? [const BoxShadow(color: Color(0xFFFDE047), blurRadius: 18)] : null,
                        ),
                        child: Stack(alignment: Alignment.center, children: [
                          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text(it['emoji'] as String, style: TextStyle(fontSize: d * 0.42)),
                            Text('×${it['mult']}',
                                style: TextStyle(
                                    fontSize: d * 0.17,
                                    fontWeight: FontWeight.w900,
                                    color: lit ? Colors.black : Colors.white)),
                          ]),
                          if (bet > 0)
                            Positioned(
                              bottom: -2,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                    color: const Color(0xFF4C1D95),
                                    border: Border.all(color: const Color(0xFFFDE047)),
                                    borderRadius: BorderRadius.circular(10)),
                                child: GemAmount(bet,
                                    size: 12,
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  ),
                );
              }(),
          ]),
        ));
      })),
      if (_banner != null)
        Container(
          padding: const EdgeInsets.all(10),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(14)),
          alignment: Alignment.center,
          child: Text(_banner!, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        ),
      // اختيار المبلغ
      Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
            color: Colors.black26, borderRadius: BorderRadius.circular(18)),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final v in _stakes)
              GestureDetector(
                onTap: () => setState(() => _stake = v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: _stake == v ? const Color(0xFFFDE047) : const Color(0xFF3B2A7A),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: _stake == v ? Colors.white : Colors.white24, width: _stake == v ? 2 : 1),
                  ),
                  child: GemAmount(v,
                      size: 18,
                      style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: _stake == v ? Colors.black : Colors.white)),
                ),
              ),
          ]),
          const SizedBox(height: 8),
          const Text('اختر المبلغ ثم اضغط على الطعام',
              style: TextStyle(fontSize: 12, color: Colors.white70)),
        ]),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              const Text('رصيدي', style: TextStyle(fontSize: 12, color: Colors.white70)),
              GemAmount(_gems, size: 20, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
            ]),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              const Text('رهانات اليوم', style: TextStyle(fontSize: 12, color: Colors.white70)),
              Text('$staked / $daily',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            ]),
          ),
        ),
      ]),
      const SizedBox(height: 10),
      // سجل النتائج
      Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Text('النتيجة', style: TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(width: 8),
          Expanded(
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final h in history)
                Container(
                  width: 38,
                  margin: const EdgeInsetsDirectional.only(end: 6),
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: Color(0x22FFFFFF), shape: BoxShape.circle),
                  child: Text(
                      items.firstWhere((e) => _n(e['idx']) == h, orElse: () => {'emoji': '?'})['emoji']
                          as String,
                      style: const TextStyle(fontSize: 20)),
                ),
            ]),
          ),
        ]),
      ),
    ]));
  }
}
