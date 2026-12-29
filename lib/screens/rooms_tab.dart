import '../widgets/net_image.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../active_room.dart';
import '../rocket.dart';
import '../main.dart';
import '../room_look.dart';
import '../songs.dart';
import '../theme.dart';
import 'banners.dart';
import 'family_screen.dart';
import 'friends_tab.dart';
import 'leaderboard_screen.dart';
import 'games_tab.dart';
import 'profile_screen.dart';
import 'search_screen.dart';

/// يسأل عن كلمة سر الروم المقفلة. يرجع true إذا سُمح بالدخول.
Future<bool> _askRoomPassword(BuildContext context, String roomId) async {
  final ctrl = TextEditingController();
  String? err;
  bool busy = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: const Text('الروم مقفلة 🔒'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('اكتب كلمة السر للدخول'),
          const SizedBox(height: 8),
          TextField(
            controller: ctrl,
            autofocus: true,
            obscureText: true,
            maxLength: 16,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(counterText: '', errorText: err),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(
            onPressed: busy
                ? null
                : () async {
                    setS(() => busy = true);
                    try {
                      final res = await supa.rpc('join_room_with_password',
                          params: {'p_room': roomId, 'p_pass': ctrl.text});
                      if (res == 'ok') {
                        if (c.mounted) Navigator.pop(c, true);
                        return;
                      }
                      setS(() {
                        busy = false;
                        if (res == 'blocked') {
                          err = 'محاولات كثيرة، انتظر 10 دقائق';
                        } else {
                          final n = res.toString().split(':').last;
                          err = 'كلمة السر خطأ (متبقي $n محاولات)';
                        }
                      });
                    } catch (e) {
                      setS(() {
                        busy = false;
                        err = friendlyError(e);
                      });
                    }
                  },
            child: const Text('دخول'),
          ),
        ],
      ),
    ),
  );
  return ok == true;
}

Future<void> openRoom(BuildContext context, Map<String, dynamic> r) async {
  if (r['host_id'] != myId) {
    try {
      final can = await supa.rpc('can_enter_room', params: {'p_room': r['id']});
      if (can == false) {
        var fam = r['family_id'];
        if (fam == null) {
          try {
            final row = await supa.from('rooms').select('family_id').eq('id', r['id']).maybeSingle();
            fam = row?['family_id'];
          } catch (_) {}
        }
        if (fam != null) {
          // غرفة عائلة: الدخول كضيف ضمن سعة مستوى نشاط العائلة
          try {
            await supa.rpc('join_family_room', params: {'p_family': fam});
          } catch (e) {
            final s = '$e';
            if (context.mounted) {
              toast(context, s.contains('room full') ? 'غرفة العائلة ممتلئة حسب مستوى نشاطها' : s.contains('suspended') ? 'العائلة موقوفة' : 'تعذر دخول غرفة العائلة');
            }
            return;
          }
        } else {
          if (!context.mounted) return;
          if (!await _askRoomPassword(context, r['id'] as String)) return;
        }
      }
    } catch (_) {
      // قاعدة قديمة بلا v13: نكمل كالسابق
    }
  }
  if (!context.mounted) return;
  // نرجع للشاشة الرئيسية (فوقها تُعرض الغرفة) ثم نفتح الغرفة
  Navigator.of(context).popUntil((r) => r.isFirst);
  await ActiveRoom.open(ActiveRoomData(
    roomId: r['id'] as String,
    title: r['title'] as String,
    topic: (r['topic'] ?? '') as String,
    isHost: r['host_id'] == myId,
    hostId: r['host_id'] as String?,
    hostAvatar: r['host_avatar'] as String?,
  ));
}

