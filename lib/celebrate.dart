import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'honor.dart';
import 'main.dart';
import 'screens/vip_tools.dart' show VipTitleImage;
import 'super_admin.dart';
import 'svga.dart';
import 'widgets/net_image.dart';

/// أنماط التهنئة (تُضبط من استوديو التهنئة).
class CelebrateStyles {
  static Map<String, Map<String, dynamic>> m = {};

  static Future<void> load() async {
    try {
      final r = List<Map<String, dynamic>>.from(await supa.from('celebrate_styles').select().order('sort'));
      m = {for (final e in r) '${e['kind']}': e};
    } catch (_) {}
  }
}

/// مواضع العناصر الافتراضية: x,y نسبة من لوحة الحركة، s قطر الصورة أو حجم الخط نسبة من العرض.
const Map<String, List<double>> kCelebrateDefaults = {
  'av': [0.5, 0.2, 0.26],
  'ic': [0.5, 0.5, 0.22],
  'nm': [0.5, 0.73, 0.062],
  'tx': [0.5, 0.86, 0.046],
};

const Map<String, String> kCelebrateLabels = {'av': 'صورة الحساب', 'ic': 'الشارة', 'nm': 'الاسم', 'tx': 'النص'};

List<double> celebrateTune(Map<String, dynamic>? tune, String k) {
  final v = tune?[k];
  if (v is List && v.length == 3) return [for (final x in v) (x as num).toDouble()];
  return kCelebrateDefaults[k]!;
}

String celebrateValue(String kind, int value, String? label) {
  if (kind == 'honor') {
    final i = value.clamp(0, 39);
    return '${kHonorTiers[i ~/ 4].name} ${const ['I', 'II', 'III', 'IV'][i % 4]}';
  }
  if (kind == 'farm') return fmtNum(value);
  if (kind == 'badge') return label ?? '';
  return '$value';
}

String celebrateFill(String template, Map<String, dynamic> d) => template
    .replaceAll('{name}', '${d['user_name'] ?? ''}')
    .replaceAll('{value}', celebrateValue('${d['kind']}', (d['value'] as num?)?.toInt() ?? 0, d['label'] as String?));

Color _hex(String? s) {
  final v = int.tryParse((s ?? '').replaceAll('#', ''), radix: 16);
  return v == null ? Colors.white : Color(0xFF000000 | v);
}

/// بطاقة التهنئة: إطار متحرك (SVGA) أو تصميم مدمج، وفوقه صورة الحساب والشارة والاسم والنص.
class CelebrationView extends StatelessWidget {
  final Map<String, dynamic> style, data;
  final bool private;
  final String? animUrl;
  final Map<String, dynamic>? tune;
  final String? selected;
  final void Function(Rect canvas)? onCanvas;
  const CelebrationView({super.key, required this.style, required this.data, required this.private, this.animUrl, this.tune, this.selected, this.onCanvas});

