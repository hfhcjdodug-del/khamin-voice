import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// مخزن دائم لملفات التأثيرات (هدايا، دخوليات، إطارات، شارات، إيموجي، ألعاب، صواريخ).
/// تُنزَّل في الخلفية وتُقرأ بعدها من الهاتف مباشرة. الملف الجديد له رابط جديد فينزل تلقائياً.
class AssetStore {
  static Directory? _dir;
  static final Set<String> _have = {};
  static final Map<String, Future<File>> _dl = {};
  static const _bigOnMobile = 8 * 1024 * 1024;

  static Future<void> init() async {
    try {
      final base = await getApplicationSupportDirectory();
      final d = Directory('${base.path}/assets_v1');
      await d.create(recursive: true);
      await for (final f in d.list()) {
        if (f is! File) continue;
        final n = f.uri.pathSegments.last;
        if (n.endsWith('.part')) {
          await f.delete();
        } else {
          _have.add(n);
        }
      }
      _dir = d;
      final old = Directory('${Directory.systemTemp.path}/svga_fx');
      if (await old.exists()) await old.delete(recursive: true);
    } catch (_) {}
  }

  /// اسم ثابت من الرابط (FNV-1a) مع الامتداد الأصلي.
  static String _name(String url) {
    var h = 0x811c9dc5, g = 0x01000193;
    for (final c in url.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xffffffff;
      g = ((g ^ c) * 0x811c9dc5) & 0xffffffff;
    }
    final last = url.split('?').first.split('/').last;
    final ext = last.contains('.') ? last.split('.').last.toLowerCase() : 'bin';
    return '${h.toRadixString(16)}${g.toRadixString(16)}_${url.length}.${ext.length > 5 ? 'bin' : ext}';
  }

  /// الملف المحلي إن كان منزَّلاً (فوري)، وإلا null.
  static File? local(String url) {
    final d = _dir;
    if (d == null || !url.startsWith('http')) return null;
    final n = _name(url);
    return _have.contains(n) ? File('${d.path}/$n') : null;
  }

  static void forget(String url) => _have.remove(_name(url));

  /// يحفظ ملفاً رُفع للتو حتى يظهر في الاستوديو فوراً دون إعادة تنزيله.
  static Future<void> put(String url, List<int> bytes) async {
    try {
      final d = _dir;
      if (d == null) return;
      final n = _name(url);
      final tmp = File('${d.path}/$n.u.part');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename('${d.path}/$n');
      _have.add(n);
    } catch (_) {}
  }

  static ImageProvider image(String url) {
    final f = local(url);
    if (f != null) return FileImage(f);
    if (url.startsWith('http')) unawaited(fetch(url).then((_) {}, onError: (_) {}));
    return NetworkImage(url);
  }

  /// يعيد الملف المحلي، وينزّله أولاً إن لزم (تنزيل واحد لكل رابط).
  static Future<File> fetch(String url, {int? maxBytes}) {
    final f = local(url);
    if (f != null) return Future.value(f);
    // التنزيل المحدود بحجم لا يشارَك مع الطلبات الفورية حتى لا يفشلها
    if (maxBytes != null) return _download(url, maxBytes);
    return _dl.putIfAbsent(url, () => _download(url, null).whenComplete(() => _dl.remove(url)));
  }

  static Future<File> _download(String url, int? maxBytes) async {
    if (_dir == null) await init();
    final d = _dir;
    if (d == null) throw 'no storage';
    final n = _name(url);
    final f = File('${d.path}/$n');
    final client = http.Client();
    try {
      final res = await client.send(http.Request('GET', Uri.parse(url))).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw 'download failed (${res.statusCode})';
      if (maxBytes != null && (res.contentLength ?? 0) > maxBytes) throw 'too big for background';
      final bytes = await res.stream.toBytes().timeout(const Duration(seconds: 120));
      if (bytes.isEmpty) throw 'download failed (empty)';
      final tmp = File('${f.path}.${maxBytes == null ? 'a' : 'b'}.part');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(f.path);
      _have.add(n);
      return f;
    } finally {
      client.close();
    }
  }

  // ------------------------------------------------------------ المزامنة في الخلفية

  static bool _started = false, _syncing = false;
  static DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  // يبقى مرجعاً حتى لا يُهمل مستمع العودة للتطبيق
  static AppLifecycleListener? _life;

  static void start() {
    if (_started) return;
    _started = true;
    _life ??= AppLifecycleListener(onResume: () => unawaited(sync()));
    Timer.periodic(const Duration(minutes: 5), (_) => unawaited(sync()));
    Future<void>.delayed(const Duration(seconds: 3), sync);
  }

  static Future<bool> _onWifi() async {
    try {
      final l = await NetworkInterface.list();
      return l.any((i) => i.name.startsWith('wlan') || i.name.startsWith('eth'));
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> _rows(String table, String cols) async {
    try {
      return List<Map<String, dynamic>>.from(await Supabase.instance.client.from(table).select(cols));
    } catch (_) {
      return const [];
    }
  }

  static Future<void> sync() async {
    if (_syncing || DateTime.now().difference(_last).inSeconds < 60) return;
    _syncing = true;
    try {
      final urls = <String>{};
      void add(Object? u) {
        if (u is String && u.startsWith('http')) urls.add(u);
      }

      // الأغلفة والصور الصغيرة أولاً ثم الحركات
      final gifts = await _rows('gifts', 'image_url,svga_url,sound_url,active');
      final emoji = await _rows('emoji_items', 'cover_url,svga_url,result_urls,active');
      final fx = await _rows('fx_slots', 'url,cover_url,enabled');
      for (final t in const ['frames', 'title_defs', 'level_badges', 'room_backgrounds']) {
        for (final r in await _rows(t, 'image_url')) {
          add(r['image_url']);
        }
      }
      for (final r in await _rows('celebrate_styles', 'anim_url')) {
        add(r['anim_url']);
      }
      for (final r in await _rows('anim_frames', 'loop_url,intro_url')) {
        add(r['loop_url']);
        add(r['intro_url']);
      }
      for (final g in gifts.where((g) => g['active'] == true)) {
        add(g['image_url']);
      }
      for (final e in emoji.where((e) => e['active'] == true)) {
        add(e['cover_url']);
      }
      for (final s in fx.where((s) => s['enabled'] != false)) {
        add(s['cover_url']);
        add(s['url']);
      }
      for (final e in emoji.where((e) => e['active'] == true)) {
        add(e['svga_url']);
        for (final r in (e['result_urls'] as List?) ?? const []) {
          add(r);
        }
      }
      for (final g in gifts.where((g) => g['active'] == true)) {
        add(g['sound_url']);
        add(g['svga_url']);
      }

      final max = await _onWifi() ? null : _bigOnMobile;
      final todo = urls.where((u) => local(u) == null).toList();
      var i = 0;
      Future<void> worker() async {
        while (i < todo.length) {
          final u = todo[i++];
          try {
            await fetch(u, maxBytes: max);
          } catch (_) {}
        }
      }

      await Future.wait([worker(), worker(), worker()]);
      _last = DateTime.now();
    } finally {
      _syncing = false;
    }
  }
}