/// نافذة إنشاء غرفة جديدة ثم الدخول إليها (تُستعمل من زر المايك الأوسط أيضاً).
Future<void> createRoomFlow(BuildContext context) async {
  // مالك العائلة أو مشرفها: غرفته هي غرفة العائلة المتقدمة (فيها زر + والمايك والحشد)
  try {
    final fr = await supa.rpc('open_family_room');
    final fm = Map<String, dynamic>.from(fr as Map);
    if (!context.mounted) return;
    await openRoom(context, fm);
    return;
  } catch (_) {
    // لا عائلة أو لست مالكاً/مشرفاً: نكمل بالغرفة العادية
  }
  if (!context.mounted) return;
  // غرفتي المحفوظة: آخر غرفة أنشأتها (الاسم والموضوع والخلفية) تُفتح مباشرة بلا سؤال.
  Map<String, dynamic>? saved;
  try {
    final r = await supa
        .from('rooms')
        .select()
        .eq('host_id', myId)
        .isFilter('family_id', null)
        .order('created_at', ascending: false)
        .limit(1);
    final l = List<Map<String, dynamic>>.from(r);
    if (l.isNotEmpty && ((l.first['title'] ?? '') as String).trim().length >= 2) saved = l.first;
  } catch (_) {}
  if (!context.mounted) return;
  if (saved != null) {
    // غرفتي واحدة ثابتة: نعيد فتح نفس الغرفة (بأعضائها وإعداداتها) بدل إنشاء غرفة جديدة كل مرة
    try {
      final back = await supa.rpc('reopen_my_room');
      if (back is Map) {
        if (!context.mounted) return;
        await openRoom(context, Map<String, dynamic>.from(back));
        return;
      }
    } catch (_) {}
    try {
      final ins = <String, dynamic>{
        'title': saved['title'],
        'topic': saved['topic'] ?? '',
        'host_id': myId,
      };
      for (final k in ['bg_preset', 'bg_url', 'mic_skin', 'mic_skin_url', 'mic_count']) {
        if (saved[k] != null) ins[k] = saved[k];
      }
      final row = await supa.from('rooms').insert(ins).select().single();
      if (!context.mounted) return;
      await openRoom(context, Map<String, dynamic>.from(row));
      return;
    } catch (_) {
      // فشل النسخ (عمود ناقص مثلاً): نرجع للنافذة العادية
    }
  }
  if (!context.mounted) return;
  final title = TextEditingController();
  final topic = TextEditingController();
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.of(c).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('غرفة جديدة', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        TextField(
          controller: title,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'اسم الغرفة'),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: topic,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'موضوع النقاش (اختياري)'),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: GradButton(
            label: 'ابدأ الغرفة',
            icon: Icons.mic_rounded,
            onPressed: () => Navigator.pop(c, true),
          ),
        ),
      ]),
    ),
  );
  if (ok != true || !context.mounted) return;
  final t = title.text.trim();
  if (t.length < 2) {
    toast(context, 'اسم الغرفة قصير جداً');
    return;
  }
  try {
    final row = await supa
        .from('rooms')
        .insert({'title': t, 'topic': topic.text.trim(), 'host_id': myId})
        .select()
        .single();
    if (!context.mounted) return;
    await openRoom(context, Map<String, dynamic>.from(row));
  } catch (e) {
    if (context.mounted) toast(context, 'تعذّر إنشاء الغرفة: ${friendlyError(e)}');
  }
}

class RoomsTab extends StatefulWidget {
  final bool active;
  final List<Map<String, dynamic>>? seed; // للاختبار فقط
  const RoomsTab({super.key, this.active = true, this.seed});

  @override
  State<RoomsTab> createState() => _RoomsTabState();
}

const _rInk = Color(0xFF1F1B2E);
const _rSub = Color(0xFF9AA0AE);
const _rViolet = Color(0xFF7C3AED);

class _RoomsTabState extends State<RoomsTab> {
  List<Map<String, dynamic>> _rooms = [];
  bool _loading = true;
  String? _error;
  Timer? _timer;
  String _cat = 'all';
  bool get _friendsOnly => _cat == 'friends';
  List<Map<String, dynamic>> _wealth = [];
  String _wealthPeriod = 'day';
  _Frames _frames = const _Frames();