  Widget _icon(double d) {
    final kind = '${data['kind']}';
    final v = (data['value'] as num?)?.toInt() ?? 0;
    if (kind == 'honor') return HonorBadge(idx: v.clamp(0, 39), size: d);
    if (kind.startsWith('vip') && v >= 3) return VipTitleImage(level: v.clamp(3, 6), height: d);
    if (kind == 'super') return SizedBox(width: d, height: d, child: const SvgaView(src: kSuperTitleSrc, loop: true));
    if (kind == 'level') {
      return Container(
        width: d,
        height: d,
        alignment: Alignment.center,
        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFFBBF24), Color(0xFFF97316)])),
        child: Text('$v', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: d * 0.42)),
      );
    }
    return Text(kind.startsWith('vip') ? '👑' : kind == 'farm' ? '🚜' : '🏅', style: TextStyle(fontSize: d * 0.72));
  }

  Positioned _overlay(Rect r) {
    onCanvas?.call(r);
    final t = tune ?? (style['tune'] is Map ? Map<String, dynamic>.from(style['tune'] as Map) : null);
    final color = _hex(style['color'] as String?);
    final name = '${data['user_name'] ?? ''}';
    final line = celebrateFill('${style[private ? 'private_text' : 'public_text'] ?? ''}', data);
    final av = '${data['avatar_url'] ?? ''}';

    Positioned at(String k, double w, double h, Widget child) {
      final p = celebrateTune(t, k);
      return Positioned(
        left: r.left + p[0] * r.width - w / 2,
        top: r.top + p[1] * r.height - h / 2,
        width: w,
        height: h,
        child: Container(
          decoration: selected == k ? BoxDecoration(border: Border.all(color: const Color(0xFF22D3EE), width: 1.5)) : null,
          alignment: Alignment.center,
          child: child,
        ),
      );
    }

    final d = celebrateTune(t, 'av')[2] * r.width;
    final id = celebrateTune(t, 'ic')[2] * r.width;
    final nf = celebrateTune(t, 'nm')[2] * r.width;
    final tf = celebrateTune(t, 'tx')[2] * r.width;
    const shadow = [Shadow(blurRadius: 6, color: Colors.black)];
    Widget letter() => Container(
        color: const Color(0xFF6D4AF0),
        alignment: Alignment.center,
        child: Text(name.isEmpty ? '?' : name.characters.first, style: TextStyle(color: Colors.white, fontSize: d * 0.45, fontWeight: FontWeight.w900)));
    return Positioned.fill(
      child: Stack(clipBehavior: Clip.none, children: [
        at(
          'av',
          d,
          d,
          Container(
            width: d,
            height: d,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFFFD66B), width: (d * 0.045).clamp(1.5, 5.0))),
            child: ClipOval(child: av.startsWith('http') ? NetImage(av, fit: BoxFit.cover, errorBuilder: (_, __, ___) => letter()) : letter()),
          ),
        ),
        at('ic', id * 1.3, id, FittedBox(child: _icon(id))),
        at('nm', r.width * 0.92, nf * 1.9,
            FittedBox(fit: BoxFit.scaleDown, child: Text(name, style: TextStyle(color: color, fontSize: nf, fontWeight: FontWeight.w900, shadows: shadow)))),
        at('tx', r.width * 0.92, tf * 3.4,
            Text(line, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: tf, height: 1.4, fontWeight: FontWeight.w800, shadows: shadow))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = animUrl ?? style['anim_url'] as String?;
    return Material(
      color: Colors.transparent,
      child: (url != null && url.isNotEmpty)
          ? SvgaView(key: ValueKey(url), src: url, loop: true, overlay: _overlay)
          : LayoutBuilder(builder: (context, bc) {
              final r = Offset.zero & bc.biggest;
              return Stack(clipBehavior: Clip.none, children: [
                Positioned(
                  left: r.width * 0.02,
                  right: r.width * 0.02,
                  top: r.height * 0.2,
                  bottom: 0,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF23B1D6E), Color(0xF2150A33)]),
                      border: Border.all(color: const Color(0xFFF5C76A), width: 2),
                      boxShadow: const [BoxShadow(color: Color(0x99F5B942), blurRadius: 26)],
                    ),
                  ),
                ),
                _overlay(r),
              ]);
            }),
    );
  }
}

/// أرباح المزرعة الكبيرة: تظهر سطراً في محادثة كل الرومات.
class FarmFeed {
  static final ValueNotifier<List<Map<String, dynamic>>> wins = ValueNotifier(const []);

  static void add(Map<String, dynamic> d) {
    final style = CelebrateStyles.m['farm'];
    if (style == null) return;
    final l = [
      {'id': 'farm${d['id']}', 'kind': 'farm_win', 'created_at': d['created_at'], 'user_id': d['user_id'], 'text': celebrateFill('${style['public_text']}', d)},
      ...wins.value,
    ];
    wins.value = l.length > 20 ? l.sublist(0, 20) : l;
  }
}

/// طبقة التهنئة فوق كل الشاشات: خاصة (وسط الشاشة) وعامة (أعلى الشاشة).
class CelebrationOverlay extends StatefulWidget {
  const CelebrationOverlay({super.key});

  /// تجربة من الاستوديو (تظهر لي وحدي).
  static final ValueNotifier<({Map<String, dynamic> style, Map<String, dynamic> data, bool private})?> test = ValueNotifier(null);

