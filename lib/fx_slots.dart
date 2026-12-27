import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'entry_tune.dart';
import 'svga.dart';

/// خانات التأثيرات المرفوعة من استوديو التأثيرات (تتجاوز الملفات المضمّنة عند وجودها).
/// أسماء الخانات: entry:vip1..6 ، entry:super ، sa:badge / sa:title / sa:frame / sa:honor / sa:logo / sa:bomb.
class FxSlot {
  final String slot;
  final String? url, cover;
  final bool fullscreen, enabled, hasAudio;
  final int? w, h, frames;
  final int? sizeBytes;
  final Map<String, dynamic>? draft;
  const FxSlot(this.slot, this.url, this.cover, this.fullscreen, this.enabled, this.w, this.h, this.frames, this.sizeBytes, this.hasAudio, this.draft);

  factory FxSlot.fromRow(Map<String, dynamic> r) => FxSlot(
      '${r['slot']}',
      r['url'] as String?,
      r['cover_url'] as String?,
      r['fullscreen'] != false,
      r['enabled'] != false,
      (r['w'] as num?)?.toInt(),
      (r['h'] as num?)?.toInt(),
      (r['frames'] as num?)?.toInt(),
      (r['size_bytes'] as num?)?.toInt(),
      r['has_audio'] == true,
      r['draft'] is Map ? Map<String, dynamic>.from(r['draft'] as Map) : null);
}

class FxSlots {
  static final Map<String, FxSlot> _m = {};
  static final ValueNotifier<int> rev = ValueNotifier(0);

  static Future<void> load() async {
    try {
      final r = await Supabase.instance.client.from('fx_slots').select();
      _m
        ..clear()
        ..addEntries(List<Map<String, dynamic>>.from(r).map((e) => MapEntry('${e['slot']}', FxSlot.fromRow(e))));
      rev.value++;
    } catch (_) {}
  }

  static FxSlot? raw(String slot) => _m[slot];

  /// الخانة الفعّالة (بها ملف منشور ومفعّلة) أو null لاستخدام المضمّن.
  static FxSlot? active(String slot) {
    final s = _m[slot];
    return (s != null && s.enabled && s.url != null && s.url!.isNotEmpty) ? s : null;
  }

  static bool has(String slot) => active(slot) != null;
  static String src(String slot, String fallback) => active(slot)?.url ?? fallback;
}

/// تشغيل دخولية فوق الشاشة. fullscreen: تملأ الروم (cover) وإلا تُعرض كاملة داخل مستطيل بنسبة الملف.
Future<void> showEntryFx(BuildContext context,
    {required String src, required bool fullscreen, double w = 400, double h = 600, required String tuneKey, required String name, int seconds = 60}) async {
  final ov = Overlay.maybeOf(context, rootOverlay: true);
  if (ov == null) return;
  if (src.startsWith('http')) {
    try {
      await SvgaMovie.prefetch(src).timeout(const Duration(seconds: 12));
    } catch (_) {
      return; // لم يكتمل التحميل: لا نُظهر شيئاً ولا نُعطّل الغرفة
    }
  }
  if (!context.mounted) return;
  final sz = MediaQuery.sizeOf(context);
  final ar = (w > 0 && h > 0) ? w / h : 2 / 3;
  final bw = (sz.height * ar) < sz.width ? sz.height * ar : sz.width;
  final bh = bw / ar;
  // ملء الشاشة بالقص (cover) فقط إن كانت نسبة الملف قريبة من نسبة الشاشة؛ وإلا نعرضه كاملاً دون قص
  final scr = sz.width / sz.height;
  final useCover = fullscreen && (w <= 0 || h <= 0 || ((ar / scr) > 0.88 && (ar / scr) < 1.14));
  late OverlayEntry fx;
  var closed = false;
  void close() {
    if (closed) return;
    closed = true;
    fx.remove();
  }

  Widget view() => SvgaView(
      src: src,
      sound: true,
      cover: useCover,
      overlay: (r) => entryNameOverlay(r, EntryTune.of(tuneKey), name),
      onDone: close,
      onFail: (_) => Future<void>.delayed(const Duration(seconds: 2), close));

  fx = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: fullscreen ? SizedBox.expand(child: view()) : Center(child: SizedBox(width: bw, height: bh, child: view())),
    ),
  );
  ov.insert(fx);
  await Future<void>.delayed(Duration(seconds: seconds));
  close();
}
