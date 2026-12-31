import 'dart:async';

import 'package:flutter/material.dart';

import 'entry_tune.dart';
import 'gifts.dart' show GiftAnim;
import 'main.dart';
import 'rocket.dart' show RocketTune;
import 'gift_sound.dart';
import 'svga.dart';
import 'theme.dart';
import 'widgets/net_image.dart';

/// عناصر غلاف الهدية القابلة للضبط.
const kGiftKeys = <String>['gift', 'from_av', 'to_av', 'from_nm', 'to_nm', 'line'];
const kGiftLabels = <String, String>{
  'gift': 'الهدية نفسها',
  'from_av': 'صورة المرسل',
  'to_av': 'صورة المستقبل',
  'from_nm': 'اسم المرسل',
  'to_nm': 'اسم المستقبل',
  'line': 'سطر «أرسل … إلى …»',
};

/// ضبط عنصر داخل غلاف هدية. x,y مركز العنصر كنسبة من لوحة الـSVGA (للهدية نفسها: نسبة من الشاشة)،
/// w العرض كنسبة من عرض اللوحة (للهدية نفسها: مقياس التكبير)، size حجم الخط كنسبة من عرض اللوحة.
class GiftTune {
  final double x, y, w, size;
  final bool on;
  const GiftTune({this.x = 0.5, this.y = 0.5, this.w = 0.2, this.size = 0.04, this.on = true});
  GiftTune copy({double? x, double? y, double? w, double? size, bool? on}) =>
      GiftTune(x: x ?? this.x, y: y ?? this.y, w: w ?? this.w, size: size ?? this.size, on: on ?? this.on);

  static const defaults = <String, GiftTune>{
    'gift': GiftTune(x: 0.5, y: 0.5, w: 1.0, size: 0, on: true),
    'from_av': GiftTune(x: 0.2, y: 0.78, w: 0.16, on: false),
    'to_av': GiftTune(x: 0.8, y: 0.78, w: 0.16, on: false),
    'from_nm': GiftTune(x: 0.2, y: 0.87, w: 0.3, size: 0.04, on: false),
    'to_nm': GiftTune(x: 0.8, y: 0.87, w: 0.3, size: 0.04, on: false),
    'line': GiftTune(x: 0.5, y: 0.14, w: 0.9, size: 0.045, on: true),
  };

  static final Map<String, Map<String, GiftTune>> _m = {};

  static GiftTune of(String giftId, String key) => _m[giftId]?[key] ?? defaults[key] ?? const GiftTune();
  static bool isTuned(String giftId) => (_m[giftId] ?? const {}).isNotEmpty;

  static Future<void> load() async {
    try {
      final r = await supa.from('gift_tune').select();
      _m.clear();
      for (final e in List<Map<String, dynamic>>.from(r)) {
        (_m['${e['gift_id']}'] ??= {})['${e['key']}'] = GiftTune(
            x: (e['x'] as num).toDouble(),
            y: (e['y'] as num).toDouble(),
            w: (e['w'] as num).toDouble(),
            size: (e['size'] as num).toDouble(),
            on: e['enabled'] != false);
      }
    } catch (_) {}
  }

  static Future<void> save(String giftId, Map<String, GiftTune> all) async {
    for (final e in all.entries) {
      final t = e.value;
      await supa.rpc('gift_tune_set',
          params: {'p_gift': giftId, 'p_key': e.key, 'p_x': t.x, 'p_y': t.y, 'p_w': t.w, 'p_size': t.size, 'p_on': t.on});
    }
    _m[giftId] = Map<String, GiftTune>.from(all);
  }

  static Future<void> reset(String giftId) async {
    await supa.rpc('gift_tune_reset', params: {'p_gift': giftId});
    _m.remove(giftId);
  }
}

/// كتالوج الهدايا (مرة واحدة) ليعرف الروم هل للهدية حركة وأين تظهر.
class GiftCatalog {
  static final Map<String, Map<String, dynamic>> _m = {};
  static bool loaded = false;

  static Map<String, dynamic>? of(String? id) => id == null ? null : _m[id];
  static List<Map<String, dynamic>> get all => _m.values.toList();