  @override
  void initState() {
    super.initState();
    if (widget.seed != null) {
      _rooms = widget.seed!;
      _loading = false;
      return;
    }
    _load();
    _loadWealth();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (widget.active) _load(silent: true);
    });
  }

  @override
  void didUpdateWidget(covariant RoomsTab old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      _load(silent: true);
      _loadFrames();
      _loadWealth();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadFrames() async {
    try {
      final r = await supa.from('app_settings').select().inFilter('key', ['room_frame_big', 'room_frame_small']);
      String? v(String k) {
        for (final m in r as List) {
          if (m['key'] == k && (m['value'] as String).isNotEmpty) return m['value'] as String;
        }
        return null;
      }

      if (mounted) setState(() => _frames = _Frames(big: v('room_frame_big'), small: v('room_frame_small')));
    } catch (_) {}
  }

  Future<void> _loadWealth() async {
    return; // شريط الثروة محذوف من الرئيسية
    // ignore: dead_code
    try {
      var r = List<Map<String, dynamic>>.from(await supa.rpc('wealth_top', params: {'p_period': 'day'}) as List);
      var per = 'day';
      if (r.isEmpty) {
        r = List<Map<String, dynamic>>.from(await supa.rpc('wealth_top', params: {'p_period': 'all'}) as List);
        per = 'all';
      }
      if (mounted) {
        setState(() {
          _wealth = r;
          _wealthPeriod = per;
        });
      }
    } catch (_) {}
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) _loadFrames();
    try {
      List<Map<String, dynamic>> rows;
      try {
        final r = await supa.rpc('list_rooms_v2');
        rows = List<Map<String, dynamic>>.from(r as List);
      } catch (_) {
        // قاعدة بلا v15: نستعمل القائمة القديمة (الترند القديم يُعدّ ترند)
        final r = await supa.rpc('list_rooms');
        rows = [
          for (final m in List<Map<String, dynamic>>.from(r as List))
            {...m, 'week_support': m['trending'] == true ? ((m['support'] as num?)?.toInt() ?? 1) : 0}
        ];
      }
      try {
        final t = await supa.from('rooms').select('id, tag').eq('is_live', true);
        final tm = {for (final m in t as List) m['id']: m['tag']};
        for (final r in rows) {
          r['tag'] = tm[r['id']];
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _rooms = rows;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!silent) _error = friendlyError(e);
      });
    }
  }

  Future<void> _open(Map<String, dynamic> r) async {
    await openRoom(context, r);
    if (mounted) _load(silent: true);
  }

  int _n(Map<String, dynamic> r, String k) => (r[k] as num?)?.toInt() ?? 0;

  List<Map<String, dynamic>> get _base {
    final l = List<Map<String, dynamic>>.of(_rooms);
    if (_friendsOnly) {
      l.removeWhere((r) => _n(r, 'friends') == 0);
    } else if (_cat == 'trend') {
      l.removeWhere((r) => _n(r, 'week_support') <= 0);
    } else if (_cat != 'all') {
      l.removeWhere((r) => (r['tag'] ?? 'لعبة') != _cat);
    }
    return l;
  }

  /// الترند: كل غرفة لها دعم هذا الأسبوع، مرتبة بالدعم، حتى 9 غرف.
  List<Map<String, dynamic>> get _trend {
    final l = _base.where((r) => _n(r, 'week_support') > 0).toList()
      ..sort((a, b) => _n(b, 'week_support').compareTo(_n(a, 'week_support')));
    return l.take(9).toList();
  }

  Widget _headerBtn(IconData i, String tip, VoidCallback f) => IconButton(
        tooltip: tip,
        onPressed: f,
        icon: Icon(i, color: Colors.white),
      );

  Widget _wealthBar() {
    Map<String, dynamic>? at(int rank) {
      for (final w in _wealth) {
        if ((w['rank'] as num?)?.toInt() == rank) return w;
      }
      return null;
    }

    Widget one(int rank) {
      final w = at(rank);
      if (w == null) return const SizedBox(width: 62);
      final first = rank == 1;
      final size = first ? 58.0 : 46.0;
      final col = rank == 1 ? const Color(0xFFFBBF24) : (rank == 2 ? const Color(0xFF93C5FD) : const Color(0xFFFDBA74));
      final gems = (w['gems'] as num?)?.toInt() ?? 0;
      return GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: w['user_id'] as String))),
        child: SizedBox(
          width: 66,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(shape: BoxShape.circle, color: col),
                child: ClipOval(child: Avatar(name: (w['name'] ?? '?') as String, url: w['avatar_url'] as String?, size: size)),
              ),
              if (first) const Positioned(top: -13, child: Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFD75E), size: 24)),
              PositionedDirectional(
                  end: -2,
                  bottom: -2,
                  child: CircleAvatar(
                      radius: 9,
                      backgroundColor: col,
                      child: Text('$rank', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF4A2A0A))))),
            ]),
            const SizedBox(height: 3),
            Text('${w['name'] ?? ''}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
            Text(_fmt(gems), style: const TextStyle(color: Color(0xFFFFD75E), fontSize: 10, fontWeight: FontWeight.w800)),
          ]),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(colors: [Color(0xFF7A2A12), Color(0xFFB8501B), Color(0xFF7A2A12)]),
        border: Border.all(color: const Color(0xFFFFD75E).withValues(alpha: 0.5)),
      ),
      child: Row(children: [
        Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.diamond_rounded, color: Color(0xFFFFD75E), size: 34),
          const Text('الثروة', style: TextStyle(color: Color(0xFFFFE9A8), fontSize: 15, fontWeight: FontWeight.w900)),
          Text(_wealthPeriod == 'day' ? 'اليوم' : 'الإجمالي', style: const TextStyle(color: Colors.white70, fontSize: 10)),
        ]),
        const Spacer(),
        one(3),
        const SizedBox(width: 6),
        one(1),
        const SizedBox(width: 6),
        one(2),
        const Spacer(),
      ]),
    );
  }

  static const _cats = <(String, String)>[
    ('all', 'الكل'),
    ('trend', 'ترند'),
    ('friends', 'أصدقائي'),
    ('مسابقة', 'مسابقة'),
    ('لعبة', 'لعبة'),
    ('عائلة', 'عائلة'),
    ('أصدقاء', 'أصدقاء'),
    ('موسيقى', 'موسيقى'),
    ('كرة القدم', 'كرة القدم'),
    ('لودو', 'لودو'),
    ('القرآن', 'القرآن'),
    ('الأخرى', 'الأخرى'),
  ];

  Widget _topBtn(IconData i, String tip, VoidCallback f, {bool on = false}) => IconButton(
        tooltip: tip,
        onPressed: f,
        icon: Icon(i, color: on ? const Color(0xFFFDE68A) : const Color(0xFF4A3BB5), size: 25),
      );

  Widget _catBar() => SizedBox(
        height: 46,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => Scaffold(
                            appBar: AppBar(title: const Text('الألعاب', style: TextStyle(fontWeight: FontWeight.w800))),
                            body: const GamesTab(active: true),
                          ))),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFF472B6), Color(0xFF8B5CF6)]),
                        borderRadius: BorderRadius.circular(16)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.sports_esports_rounded, color: Colors.white, size: 18),
                      SizedBox(width: 5),
                      Text('الألعاب', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                    ]),
                  ),
                ),
              ),
            ),
            for (final c in _cats)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _cat = c.$1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                    Text(c.$2,
                        style: TextStyle(
                            fontSize: _cat == c.$1 ? 19 : 16,
                            fontWeight: _cat == c.$1 ? FontWeight.w900 : FontWeight.w600,
                            color: _cat == c.$1 ? _rInk : const Color(0xFF9AA0AE))),
                    const SizedBox(height: 3),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: _cat == c.$1 ? 20 : 0,
                      height: 3,
                      decoration: BoxDecoration(color: const Color(0xFFB45309), borderRadius: BorderRadius.circular(2)),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(children: [
        Container(
          padding: EdgeInsets.fromLTRB(14, top + 6, 6, 2),
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFEDE7FF), Colors.white]),
          ),
          child: Row(children: [
            const Text('غرفة', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: _rInk)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(color: const Color(0xFFE8FBEF), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                const Icon(Icons.circle, size: 7, color: Color(0xFF22C55E)),
                const SizedBox(width: 4),
                Text('${_rooms.length} مباشرة', style: const TextStyle(fontSize: 11, color: Color(0xFF15803D), fontWeight: FontWeight.w800)),
              ]),
            ),
            const Spacer(),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: RocketIcon(where: 'home', size: 34)),
            _topBtn(Icons.library_music_rounded, 'الأغاني',
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SongsScreen()))),
            _topBtn(Icons.history_rounded, 'الرومات السابقة', () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const RecentRoomsScreen()));
              if (mounted) _load(silent: true);
            }),
            _topBtn(Icons.search_rounded, 'بحث', () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen()));
              if (mounted) _load(silent: true);
            }),
          ]),
        ),
        _catBar(),
        Expanded(
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: _rInk),
            child: RefreshIndicator(
              onRefresh: () async {
                await _load();
                await _loadWealth();
              },
              child: _loading
                  ? const _RoomsSkeleton()
                  : _error != null
                      ? ListView(children: [
                          const SizedBox(height: 100),
                          Center(
                              child: Text('تعذّر تحميل الغرف\n$_error', textAlign: TextAlign.center, style: const TextStyle(color: _rSub))),
                          const SizedBox(height: 12),
                          Center(
                              child: OutlinedButton(
                                  onPressed: () {
                                    setState(() => _loading = true);
                                    _load();
                                  },
                                  child: const Text('إعادة المحاولة'))),
                        ])
                      : _body(),
            ),
          ),
        ),
      ]),
    );
  }

  /// ترتيب العرض: الترند أولاً (حسب الدعم) ثم باقي الغرف حسب عدد المستمعين.
  List<Map<String, dynamic>> get _ordered {
    final t = _trend;
    final ids = {for (final r in t) r['id']};
    final rest = _base.where((r) => !ids.contains(r['id'])).toList()
      ..sort((a, b) => _n(b, 'listeners').compareTo(_n(a, 'listeners')));
    return [...t, ...rest];
  }

  Widget _card(List<Map<String, dynamic>> all, int i, {bool big = false}) {
    final r = all[i];
    final trending = _n(r, 'week_support') > 0;
    return _CoverCard(
      room: r,
      big: big,
      frame: trending ? (big ? _frames.big : _frames.small) : null,
      onTap: () => _open(r),
    );
  }

  Widget _quickCards() {
    Widget card(String t, String sub, List<Color> g, IconData ic, VoidCallback f, {Color fg = Colors.white}) => Expanded(
          child: GestureDetector(
            onTap: f,
            child: Container(
              height: 74,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: g, begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [BoxShadow(color: g.last.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Stack(children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: fg)),
                  const SizedBox(height: 2),
                  Text(sub, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg.withValues(alpha: 0.85))),
                ]),
                PositionedDirectional(end: 0, bottom: 0, child: Icon(ic, size: 26, color: fg.withValues(alpha: 0.7))),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        card('الأصدقاء', 'تعرّف وتواصل', const [Color(0xFFFF9ACB), Color(0xFFFF6FA8)], Icons.people_alt_rounded,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FriendsTab(active: true)))),
        const SizedBox(width: 8),
        card('العائلات', 'ترتيب وغرف', const [Color(0xFFFFD36B), Color(0xFFFFA928)], Icons.shield_rounded,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilyScreen())), fg: const Color(0xFF4A2C00)),
        const SizedBox(width: 8),
        card('الترتيب', 'الأغنى والأنشط', const [Color(0xFF46D6B5), Color(0xFF1FA89A)], Icons.leaderboard_rounded,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaderboardScreen()))),
      ]),
    );
  }

  Widget _body() {
    final all = _ordered;
    const g = 8.0;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth - 24; // هوامش 12 من الجانبين
      final cell = (w - 2 * g) / 3;
      final bigSize = cell * 2 + g;
      final rows = <Widget>[];
      rows.add(const BannerCarousel());
      rows.add(_quickCards());
      if (all.isNotEmpty) {
        if (all.length >= 3) {
          rows.add(SizedBox(
            height: bigSize,
            child: Row(children: [
              SizedBox(width: bigSize, child: _card(all, 0, big: true)),
              const SizedBox(width: g),
              Expanded(
                child: Column(children: [
                  SizedBox(height: cell, child: _card(all, 1)),
                  const SizedBox(height: g),
                  SizedBox(height: cell, child: _card(all, 2)),
                ]),
              ),
            ]),
          ));
        }
        final from = all.length >= 3 ? 3 : 0;
        if (all.length > from) {
          if (from == 3) rows.add(const SizedBox(height: g));
          rows.add(GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: g,
            crossAxisSpacing: g,
            childAspectRatio: 1,
            children: [for (var i = from; i < all.length; i++) _card(all, i)],
          ));
        }
      } else {
        rows.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(children: [
            const Icon(Icons.mic_none_rounded, size: 72, color: Color(0xFFD4D4E0)),
            const SizedBox(height: 12),
            Text(
                _friendsOnly
                    ? 'لا يوجد أصدقاء لك داخل الغرف الآن'
                    : (_cat == 'all' ? 'لا توجد غرف مباشرة الآن\nكن أول من يبدأ غرفة!' : 'لا توجد غرف في هذا التصنيف الآن'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: _rSub, fontSize: 16)),
          ]),
        ));
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 120),
        children: rows,
      );
    });
  }
}

