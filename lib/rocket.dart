import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'active_room.dart';
import 'fx_slots.dart';
import 'main.dart';
import 'screens/rooms_tab.dart' show openRoom;
import 'svga.dart';
import 'theme.dart';

/// موضع عنصر (نسب من 0 إلى 1 لعناصر الشارة، وبكسل لإزاحة الأيقونة) محفوظ في قاعدة البيانات.
class RocketTune {
  final double x, y, w, size;
  const RocketTune({this.x = 0.5, this.y = 0.5, this.w = 0.4, this.size = 14});
  RocketTune copy({double? x, double? y, double? w, double? size}) =>
      RocketTune(x: x ?? this.x, y: y ?? this.y, w: w ?? this.w, size: size ?? this.size);

  static final Map<String, RocketTune> _m = {};
  static final ValueNotifier<int> rev = ValueNotifier(0);

  static const _defaults = <String, RocketTune>{
    'avatar': RocketTune(x: 0.16, y: 0.55, w: 0.14),
    'name': RocketTune(x: 0.56, y: 0.46, w: 0.4, size: 12),
    'banner:home': RocketTune(x: 0.5, y: 0.14, w: 0.92),
    'banner:room': RocketTune(x: 0.5, y: 0.14, w: 0.92),
  };

  /// key مثل b1:name أو icon:room
  static RocketTune of(String key, {RocketTune? fallback}) {
    final m = _m[key];
    if (m != null) return m;
    if (fallback != null) return fallback;
    if (_defaults[key] != null) return _defaults[key]!;
    final part = key.contains(':') ? key.split(':').last : key;
    return _defaults[part] ?? const RocketTune();
  }

  static Future<void> load() async {
    try {
      final r = await supa.from('rocket_tune').select();
      _m.clear();
      for (final e in List<Map<String, dynamic>>.from(r)) {
        _m['${e['key']}'] = RocketTune(
            x: (e['x'] as num).toDouble(),
            y: (e['y'] as num).toDouble(),
            w: (e['w'] as num).toDouble(),
            size: (e['size'] as num).toDouble());
      }
      rev.value++;
    } catch (_) {}
  }
}

const kRocketColors = <Color>[Color(0xFF8B5CF6), Color(0xFFF97316), Color(0xFF38BDF8), Color(0xFF22C55E)];
const kRocketNames = ['الصاروخ السحري', 'الصاروخ الناري', 'الصاروخ الجليدي', 'صاروخ الطاقة'];

class Rockets {
  static final ValueNotifier<int> rev = ValueNotifier(0);
  static int level = 1, need = 2000, filled = 0;
  static List<Map<String, dynamic>> levels = [];
  static bool _started = false;
  static int _lastLaunch = -1;
  static final List<Map<String, dynamic>> _queue = [];
  static bool _showing = false;

  static String nameOf(int l) {
    for (final e in levels) {
      if ((e['level'] as num?)?.toInt() == l) return '${e['name']}';
    }
    return kRocketNames[(l - 1).clamp(0, 3)];
  }

  static Future<void> init() async {
    if (_started || supa.auth.currentUser == null) return;
    _started = true;
    RocketTune.load();
    try {
      final s = Map<String, dynamic>.from(await supa.rpc('rocket_state') as Map);
      levels = List<Map<String, dynamic>>.from((s['levels'] as List?) ?? const []);
      level = (s['level'] as num).toInt();
      need = (s['need'] as num).toInt();
      filled = (s['filled'] as num).toInt();
      rev.value++;
    } catch (_) {
      _started = false;
      return;
    }
    supa.from('rocket_rounds').stream(primaryKey: ['id']).eq('status', 'filling').listen((rows) {
      if (rows.isEmpty) return;
      rows.sort((a, b) => (b['id'] as num).compareTo(a['id'] as num));
      final r = rows.first;
      level = (r['level'] as num).toInt();
      need = (r['need'] as num).toInt();
      filled = (r['filled'] as num).toInt();
      rev.value++;
    }, onError: (_) {});
    supa.from('rocket_launches').stream(primaryKey: ['id']).order('id', ascending: false).limit(1).listen((rows) {
      if (rows.isEmpty) return;
      final l = rows.first;
      final id = (l['id'] as num).toInt();
      if (_lastLaunch < 0) {
        _lastLaunch = id; // أول قراءة = الوضع الحالي، لا نعرضه
        return;
      }
      if (id <= _lastLaunch) return;
      _lastLaunch = id;
      final at = DateTime.tryParse('${l['created_at']}');
      if (at != null && DateTime.now().toUtc().difference(at.toUtc()).inSeconds > 60) return;
      _queue.add(Map<String, dynamic>.from(l));
      _next();
    }, onError: (_) {});
  }