  static Future<void> load({bool force = false}) async {
    if (loaded && !force) return;
    try {
      final r = await supa.from('gifts').select('id,name,price,currency,emoji,image_url,svga_url,draft_svga,sound_url,show_room,show_home,sort,active').order('sort');
      _m.clear();
      for (final e in List<Map<String, dynamic>>.from(r)) {
        _m['${e['id']}'] = e;
      }
      loaded = true;
    } catch (_) {}
  }
}

/// غلاف الهدية: حركة SVGA وفوقها صورتا المرسل والمستقبل واسماهما وسطر النص، كلها بنسب من لوحة الحركة.
class GiftStageView extends StatelessWidget {
  final Map<String, dynamic> gift;
  final String fromName, toName;
  final String? fromAvatar, toAvatar;
  final GiftTune Function(String key) tune;
  final bool loop;
  final int replay;
  final VoidCallback? onDone;
  final String? selected;
  final bool bounds;
  final void Function(Rect canvas)? onCanvas;
  final bool status; // للاستوديو
  final VoidCallback? onReady;
  final bool sound; // الصوت المدمج داخل ملف SVGA

  const GiftStageView({
    super.key,
    required this.gift,
    required this.fromName,
    required this.toName,
    this.fromAvatar,
    this.toAvatar,
    required this.tune,
    this.loop = false,
    this.replay = 0,
    this.onDone,
    this.selected,
    this.bounds = false,
    this.onCanvas,
    this.status = false,
    this.onReady,
    this.sound = false,
  });

