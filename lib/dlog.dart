import 'dart:async';

import 'main.dart';

/// تسجيل تشخيصي خفيف: يرسل سطراً قصيراً إلى جدول client_logs ولا يوقف التطبيق أبداً.
void dlog(String tag, [String msg = '']) {
  try {
    if (supa.auth.currentUser == null) return;
    unawaited(supa
        .rpc('client_log', params: {'p_tag': tag, 'p_msg': msg})
        .then((_) {}, onError: (_) {}));
  } catch (_) {}
}

String shortStack(StackTrace? st) =>
    (st ?? StackTrace.empty).toString().split('\n').take(6).join('\n');