String _fmt(num n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}

Widget _roomBg(Map<String, dynamic> r, {double dim = 0.25}) =>
    RoomBackground(preset: r['bg_preset'] as String?, url: r['bg_url'] as String?, dim: dim);

Widget _lockBadge(Map<String, dynamic> r) => r['locked'] == true
    ? const Padding(
        padding: EdgeInsetsDirectional.only(end: 4),
        child: Icon(Icons.lock_rounded, size: 14, color: Color(0xFFFDE68A)))
    : const SizedBox.shrink();


class _Frames {
  final String? big;
  final String? small;
  const _Frames({this.big, this.small});
}

/// بطاقة غرفة: صورة صاحب الغرفة كغلاف كامل + عدد المستمعين + الاسم + إطار الترند (إن وُجد).
class _CoverCard extends StatelessWidget {
  final Map<String, dynamic> room;
  final VoidCallback onTap;
  final String? frame; // رابط الإطار (للترند فقط)
  final bool big;
  const _CoverCard(
      {required this.room, required this.onTap, this.frame, this.big = false});

  @override
  Widget build(BuildContext context) {
    final listeners = (room['listeners'] as num?)?.toInt() ?? 0;
    final name = (room['host_name'] ?? '?') as String;
    final avatar = room['host_avatar'] as String?;
    final title = (room['title'] ?? '') as String;
    return GestureDetector(
      onTap: onTap,
      child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(big ? 16 : 12),
          child: Stack(fit: StackFit.expand, children: [
            _roomBg(room, dim: 0.1),
            if (avatar != null && avatar.isNotEmpty)
              NetImage(avatar,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Center(
                      child: Text(name.isEmpty ? '?' : name.characters.first,
                          style: const TextStyle(fontSize: 40, color: Colors.white54))))
            else
              Center(
                  child: Text(name.isEmpty ? '?' : name.characters.first,
                      style: TextStyle(fontSize: big ? 90 : 40, color: Colors.white54))),
            // تظليل سفلي لقراءة الاسم
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: big ? 90 : 60,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0xCC000000), Color(0x00000000)]),
                ),
              ),
            ),
            Positioned(
              top: big ? 12 : 8,
              left: big ? 14 : 9,
              child: Text('$listeners',
                  style: TextStyle(
                      fontSize: big ? 20 : 14,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      shadows: const [Shadow(blurRadius: 4, color: Colors.black87)])),
            ),
            PositionedDirectional(
              bottom: big ? 12 : 8,
              start: big ? 14 : 9,
              end: big ? 14 : 9,
              child: Row(children: [
                _lockBadge(room),
                Expanded(
                  child: Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: big ? 18 : 12,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          shadows: const [Shadow(blurRadius: 4, color: Colors.black87)])),
                ),
              ]),
            ),
          ]),
        ),
        if (frame != null && frame!.isNotEmpty)
          IgnorePointer(
            child: NetImage(frame!, fit: BoxFit.fill, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          ),
      ]),
    );
  }
}