  @override
  State<CelebrationOverlay> createState() => _CelebrationOverlayState();
}

typedef _Item = ({Map<String, dynamic> style, Map<String, dynamic> data, bool private});

class _CelebrationOverlayState extends State<CelebrationOverlay> {
  final Queue<_Item> _q = Queue();
  _Item? _cur;
  Timer? _t;
  RealtimeChannel? _ch;
  StreamSubscription<AuthState>? _auth;

  @override
  void initState() {
    super.initState();
    CelebrationOverlay.test.addListener(_onTest);
    _auth = supa.auth.onAuthStateChange.listen((_) => _sync());
    _sync();
  }

  void _onTest() {
    final v = CelebrationOverlay.test.value;
    if (v != null) _push(v);
  }

  Future<void> _sync() async {
    final uid = supa.auth.currentUser?.id;
    if (uid != null && _ch == null) {
      _ch = supa
          .channel('celebrations_feed')
          .onPostgresChanges(event: PostgresChangeEvent.insert, schema: 'public', table: 'celebrations', callback: (p) => _on(Map<String, dynamic>.from(p.newRecord)))
          .subscribe();
      await CelebrateStyles.load();
      // ما فات أثناء إغلاق التطبيق
      try {
        final r = List<Map<String, dynamic>>.from(await supa
            .from('celebrations')
            .select()
            .eq('user_id', uid)
            .eq('seen', false)
            .neq('kind', 'farm')
            .gt('created_at', DateTime.now().toUtc().subtract(const Duration(days: 7)).toIso8601String())
            .order('id', ascending: false)
            .limit(3));
        for (final d in r.reversed) {
          _private(d);
        }
      } catch (_) {}
    } else if (uid == null && _ch != null) {
      supa.removeChannel(_ch!);
      _ch = null;
      _q.clear();
    }
  }

  Future<void> _on(Map<String, dynamic> d) async {
    await CelebrateStyles.load();
    final kind = '${d['kind']}';
    final style = CelebrateStyles.m[kind];
    if (style == null || !mounted) return;
    if (kind == 'farm') {
      if (d['is_public'] == true) FarmFeed.add(d);
      return;
    }
    if (d['user_id'] == supa.auth.currentUser?.id) _private(d);
    if (d['is_public'] == true) _push((style: style, data: d, private: false));
  }

  void _private(Map<String, dynamic> d) {
    final style = CelebrateStyles.m['${d['kind']}'];
    if (style == null) return;
    _push((style: style, data: d, private: true));
    supa.rpc('celebrations_seen', params: {
      'p_ids': [d['id']]
    }).then((_) {}, onError: (_) {});
  }

  void _push(_Item i) {
    if (_q.length > 8) return;
    _q.add(i);
    _next();
  }

  void _next() {
    if (_cur != null || _q.isEmpty || !mounted) return;
    setState(() => _cur = _q.removeFirst());
    final s = (_cur!.style['seconds'] as num?)?.toInt() ?? 6;
    _t = Timer(Duration(seconds: s), _close);
  }

  void _close() {
    _t?.cancel();
    if (!mounted) return;
    setState(() => _cur = null);
    Future.delayed(const Duration(milliseconds: 250), _next);
  }

  @override
  void dispose() {
    CelebrationOverlay.test.removeListener(_onTest);
    _auth?.cancel();
    _t?.cancel();
    if (_ch != null) supa.removeChannel(_ch!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _cur;
    if (c == null) return const Positioned(top: 0, left: 0, child: SizedBox.shrink());
    final sz = MediaQuery.sizeOf(context);
    final w = sz.width * 0.94;
    final view = TweenAnimationBuilder<double>(
      key: ValueKey(c),
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.elasticOut,
      builder: (_, v, child) => Transform.scale(scale: v, child: child),
      child: SizedBox(width: w, height: w * (c.private ? 0.95 : 0.7), child: CelebrationView(style: c.style, data: c.data, private: c.private)),
    );
    if (c.private) {
      return Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _close,
          child: ColoredBox(color: const Color(0x99000000), child: Center(child: view)),
        ),
      );
    }
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 4,
      left: (sz.width - w) / 2,
      child: IgnorePointer(child: view),
    );
  }
}