  /// تجربة الانطلاق على شاشة الأدمن فقط (بيانات وهمية، لا تُحفظ ولا تؤثر على أحد).
  static void preview(int lv) {
    if (_showing) return;
    _queue.add({
      'level': lv,
      'preview': true,
      'top': [
        for (var i = 1; i <= 3; i++) {'rank': i, 'name': 'الداعم $i', 'avatar_url': null, 'room_id': null},
      ],
    });
    _next();
  }

  static void _next() {
    if (_showing || _queue.isEmpty) return;
    final l = _queue.removeAt(0);
    final overlay = navKey.currentState?.overlay;
    final top = List<Map<String, dynamic>>.from((l['top'] as List?) ?? const []);
    if (overlay == null || top.isEmpty) {
      _next();
      return;
    }
    _showing = true;
    late OverlayEntry e;
    e = OverlayEntry(
        builder: (_) => _LaunchBanner(
              level: (l['level'] as num).toInt(),
              top: top,
              onClose: () {
                e.remove();
                _showing = false;
                if (l['preview'] != true) _showRewards(l);
                _next();
              },
            ));
    overlay.insert(e);
  }

  static void _showRewards(Map<String, dynamic> l) {
    final rw = l['rewards'];
    if (rw is! Map) return;
    final me = rw[myId];
    if (me is! Map) return;
    final refund = (me['refund'] as num?)?.toInt() ?? 0;
    final honor = (me['honor'] as num?)?.toInt() ?? 0;
    final ctx = navKey.currentContext;
    if (ctx == null || (refund <= 0 && honor <= 0)) return;
    final lv = (l['level'] as num).toInt();
    showDialog<void>(
      context: ctx,
      builder: (c) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kRocketColors[(lv - 1).clamp(0, 3)], const Color(0xFF1B1140)]),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('🚀', style: TextStyle(fontSize: 44)),
            const SizedBox(height: 6),
            Text('انطلق ${nameOf(lv)}!', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 12),
            if (refund > 0)
              Text('شكراً لدعمك! عاد إليك $refund 💎 (ربع ما دعمت به)',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.6)),
            if (honor > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('لقد زاد مستوى الشرف الخاص بك +$honor نقطة 🏅',
                    textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFDE047), fontWeight: FontWeight.w900, fontSize: 14, height: 1.6)),
              ),
            const SizedBox(height: 14),
            FilledButton(onPressed: () => Navigator.pop(c), child: const Text('رائع')),
          ]),
        ),
      ),
    );
  }
}

/// تكوين الشارة (الأسماء والصور فوق ملف الـSVGA) — يُستعمل في الإعلان وفي المحاكي.
class RocketBadge extends StatelessWidget {
  final int level;
  final double width;
  final String name;
  final String? avatarUrl;
  final Map<String, RocketTune>? tuneOverride;
  final String? selected;
  final void Function(String part, Offset frac)? onDrag;
  final void Function(String part)? onSelect;
  final VoidCallback? onTap;
  const RocketBadge({
    super.key,
    required this.level,
    required this.width,
    required this.name,
    this.avatarUrl,
    this.tuneOverride,
    this.selected,
    this.onDrag,
    this.onSelect,
    this.onTap,
  });

  RocketTune _t(String part) => tuneOverride?[part] ?? RocketTune.of('b$level:$part');

