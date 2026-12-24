import 'package:supabase_flutter/supabase_flutter.dart';

/// ضبط موضع وحجم كل إطار (يحدده المدير من المحاكاة). القيم نسب من حجم الصورة الشخصية،
/// فتصلح لكل الأحجار في كل الأماكن. الإطار بلا صف يبقى على سلوكه الأصلي (1, 0, 0).
class FrameTune {
  final double scale, dx, dy;
  const FrameTune(this.scale, this.dx, this.dy);
  static const none = FrameTune(1, 0, 0);

  static final Map<String, FrameTune> _m = {};
  static bool _loaded = false;

  static FrameTune of(String? key) => key == null ? none : (_m[key] ?? none);

  static void set(String key, FrameTune t) => _m[key] = t;
  static void clear(String key) => _m.remove(key);

  /// يُستدعى عند بدء التطبيق ومرة أخرى بعد الدخول؛ الفشل لا يؤثر على شيء.
  static Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    try {
      final r = await Supabase.instance.client.from('frame_tune').select();
      _m.clear();
      for (final e in List<Map<String, dynamic>>.from(r)) {
        _m['${e['key']}'] = FrameTune((e['scale'] as num).toDouble(), (e['dx'] as num).toDouble(), (e['dy'] as num).toDouble());
      }
      _loaded = true;
    } catch (_) {}
  }

  static Future<void> save(String key, FrameTune t) async {
    await Supabase.instance.client
        .from('frame_tune')
        .upsert({'key': key, 'scale': t.scale, 'dx': t.dx, 'dy': t.dy, 'updated_at': DateTime.now().toUtc().toIso8601String()});
    set(key, t);
  }

  static Future<void> reset(String key) async {
    await Supabase.instance.client.from('frame_tune').delete().eq('key', key);
    clear(key);
  }
}
