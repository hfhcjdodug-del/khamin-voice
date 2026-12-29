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
  String? _ev; // حدث الجولة الأخيرة: pizza | salad
  int _evMult = 0;
  int _evRound = 0;
  Timer? _evTimer;
  Map<String, int>? _res; // نتيجة آخر جولة للاعب: العنصر الفائز، ما وضعه، وما ربحه
  int _spin = 0;
  final Map<int, int> _extra = {}; // رهانات لم يؤكدها الخادم بعد
  int _inflight = 0;
  int _betSeq = 0;
  bool _errShown = false;
  Future<void> _q = Future.value();
  int? _pulse;
  Timer? _bannerTimer;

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
    _evTimer?.cancel();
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
          _res = st == 0 ? null : {'item': (s['last_result'] as num?)?.toInt() ?? -1, 'staked': st, 'pay': pay, 'bonus': _n(s['last_bonus'])};
          _ev = s['last_event'] as String?;
          _evMult = _n(s['last_bonus_mult']);
          _evRound = lastRound ?? 0;
          _evTimer?.cancel();
          if (_ev != null) {
            _evTimer = Timer(const Duration(seconds: 4), () {
              if (mounted) setState(() => _ev = null);
            });
          }
          _bannerTimer?.cancel();
          _bannerTimer = Timer(const Duration(seconds: 6), () {
            if (mounted) setState(() {
                  _flash = null;
                  _res = null;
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
      backgroundColor: const Color(0xFF3B0FB0),
      body: s == null
          ? Center(
              child: _error != null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('تعذّر التحميل\n$_error', textAlign: TextAlign.center))
                  : const CircularProgressIndicator(color: C.pink))
          : s['enabled'] != true
              ? const Center(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('اللعبة متوقفة حالياً', style: TextStyle(fontSize: 18))))
              : _game(s),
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
              '🍕 في كل جولة فرصة أن تضرب البيتزا: من فاز بعنصر لحوم يربح مكافأة إضافية بمضاعف البيتزا. 🥗 وفرصة أن تضرب السلطة: من فاز بخضار يربح مكافأة بمضاعف السلطة. الأرقام مكتوبة تحت الأيقونتين.\n'
              'قد تتكرر النتائج من النوع نفسه في جولات متتالية.\n'
              '٥) زر «النتائج» يعرض كل لاعب: كم وضع وكم رفع وهل ربح أو خسر.\n'
              'إذا ظهرت شارة «المضيف يختار النتيجة» فالسحب في تلك الجولة يديره المضيف بنفسه وليس عشوائياً.\n'
              'العنصر ذو المضاعف الأعلى أندر ظهوراً.\n'
              'الجواهر تُخصم عند الرهان، والفوز يُضاف بعد السحب.'),
          actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('حسناً'))],
        ),
      );

  // إحداثيات العجلة داخل صورة الخلفية (852×1846): مراكز الخانات الثمانية بالترتيب مع عقارب الساعة من أعلى اليسار
  static const _bgW = 852.0, _bgH = 1846.0, _panelTop = 1245.0;
  static const _slots = <Offset>[
    Offset(303, 478), Offset(549, 480), Offset(675, 654), Offset(656, 843),
    Offset(520, 973), Offset(332, 973), Offset(197, 843), Offset(171, 656),
  ];
  // العنصر الموجود في كل خانة (رقم العنصر في الخادم)
  static const _slotItem = <int>[0, 4, 2, 7, 5, 1, 3, 6];
  static const _timerC = Offset(426, 718);

  Widget _chipBtn(String label, VoidCallback onTap, {bool gold = false}) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: gold ? const [Color(0xFFFDE68A), Color(0xFFF59E0B)] : const [Color(0xFFA78BFA), Color(0xFF7C3AED)]),
            borderRadius: BorderRadius.circular(17),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))],
          ),
          child: Text(label, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: gold ? const Color(0xFF451A03) : Colors.white)),
        ),
      );

  Widget _game(Map<String, dynamic> s) {
    final items = List<Map<String, dynamic>>.from(s['items'] as List);
    final mine = Map<String, dynamic>.from(s['my_bets'] as Map);
    final history = List<int>.from((s['history'] as List).map((e) => (e as num).toInt()));
    final closed = _left <= 2;
    final daily = _n(s['daily_limit']), staked = _n(s['today_staked']);
    int myBet(int idx) => _n(mine['$idx']) + (_extra[idx] ?? 0);
    Map<String, dynamic>? itemOf(int idx) {
      for (final e in items) {
        if (_n(e['idx']) == idx) return e;
      }
      return null;
    }

    return LayoutBuilder(builder: (ctx, c) {
      final W = c.maxWidth, H = c.maxHeight;
      final k = math.max(W / _bgW, H / _bgH); // تغطية الشاشة، مع تثبيت الأعلى
      final ox = (W - _bgW * k) / 2;
      Offset P(Offset o) => Offset(ox + o.dx * k, o.dy * k);
      final top = MediaQuery.paddingOf(ctx).top;
      final panelY = _panelTop * k;

      Widget tile(int slot) {
        final idx = _slotItem[slot];
        final it = itemOf(idx);
        if (it == null) return const SizedBox.shrink();
        final cpt = P(_slots[slot]);
        final bet = myBet(idx);
        final lit = _flash != null ? _flash == idx : (closed && _spin == slot);
        final evGlow = _ev == 'pizza' ? idx >= 4 : (_ev == 'salad' ? idx <= 3 : false);
        final picked = bet > 0 || lit;
        final tw = 235 * k; // عرض لوحة البطاقة (مع الإضاءة)
        final food = 118 * k;
        return Positioned(
          left: cpt.dx - tw / 2,
          top: cpt.dy + 12 * k - tw / 2,
          width: tw,
          height: tw,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _tap(idx),
            child: AnimatedScale(
              scale: _pulse == idx ? 1.1 : (lit ? 1.08 : 1),
              duration: const Duration(milliseconds: 120),
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: (lit || evGlow) ? BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: (evGlow && !lit ? (_ev == 'pizza' ? const Color(0xFFFB923C) : const Color(0xFF4ADE80)) : const Color(0xFFFDE047)).withValues(alpha: 0.9), blurRadius: 28 * k * 2)]) : const BoxDecoration(),
                    child: Image.asset(picked ? 'assets/farm/tile_sel.webp' : 'assets/farm/tile.webp', fit: BoxFit.contain),
                  ),
                ),
                Positioned(
                  left: (tw - food) / 2,
                  top: tw / 2 - 18 * k - food / 2,
                  width: food,
                  height: food,
                  child: Image.asset('assets/farm/f$idx.webp', fit: BoxFit.contain),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: tw / 2 + 64 * k - 13 * k,
                  height: 26 * k,
                  child: FittedBox(
                    child: Text('×${it['mult']}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20, shadows: [Shadow(color: Color(0xFF1E3A8A), blurRadius: 3)])),
                  ),
                ),
                if (bet > 0)
                  Positioned(
                    top: tw * 0.16,
                    right: tw * 0.12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)]),
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 4)],
                      ),
                      child: Text('$bet', style: const TextStyle(color: Color(0xFF451A03), fontSize: 12, fontWeight: FontWeight.w900)),
                    ),
                  ),
              ]),
            ),
          ),
        );
      }

      final tc = P(_timerC);
      final tdia = 270 * k;
      return Stack(children: [
        Positioned(left: ox, top: 0, width: _bgW * k, height: _bgH * k, child: Image.asset('assets/farm/bg.webp', fit: BoxFit.fill)),
        // الجزء السفلي إن كانت الشاشة أطول من الصورة
        if (_bgH * k < H) Positioned(left: 0, right: 0, top: _bgH * k - 1, bottom: 0, child: const ColoredBox(color: Color(0xFF4B12C4))),
        for (var i = 0; i < _slots.length; i++) tile(i),
        Positioned(
          left: tc.dx - tdia * 460 / 320 / 2,
          top: tc.dy - tdia * 460 / 320 / 2,
          width: tdia * 460 / 320,
          height: tdia * 460 / 320,
          child: IgnorePointer(
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(child: Image.asset('assets/farm/timer.webp', fit: BoxFit.contain)),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text(closed ? 'جارٍ السحب' : 'الوقت', style: TextStyle(fontSize: 14 * k * 2.2, fontWeight: FontWeight.w800, color: const Color(0xFF3B0764))),
                Text(closed ? '⏳' : '${_left.ceil()}', style: TextStyle(fontSize: 46 * k * 2.2, height: 1.0, fontWeight: FontWeight.w900, color: const Color(0xFF7C2D12))),
              ]),
            ]),
          ),
        ),
        // أيقونتا الحدثين في الزاويتين (القواعد المعلنة)
        for (final e in [('salad', Offset(70, 1105), 'للخضار ×${_n(s['salad_mult']) == 0 ? 4 : _n(s['salad_mult'])}'), ('pizza', Offset(782, 1105), 'للّحوم ×${_n(s['pizza_mult']) == 0 ? 10 : _n(s['pizza_mult'])}')])
          Positioned(
            left: P(e.$2).dx - 48 * k * 1.0 - 8,
            top: P(e.$2).dy - 50 * k,
            width: 96 * k + 16,
            child: IgnorePointer(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Image.asset('assets/farm/${e.$1}.webp', width: 96 * k, height: 90 * k, fit: BoxFit.contain),
                Text(e.$3, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Colors.black87, blurRadius: 4)])),
              ]),
            ),
          ),
        // ضربة البيتزا / السلطة
        if (_ev != null)
          Positioned.fill(
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                key: ValueKey('ev$_evRound'),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1100),
                curve: Curves.elasticOut,
                builder: (_, v, __) => Opacity(
                  opacity: v.clamp(0.0, 1.0),
                  child: Stack(alignment: Alignment.center, children: [
                    Container(color: Colors.black.withValues(alpha: 0.35 * v.clamp(0.0, 1.0))),
                    Container(
                      width: 330 * v,
                      height: 330 * v,
                      decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [(_ev == 'pizza' ? const Color(0xFFFBBF24) : const Color(0xFF4ADE80)).withValues(alpha: 0.65), Colors.transparent])),
                    ),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Transform.scale(scale: 0.4 + 0.6 * v, child: Image.asset('assets/farm/${_ev == 'pizza' ? 'pizza' : 'salad'}.webp', width: 200, height: 200, fit: BoxFit.contain)),
                      Text(_ev == 'pizza' ? 'ضربت البيتزا! 🍕' : 'ضربت السلطة! 🥗',
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Color(0xFFFDE047), shadows: [Shadow(color: Colors.black, blurRadius: 8)])),
                      Text(_ev == 'pizza' ? 'مكافأة ×$_evMult على اللحوم الفائزة' : 'مكافأة ×$_evMult على الخضار الفائزة',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        // الشريط العلوي
        Positioned(
          left: 8,
          right: 8,
          top: top + 4,
          child: Row(children: [
            GestureDetector(
              onTap: () => Navigator.maybePop(context),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white12, border: Border.all(color: Colors.white70, width: 2)),
                child: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
              ),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('جولة ${s['round_id'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, shadows: [Shadow(color: Colors.black87, blurRadius: 4)])),
              if (s['human_mode'] == true)
                const Text('🎙️ المضيف يختار النتيجة', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFFFDE047), shadows: [Shadow(color: Colors.black87, blurRadius: 4)])),
            ]),
            const Spacer(),
            _chipBtn('النتائج 🏆', _board),
            const SizedBox(width: 6),
            _chipBtn('؟', _help, gold: true),
          ]),
        ),
        if (_res != null)
          Positioned(
            left: W / 2 - 125,
            top: tc.dy - 105,
            width: 250,
            child: IgnorePointer(
              child: Builder(builder: (_) {
                final r = _res!;
                final win = r['pay']! > 0;
                final it = itemOf(r['item']!);
                final nm = (it?['name'] ?? '') as String;
                return Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: win ? const [Color(0xFF5B21B6), Color(0xFF1E1B4B)] : const [Color(0xFF312E81), Color(0xFF1E1B4B)]),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: win ? const Color(0xFFFDE047) : Colors.white38, width: win ? 3 : 1.5),
                    boxShadow: [BoxShadow(color: win ? const Color(0xAAFBBF24) : Colors.black54, blurRadius: 30)],
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(win ? '🎉 مبروك! ربحت' : 'لم تربح هذه الجولة',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: win ? 20 : 16, color: win ? const Color(0xFFFDE047) : Colors.white)),
                    const SizedBox(height: 6),
                    if (r['item']! >= 0 && r['item']! <= 7) Image.asset('assets/farm/f${r['item']}.webp', width: 96, height: 96),
                    Text('الفائز: $nm${it == null ? '' : '  ×${it['mult']}'}',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Colors.white)),
                    const SizedBox(height: 8),
                    if (win) ...[
                      GemAmount(r['pay']!, size: 30, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 30, color: Color(0xFF4ADE80))),
                      const SizedBox(height: 2),
                      Text('رهانك ${r['staked']}', style: const TextStyle(fontSize: 12, color: Colors.white70)),
                      if (r['bonus']! > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text('منها مكافأة ${_ev == 'salad' || (_evMult > 0 && r['item']! <= 3) ? 'السلطة 🥗' : 'البيتزا 🍕'} +${r['bonus']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFFFDE047))),
                        ),
                    ] else
                      Text('وضعت ${r['staked']} على عناصر أخرى', style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ]),
                );
              }),
            ),
          ),
        // لوحة التحكم السفلية
        Positioned(
          left: 0,
          right: 0,
          top: panelY + 4,
          bottom: 0,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final v in _stakes)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _stake = v),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          height: 40,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: _stake == v ? const [Color(0xFFFDE68A), Color(0xFFF59E0B)] : const [Color(0xFF38BDF8), Color(0xFF1D4ED8)]),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _stake == v ? const Color(0xFFFFF7D6) : const Color(0xFF7DD3FC), width: _stake == v ? 2 : 1.5),
                            boxShadow: _stake == v ? const [BoxShadow(color: Color(0xAAFBBF24), blurRadius: 10)] : null,
                          ),
                          child: FittedBox(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text('$v', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: _stake == v ? const Color(0xFF451A03) : Colors.white)),
                            ),
                          ),
                        ),
                      ),
                    ),
                ]),
                const SizedBox(height: 4),
                const Text('اختر مقدار الرهان ثم اضغط على الطعام (حتى 6 عناصر)', style: TextStyle(fontSize: 11, color: Colors.white70)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)]),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [BoxShadow(color: Color(0xFFB45309), offset: Offset(0, 3))],
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Text('رصيدي', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF451A03))),
                        GemAmount(_gems, size: 18, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF451A03))),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(color: const Color(0xFF4C1D95), border: Border.all(color: const Color(0xFF8B5CF6), width: 1.5), borderRadius: BorderRadius.circular(16)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Text('رهانات اليوم', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFDDD6FE))),
                        Text('$staked / $daily', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      ]),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(color: const Color(0xCC0B1530), border: Border.all(color: const Color(0xFF6366F1), width: 1.5), borderRadius: BorderRadius.circular(24)),
                  child: Row(children: [
                    const Text('النتيجة', style: TextStyle(color: Color(0xFFFDE68A), fontWeight: FontWeight.w900, fontSize: 12)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ListView(scrollDirection: Axis.horizontal, children: [
                        for (final h in history)
                          Container(
                            width: 36,
                            height: 36,
                            margin: const EdgeInsetsDirectional.only(end: 6),
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(color: Color(0x22FFFFFF), shape: BoxShape.circle),
                            child: h >= 0 && h <= 7 ? Image.asset('assets/farm/f$h.webp', width: 26, height: 26) : const Text('?'),
                          ),
                      ]),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ]);
    });
  }
}