class RoomCard extends StatelessWidget {
  final Map<String, dynamic> room;
  final VoidCallback onTap;
  final int? rank;
  const RoomCard({super.key, required this.room, required this.onTap, this.rank});

  @override
  Widget build(BuildContext context) {
    final title = room['title'] as String;
    final topic = (room['topic'] ?? '') as String;
    final seated = (room['seated'] as num?)?.toInt() ?? 0;
    final friends = (room['friends'] as num?)?.toInt() ?? 0;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 142,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: C.violet.withValues(alpha: 0.45)),
          boxShadow: [BoxShadow(color: C.violet.withValues(alpha: 0.18), blurRadius: 18)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: Stack(fit: StackFit.expand, children: [
            RoomBackground(
                preset: room['bg_preset'] as String?, url: room['bg_url'] as String?, dim: 0.15),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (room['trending'] == true)
                    Container(
                      margin: const EdgeInsetsDirectional.only(end: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFFF97316), Color(0xFFEF4444)]),
                          borderRadius: BorderRadius.circular(12)),
                      child: Text(
                          rank == null
                              ? '🔥 ترند'
                              : '${rank == 1 ? '🥇' : (rank == 2 ? '🥈' : '🥉')} المركز $rank',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                    ),
                  Avatar(
                      name: (room['host_name'] ?? '?') as String,
                      url: room['host_avatar'] as String?,
                      size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        if (room['locked'] == true)
                          const Padding(
                            padding: EdgeInsetsDirectional.only(end: 4),
                            child: Icon(Icons.lock_rounded, size: 15, color: Color(0xFFFDE68A)),
                          ),
                        Expanded(
                          child: Text(title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                        ),
                      ]),
                      Text(
                          topic.isEmpty
                              ? 'المضيف: ${room['host_name']}'
                              : '$topic · ${room['host_name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    ]),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black38,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: const [
                      Icon(Icons.graphic_eq_rounded, size: 13, color: C.green),
                      SizedBox(width: 4),
                      Text('الآن', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ]),
                const Spacer(),
                Row(children: [
                  for (var i = 0; i < 9; i++)
                    Container(
                      width: 9,
                      height: 9,
                      margin: const EdgeInsetsDirectional.only(end: 4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < seated ? C.pink : Colors.white24,
                      ),
                    ),
                  const SizedBox(width: 8),
                  const Icon(Icons.people_alt_rounded, size: 16, color: Colors.white70),
                  const SizedBox(width: 4),
                  Text('${room['listeners']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  if (friends > 0) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.favorite_rounded, size: 14, color: C.pink),
                    Text(' $friends', style: const TextStyle(fontSize: 12)),
                  ],
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 7),
                    decoration: BoxDecoration(
                      gradient: brandGradient,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Text('انضم', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}


/// الرومات السابقة: أصحاب الرومات الذين دخلت عندهم، مع حالة الروم الآن.
class RecentRoomsScreen extends StatefulWidget {
  const RecentRoomsScreen({super.key});

  @override
  State<RecentRoomsScreen> createState() => _RecentRoomsScreenState();
}

class _RecentRoomsScreenState extends State<RecentRoomsScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('my_recent_rooms');
      if (mounted) {
        setState(() {
          _rows = List<Map<String, dynamic>>.from(r as List);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        toast(context, friendlyError(e));
      }
    }
  }

  Future<void> _open(Map<String, dynamic> r) async {
    final id = r['live_room_id'] as String?;
    if (id == null) {
      toast(context, 'هذا الروم غير مفتوح الآن');
      return;
    }
    await openRoom(context, {
      'id': id,
      'title': r['live_title'] ?? r['room_title'],
      'topic': r['live_topic'] ?? '',
      'host_id': r['host_id'],
    });
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الرومات السابقة', style: TextStyle(fontWeight: FontWeight.w800))),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : _rows.isEmpty
              ? const Center(
                  child: Text('لم تدخل أي روم بعد',
                      style: TextStyle(color: C.inkSoft, fontSize: 16)))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: _rows.length,
                  itemBuilder: (_, i) {
                    final r = _rows[i];
                    final live = r['live_room_id'] != null;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GlassCard(
                        onTap: () => _open(r),
                        child: Row(children: [
                          Avatar(name: (r['host_name'] ?? '?') as String, url: r['host_avatar'] as String?, size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                if (r['locked'] == true)
                                  const Padding(
                                    padding: EdgeInsetsDirectional.only(end: 4),
                                    child: Icon(Icons.lock_rounded, size: 14, color: Color(0xFFFDE68A)),
                                  ),
                                Expanded(
                                  child: Text((r['live_title'] ?? r['room_title']) as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w800)),
                                ),
                              ]),
                              Text('المضيف: ${r['host_name']}',
                                  style: const TextStyle(color: C.inkSoft, fontSize: 12)),
                            ]),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: live ? const Color(0x3334D399) : const Color(0x14000000),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(live ? 'مباشر الآن' : 'غير مفتوح',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: live ? C.green : C.inkSoft)),
                          ),
                        ]),
                      ),
                    );
                  },
                ),
    );
  }
}