  Widget _avatar(Rect r, String key, String name, String? url) {
    final t = tune(key);
    if (!t.on) return const SizedBox.shrink();
    final d = t.w * r.width;
    final box = Positioned(
      left: r.left + t.x * r.width - d / 2,
      top: r.top + t.y * r.height - d / 2,
      width: d,
      height: d,
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: (d * 0.05).clamp(1.5, 4.0))),
          child: ClipOval(
            child: (url != null && url.startsWith('http'))
                ? NetImage(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _letter(name, d))
                : _letter(name, d),
          ),
        ),
      ),
    );
    return box;
  }

  Widget _letter(String name, double d) => Container(
        color: const Color(0xFF6D4AF0),
        alignment: Alignment.center,
        child: Text(name.isEmpty ? '?' : name.characters.first,
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: d * 0.45, decoration: TextDecoration.none)),
      );

  Positioned _frame(Rect r, String key) {
    final t = tune(key);
    final isAv = key.endsWith('_av');
    final bw = isAv ? t.w * r.width : t.w * r.width;
    final bh = isAv ? bw : t.size * r.width * 1.9;
    return Positioned(
      left: r.left + t.x * r.width - bw / 2,
      top: r.top + t.y * r.height - bh / 2,
      width: bw,
      height: bh,
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: selected == key ? const Color(0xFF22D3EE) : Colors.white38, width: selected == key ? 2 : 1),
          ),
        ),
      ),
    );
  }

  Positioned _overlay(Rect r) {
    onCanvas?.call(r);
    final gname = '${gift['name'] ?? ''}';
    final line = 'أرسل $fromName $gname إلى $toName';
    EntryTune et(String k) {
      final t = tune(k);
      return EntryTune(x: t.x, y: t.y, w: t.w, size: t.size);
    }

    return Positioned.fill(
      child: Stack(clipBehavior: Clip.none, children: [
        _avatar(r, 'from_av', fromName, fromAvatar),
        _avatar(r, 'to_av', toName, toAvatar),
        if (tune('from_nm').on) entryNameOverlay(r, et('from_nm'), fromName),
        if (tune('to_nm').on) entryNameOverlay(r, et('to_nm'), toName),
        if (tune('line').on) entryNameOverlay(r, et('line'), line),
        if (bounds)
          for (final k in kGiftKeys)
            if (k != 'gift' && tune(k).on) _frame(r, k),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final svga = (gift['svga_url'] ?? '') as String;
    final g = tune('gift');
    return LayoutBuilder(builder: (context, bc) {
      final W = bc.maxWidth, H = bc.maxHeight;
      final Widget body = svga.isNotEmpty
          ? SvgaView(
              key: ValueKey('$svga|$replay'),
              src: svga,
              loop: loop,
              onDone: onDone,
              overlay: _overlay,
              status: status,
              onReady: onReady,
              sound: sound,
            )
          : Stack(children: [
              Positioned.fill(child: GiftAnim(key: ValueKey('f$replay'), image: gift['image_url'] as String?, emoji: (gift['emoji'] as String?) ?? '🎁', loop: loop, onDone: onDone)),
              _overlay(Rect.fromCenter(center: Offset(W / 2, H / 2), width: W < H ? W : H, height: W < H ? W : H)),
            ]);
      return ClipRect(
        child: Transform.translate(
          offset: Offset((g.x - 0.5) * W, (g.y - 0.5) * H),
          child: Transform.scale(scale: g.w <= 0 ? 1 : g.w, child: SizedBox(width: W, height: H, child: body)),
        ),
      );
    });
  }
}

/// عنصر في طابور الهدايا المتحركة داخل الروم.
class GiftPlay {
  final Map<String, dynamic> gift;
  final String fromName, toName;
  final String? fromAvatar, toAvatar;
  final int total;
  GiftPlay(this.gift, this.fromName, this.toName, this.fromAvatar, this.toAvatar, this.total);
}

/// طبقة الروم: تعرض الهدايا المتحركة بالدور، الأغلى أولاً.
class GiftStagePlayer extends StatefulWidget {
  const GiftStagePlayer({super.key});
  @override
  State<GiftStagePlayer> createState() => GiftStagePlayerState();
}

class GiftStagePlayerState extends State<GiftStagePlayer> {
  final List<GiftPlay> _q = [];
  GiftPlay? _cur;
  Timer? _start, _guard;

  void enqueue(GiftPlay p) {
    _q.add(p);
    _q.sort((a, b) => b.total.compareTo(a.total));
    if (_cur == null) {
      _start?.cancel();
      _start = Timer(const Duration(milliseconds: 250), _next);
    }
  }

  bool _loading = false;
  GiftSound? _sound;

  /// نحمّل الحركة قبل عرضها حتى لا يضيع وقت العرض في التنزيل.
  Future<void> _next() async {
    _guard?.cancel();
    if (!mounted || _loading) return;
    setState(() => _cur = null);
    // الصوت يكمل حتى نهايته ولو انتهت الحركة؛ يُقطع فقط عند بدء هدية أخرى
    if (_q.isEmpty) return;
    _loading = true;
    final p = _q.removeAt(0);
    final u = '${p.gift['svga_url'] ?? ''}';
    _sound?.dispose();
    final snd = _sound = GiftSound();
    // الحركة والصوت يُجهَّزان معاً قبل الظهور
    final wait = <Future<void>>[snd.prepare('${p.gift['sound_url'] ?? ''}')];
    if (u.isNotEmpty) {
      wait.add(SvgaMovie.load(u).timeout(const Duration(seconds: 25)).then((_) {}, onError: (_) {}));
    }
    await Future.wait(wait);
    _loading = false;
    if (!mounted) return;
    setState(() => _cur = p);
    _guard = Timer(const Duration(seconds: 14), _next);
  }

  @override
  void dispose() {
    _start?.cancel();
    _guard?.cancel();
    _sound?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _cur;
    if (c == null) return const SizedBox.shrink();
    final id = '${c.gift['id']}';
    return Positioned.fill(
      child: IgnorePointer(
        child: GiftStageView(
          key: ObjectKey(c),
          gift: c.gift,
          fromName: c.fromName,
          toName: c.toName,
          fromAvatar: c.fromAvatar,
          toAvatar: c.toAvatar,
          tune: (k) => GiftTune.of(id, k),
          onDone: _next,
          onReady: () => _sound?.play(),
          sound: '${c.gift['sound_url'] ?? ''}'.isEmpty,
        ),
      ),
    );
  }
}

/// شريط الترند في واجهة الرومات: يظهر عند إرسال هدية مفعّل لها «ترند في الواجهة».
class GiftTrendBanner extends StatefulWidget {
  const GiftTrendBanner({super.key});
  @override
  State<GiftTrendBanner> createState() => _GiftTrendBannerState();
}

class _GiftTrendBannerState extends State<GiftTrendBanner> {
  StreamSubscription? _sub;
  int _last = -1;
  Map<String, dynamic>? _cur;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    GiftCatalog.load();
    _sub = supa.from('gift_broadcasts').stream(primaryKey: ['id']).order('id', ascending: false).limit(5).listen((rows) {
      if (!mounted || rows.isEmpty) return;
      final maxId = rows.map((r) => (r['id'] as num).toInt()).reduce((a, b) => a > b ? a : b);
      if (_last == -1) {
        _last = maxId;
        return;
      }
      final fresh = rows.where((r) => (r['id'] as num).toInt() > _last && r['gift_id'] != null).toList();
      _last = maxId > _last ? maxId : _last;
      if (fresh.isEmpty) return;
      fresh.sort((a, b) => (b['gems'] as num).compareTo(a['gems'] as num));
      setState(() => _cur = fresh.first);
      _t?.cancel();
      _t = Timer(const Duration(seconds: 8), () {
        if (mounted) setState(() => _cur = null);
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = _cur;
    final row = r == null ? null : GiftCatalog.of('${r['gift_id']}');
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      child: (r == null)
          ? const SizedBox(width: double.infinity)
          : Container(
              margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFDE68A), Color(0xFFFB923C), Color(0xFFEF4444)]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(children: [
                SizedBox(
                  width: 34,
                  height: 34,
                  child: (row?['image_url'] is String && (row!['image_url'] as String).startsWith('http'))
                      ? NetImage(row['image_url'] as String, errorBuilder: (_, __, ___) => Text((row['emoji'] as String?) ?? '🎁', style: const TextStyle(fontSize: 24)))
                      : Center(child: Text((row?['emoji'] as String?) ?? '🎁', style: const TextStyle(fontSize: 24))),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${r['from_name']} أرسل ${row?['name'] ?? 'هدية'} إلى ${r['to_name']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13, shadows: [Shadow(blurRadius: 4, color: Colors.black54)])),
                ),
              ]),
            ),
    );
  }
}

/// شارات الهدايا في الملف الشخصي: لكل نوع هدية استلمها المستخدم وبلغ فيها مستوى.
class GiftBadgesStrip extends StatefulWidget {
  final String userId;
  const GiftBadgesStrip({super.key, required this.userId});
  @override
  State<GiftBadgesStrip> createState() => _GiftBadgesStripState();
}

class _GiftBadgesStripState extends State<GiftBadgesStrip> {
  List<Map<String, dynamic>> _b = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('user_gift_badges', params: {'p_user': widget.userId}) as List;
      if (mounted) setState(() => _b = List<Map<String, dynamic>>.from(r));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_b.isEmpty) return const SizedBox.shrink();
    final size = RocketTune.of('giftbadge:profile', fallback: const RocketTune(x: 0, y: 0, w: 0, size: 28)).size;
    const tierCols = [Color(0xFFCD7F32), Color(0xFFC0C0C0), Color(0xFFF5C76A), Color(0xFF7DD3FC), Color(0xFFC084FC)];
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final b in _b)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => AlertDialog(
              title: Text('${b['name']}', textAlign: TextAlign.center),
              content: Text('استلم ${b['qty']} من هذه الهدية\nالمستوى ${b['tier']}', textAlign: TextAlign.center),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                width: size,
                height: size,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(color: tierCols[((b['tier'] as num).toInt() - 1).clamp(0, 4)], width: 2),
                ),
                child: (b['image_url'] is String && (b['image_url'] as String).startsWith('http'))
                    ? NetImage(b['image_url'] as String, errorBuilder: (_, __, ___) => Text((b['emoji'] as String?) ?? '🎁', textAlign: TextAlign.center))
                    : Center(child: Text((b['emoji'] as String?) ?? '🎁', style: TextStyle(fontSize: size * 0.55))),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(color: tierCols[((b['tier'] as num).toInt() - 1).clamp(0, 4)], borderRadius: BorderRadius.circular(8)),
                  child: Text('${b['tier']}', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.black87, decoration: TextDecoration.none)),
                ),
              ),
            ]),
          ),
        ),
    ]);
  }
}