  @override
  Widget build(BuildContext context) {
    final slot = FxSlots.active('rocket:badge$level');
    final cw = (slot?.w ?? 400).toDouble(), ch = (slot?.h ?? 200).toDouble();
    final W = width, H = width * ch / cw, k = W / 400;
    final av = _t('avatar'), nm = _t('name');
    Widget drag(String part, Rect r, Widget child) => Positioned.fromRect(
          rect: r,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: onSelect == null ? null : (_) => onSelect!(part),
            onPanStart: onSelect == null ? null : (_) => onSelect!(part),
            onPanUpdate: onDrag == null ? null : (d) => onDrag!(part, Offset(d.delta.dx / W, d.delta.dy / H)),
            child: DecoratedBox(
              decoration: BoxDecoration(border: selected == part ? Border.all(color: const Color(0xFFFDE047), width: 2) : null),
              child: child,
            ),
          ),
        );
    final d = av.w * W;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
      width: W,
      height: H,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: IgnorePointer(
            child: slot?.url != null
                ? SvgaView(key: ValueKey(slot!.url), src: slot.url!, loop: true, maxDim: 512)
                : Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: LinearGradient(colors: [kRocketColors[(level - 1).clamp(0, 3)], const Color(0xFF1B1140)]),
                    ),
                    child: const Align(alignment: Alignment(0.85, 0), child: Text('🚀', style: TextStyle(fontSize: 54))),
                  ),
          ),
        ),
        drag('avatar', Rect.fromCenter(center: Offset(av.x * W, av.y * H), width: d, height: d),
            ClipOval(child: Avatar(name: name, url: avatarUrl, size: d))),
        drag(
            'name',
            Rect.fromCenter(center: Offset(nm.x * W, nm.y * H), width: nm.w * W, height: nm.size * k * 1.6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(name,
                  maxLines: 1,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: nm.size * k,
                    shadows: const [Shadow(color: Colors.black87, blurRadius: 4)],
                  )),
            )),
      ]),
    ));
  }
}

class _LaunchBanner extends StatefulWidget {
  final int level;
  final List<Map<String, dynamic>> top;
  final VoidCallback onClose;
  const _LaunchBanner({required this.level, required this.top, required this.onClose});
  @override
  State<_LaunchBanner> createState() => _LaunchBannerState();
}

class _LaunchBannerState extends State<_LaunchBanner> {
  int _i = 0;
  Timer? _t;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    final s = FxSlots.active('rocket:badge${widget.level}');
    if (s?.url != null) SvgaMovie.prefetch(s!.url!);
    _t = Timer.periodic(const Duration(milliseconds: 2800), (_) {
      if (!mounted) return;
      if (_i + 1 >= widget.top.length) {
        _close();
      } else {
        setState(() => _i++);
      }
    });
  }

  void _close() {
    if (_closed) return;
    _closed = true;
    _t?.cancel();
    widget.onClose();
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _enter(Map<String, dynamic> u) async {
    final roomId = u['room_id'];
    final ctx = navKey.currentContext;
    _close();
    if (roomId == null || ctx == null) return;
    try {
      final r = await supa.from('rooms').select().eq('id', roomId).eq('is_live', true).maybeSingle();
      if (r == null) {
        if (ctx.mounted) toast(ctx, 'هذا الروم مغلق الآن');
        return;
      }
      if (ctx.mounted) await openRoom(ctx, Map<String, dynamic>.from(r));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.top[_i];
    final sz = MediaQuery.sizeOf(context);
    final t = RocketTune.of(ActiveRoom.expanded.value ? 'banner:room' : 'banner:home');
    final slot = FxSlots.active('rocket:badge${widget.level}');
    final bw = t.w * sz.width;
    final bh = bw * (slot?.h ?? 200) / (slot?.w ?? 400);
    return Positioned(
      left: t.x * sz.width - bw / 2,
      top: t.y * sz.height - bh / 2,
      width: bw,
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: RocketBadge(
            key: ValueKey('${widget.level}-$_i'),
            level: widget.level,
            width: bw,
            name: '${u['name'] ?? ''}',
            avatarUrl: u['avatar_url'] as String?,
            onTap: () => _enter(u),
          ),
        ),
      ),
    );
  }
}