/// هيكل تحميل فوري بنفس شكل الصفحة (بانر + ثلاثة أزرار + شبكة غرف) بدل دائرة التحميل.
class _RoomsSkeleton extends StatefulWidget {
  const _RoomsSkeleton();
  @override
  State<_RoomsSkeleton> createState() => _RoomsSkeletonState();
}

class _RoomsSkeletonState extends State<_RoomsSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _box(double? h, {double r = 16}) => Container(
        height: h,
        decoration: BoxDecoration(color: const Color(0xFFF1EEFB), borderRadius: BorderRadius.circular(r)),
      );

  @override
  Widget build(BuildContext context) {
    const g = 8.0;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth - 24;
      final cell = (w - 2 * g) / 3;
      return FadeTransition(
        opacity: Tween(begin: 0.55, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
          children: [
            AspectRatio(aspectRatio: 9 / 4, child: _box(null, r: 18)),
            const SizedBox(height: 10),
            Row(children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: g),
                Expanded(child: _box(74, r: 18)),
              ]
            ]),
            const SizedBox(height: 10),
            SizedBox(
              height: cell * 2 + g,
              child: Row(children: [
                SizedBox(width: cell * 2 + g, child: _box(null)),
                const SizedBox(width: g),
                Expanded(
                  child: Column(children: [
                    SizedBox(height: cell, child: _box(null)),
                    const SizedBox(height: g),
                    SizedBox(height: cell, child: _box(null)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: g),
            for (var r = 0; r < 2; r++) ...[
              SizedBox(
                height: cell,
                child: Row(children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: g),
                    Expanded(child: _box(null)),
                  ]
                ]),
              ),
              const SizedBox(height: g),
            ],
          ],
        ),
      );
    });
  }
}
