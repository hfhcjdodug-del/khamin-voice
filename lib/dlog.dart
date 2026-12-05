import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';

import 'main.dart';

/// آثار تتبّع تُكتب على القرص فوراً (متزامنة) فتبقى حتى لو انهار التطبيق في اللحظة نفسها.
/// عند التشغيل التالي تُرفع آثار الجلسة السابقة إلى client_logs.
class Crumbs {
  static File? _file;
  static String prev = '';
  /// true إذا انتهت الجلسة السابقة وهي في منتصف تهيئة الصوت (انهيار محتمل)
  static bool voiceCrashed = false;

  static void init() {
    for (final p in [
      '/data/user/0/com.khamin.voice/cache',
      '/data/data/com.khamin.voice/cache',
      Directory.systemTemp.path,
    ]) {
      try {
        final f = File('$p/crumbs.txt');
        if (f.existsSync()) {
          prev = f.readAsStringSync();
          final a = prev.lastIndexOf('room.create_start');
          final b = prev.lastIndexOf('room.create_done');
          voiceCrashed = a >= 0 && b < a;
        }
        f.writeAsStringSync('', flush: true);
        _file = f;
        return;
      } catch (_) {}
    }
  }

  static void add(String s) {
    try {
      final t = DateTime.now().toIso8601String().substring(11, 23);
      _file?.writeAsStringSync('$t $s\n', mode: FileMode.append, flush: true);
    } catch (_) {}
  }

  /// يرفع آثار الجلسة السابقة (آخر 30 سطراً) مرة واحدة
  static void uploadPrev() {
    final p = prev.trim();
    if (p.isEmpty) return;
    prev = '';
    final lines = p.split('\n');
    final tail = lines.length > 30 ? lines.sublist(lines.length - 30) : lines;
    dlog('prev_session', tail.join('\n'));
  }
}

/// تسجيل تشخيصي خفيف: أثر محلي فوري + سطر في client_logs. لا يوقف التطبيق أبداً.
void dlog(String tag, [String msg = '']) {
  Crumbs.add('$tag $msg'.trim().replaceAll('\n', ' | '));
  try {
    if (supa.auth.currentUser == null) return;
    unawaited(supa
        .rpc('client_log', params: {'p_tag': tag, 'p_msg': msg})
        .then((_) {}, onError: (_) {}));
  } catch (_) {}
}

String shortStack(StackTrace? st) =>
    (st ?? StackTrace.empty).toString().split('\n').take(6).join('\n');

/// يسجّل كل تنقّل بين الشاشات (محلياً فقط)
class RouteCrumb extends NavigatorObserver {
  String _n(Route<dynamic>? r) => r == null ? '-' : '${r.settings.name ?? r.runtimeType}';
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      Crumbs.add('push ${_n(route)} over ${_n(previousRoute)}');
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      Crumbs.add('pop ${_n(route)} back to ${_n(previousRoute)}');
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      Crumbs.add('replace ${_n(oldRoute)} -> ${_n(newRoute)}');
}