/// أيقونة الصاروخ المربعة (في الروم وواجهة التطبيق).
class RocketIcon extends StatelessWidget {
  final String where; // room | home
  final double size;
  const RocketIcon({super.key, this.where = 'room', this.size = 40});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([Rockets.rev, FxSlots.rev, RocketTune.rev]),
      builder: (_, __) {
        final t = RocketTune.of('icon:$where', fallback: RocketTune(x: 0, y: 0, w: 0, size: size));
        final s = FxSlots.active('rocket:icon${Rockets.level}');
        final col = kRocketColors[(Rockets.level - 1).clamp(0, 3)];
        final p = Rockets.need <= 0 ? 0.0 : (Rockets.filled / Rockets.need).clamp(0.0, 1.0);
        final sz = t.size <= 0 ? size : t.size;
        return Transform.translate(
          offset: Offset(t.x, t.y),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => showRocketSheet(context),
            child: Container(
              width: sz,
              height: sz,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1140),
                borderRadius: BorderRadius.circular(sz * 0.22),
                border: Border.all(color: col, width: 1.6),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(sz * 0.18),
                child: Stack(children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: s?.url != null
                          ? SvgaView(key: ValueKey(s!.url), src: s.url!, loop: true, maxDim: 256)
                          : const Center(child: Text('🚀', style: TextStyle(fontSize: 20))),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: LinearProgressIndicator(value: p, minHeight: 4, backgroundColor: Colors.black54, valueColor: AlwaysStoppedAnimation(col)),
                  ),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<void> showRocketSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1140),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _RocketSheet(),
    );

class _RocketSheet extends StatefulWidget {
  const _RocketSheet();
  @override
  State<_RocketSheet> createState() => _RocketSheetState();
}

class _RocketSheetState extends State<_RocketSheet> {
  Map<String, dynamic>? _s;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _load();
    _t = Timer.periodic(const Duration(seconds: 3), (_) => _load());
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = Map<String, dynamic>.from(await supa.rpc('rocket_state') as Map);
      if (mounted) setState(() => _s = s);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final h = MediaQuery.sizeOf(context).height * 0.8;
    if (s == null) {
      return SizedBox(height: h * 0.5, child: const Center(child: CircularProgressIndicator()));
    }
    final lv = (s['level'] as num).toInt();
    final need = (s['need'] as num).toInt(), filled = (s['filled'] as num).toInt();
    final col = kRocketColors[(lv - 1).clamp(0, 3)];
    final slot = FxSlots.active('rocket:icon$lv');
    final top = List<Map<String, dynamic>>.from((s['top'] as List?) ?? const []);
    return SizedBox(
      height: h,
      child: Column(children: [
        const SizedBox(height: 10),
        SizedBox(
          height: 110,
          child: slot?.url != null ? SvgaView(key: ValueKey(slot!.url), src: slot.url!, loop: true, maxDim: 384) : const Center(child: Text('🚀', style: TextStyle(fontSize: 70))),
        ),
        Text('${s['name']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 4),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(value: (filled / need).clamp(0.0, 1.0), minHeight: 14, backgroundColor: Colors.white12, valueColor: AlwaysStoppedAnimation(col)),
          ),
        ),
        Text('$filled / $need 💎 — تبقّى ${need - filled}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
        const SizedBox(height: 6),
        SizedBox(
          height: 30,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
            for (final l in List<Map<String, dynamic>>.from((s['levels'] as List?) ?? const []))
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: (l['level'] as num).toInt() == lv ? col : Colors.white12,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text('${l['name']} · ${l['need']}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 4),
          child: Text('كل هدية بالجواهر في أي روم تملأ الصاروخ. عند الانطلاق يعود لكل داعم ربع ما دعم به، وأصحاب المراكز الثلاثة الأولى تزداد نقاط شرفهم.',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.5)),
        ),
        const Divider(color: Colors.white12),
        Expanded(
          child: top.isEmpty
              ? const Center(child: Text('لا يوجد داعمون بعد — كن الأول!', style: TextStyle(color: Colors.white54)))
              : ListView(padding: const EdgeInsets.symmetric(horizontal: 14), children: [
                  for (final u in top)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                          color: u['user_id'] == myId ? const Color(0x33FDE047) : Colors.white10, borderRadius: BorderRadius.circular(12)),
                      child: Row(children: [
                        SizedBox(
                            width: 28,
                            child: Text('${u['rank']}',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: (u['rank'] as num) <= 3 ? const Color(0xFFFDE047) : Colors.white70))),
                        Avatar(name: '${u['name'] ?? '?'}', url: u['avatar_url'] as String?, size: 34),
                        const SizedBox(width: 8),
                        Expanded(child: Text('${u['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
                        Text('${u['gems']} 💎', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                      ]),
                    ),
                ]),
        ),
      ]),
    );
  }
}
