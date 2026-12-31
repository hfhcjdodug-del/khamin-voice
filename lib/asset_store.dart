import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// مخزن دائم لملفات التأثيرات (هدايا، دخوليات، إطارات، شارات، إيموجي، ألعاب، صواريخ).
/// كل ملف يُنزَّل عند أول عرض له فقط ثم يُقرأ من الهاتف. الملف الجديد له رابط جديد.
class AssetStore {
  static Directory? _dir;
  static final Set<String> _have = {};
  static final Map<String, Future<File>> _dl = {};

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
      unawaited(_trim());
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
    if (!_have.contains(n)) return null;
    final f = File('${d.path}/$n');
    _touch(f, n);
    return f;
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
      unawaited(_trim(keep: n));
    } catch (_) {}
  }

  static ImageProvider image(String url) {
    final f = local(url);
    if (f != null) return FileImage(f);
    return CachedNetworkImageProvider(url);
  }

  /// يعيد الملف المحلي، وينزّله أولاً إن لزم (تنزيل واحد لكل رابط).
  static Future<File> fetch(String url) {
    final f = local(url);
    if (f != null) return Future.value(f);
    return _dl.putIfAbsent(url, () => _download(url).whenComplete(() => _dl.remove(url)));
  }

  static Future<File> _download(String url) async {
    if (_dir == null) await init();
    final d = _dir;
    if (d == null) throw 'no storage';
    final n = _name(url);
    final f = File('${d.path}/$n');
    final client = http.Client();
    try {
      final res = await client.send(http.Request('GET', Uri.parse(url))).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw 'download failed (${res.statusCode})';
      final bytes = await res.stream.toBytes().timeout(const Duration(seconds: 120));
      if (bytes.isEmpty) throw 'download failed (empty)';
      final tmp = File('${f.path}.a.part');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(f.path);
      _have.add(n);
      unawaited(_trim(keep: n));
      return f;
    } finally {
      client.close();
    }
  }

  // ------------------------------------------------------------ حد المساحة

  static const maxCacheBytes = 300 * 1024 * 1024;
  static final Set<String> _touched = {};
  static bool _trimming = false;

  /// يسجّل آخر استخدام (مرة لكل ملف في كل تشغيل) حتى يُحذف الأقل استخداماً أولاً.
  static void _touch(File f, String name) {
    if (_touched.add(name)) unawaited(f.setLastModified(DateTime.now()).then((_) {}, onError: (_) {}));
  }

  static Future<void> _trim({String? keep}) async {
    final d = _dir;
    if (d == null || _trimming) return;
    _trimming = true;
    try {
      final files = <(File, FileStat)>[];
      var total = 0;
      await for (final f in d.list()) {
        if (f is! File || f.path.endsWith('.part')) continue;
        final st = await f.stat();
        files.add((f, st));
        total += st.size;
      }
      files.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
      for (final (f, st) in files) {
        if (total <= maxCacheBytes) break;
        final n = f.uri.pathSegments.last;
        if (n == keep) continue;
        _have.remove(n);
        _touched.remove(n);
        await f.delete();
        total -= st.size;
      }
    } catch (_) {
    } finally {
      _trimming = false;
    }
  }
}
