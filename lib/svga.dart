import 'dart:async';
import 'dart:convert' show ByteConversionSinkBase;
import 'dart:io' show FileSystemException, ZLibDecoder;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import 'asset_store.dart';

/// مشغّل SVGA 2.0 مبسّط (صور + تحويلات + شفافية). لا يعتمد على أي حزمة خارجية.
/// لا يدعم الأشكال المتجهة ولا الأقنعة (matte) — يتجاهلها.

class _R {
  final Uint8List b;
  int i = 0;
  _R(this.b);
  bool get more => i >= 0 && i < b.length;
  int varint() {
    var r = 0, s = 0;
    while (true) {
      final x = b[i++];
      r |= (x & 0x7f) << s;
      s += 7;
      if (x < 0x80) return r;
    }
  }

  double f32() {
    final v = ByteData.sublistView(b, i, i + 4).getFloat32(0, Endian.little);
    i += 4;
    return v;
  }

  Uint8List bytes() {
    final l = varint();
    final e = (i + l) > b.length ? b.length : i + l;
    final v = Uint8List.sublistView(b, i, e);
    i += l;
    return v;
  }

  void skip(int wire) {
    if (wire == 0) {
      varint();
    } else if (wire == 1) {
      i += 8;
    } else if (wire == 2) {
      final l = varint();
      i += l;
    } else if (wire == 5) {
      i += 4;
    }
  }
}

class _ChunkSink extends ByteConversionSinkBase {
  final BytesBuilder b;
  _ChunkSink(this.b);
  @override
  void add(List<int> chunk) => b.add(chunk);
  @override
  void close() {}
}

class _Frame {
  double alpha = 0, lx = 0, ly = 0, lw = 0, lh = 0;
  Float64List? m; // مصفوفة 4x4 جاهزة
}

class _Sprite {
  String key = '';
  String matte = '';
  final List<_Frame> frames = [];
}

class _Audio {
  String key = '';
  int startFrame = 0, endFrame = 0, startTime = 0;
}

class SvgaMovie {
  double w = 0, h = 0;
  int fps = 20, frames = 1;
  final Map<String, ui.Image> images = {};
  final Map<String, Size> imgSize = {};
  final List<_Sprite> sprites = [];
  final List<_Audio> audios = [];
  final Map<String, Uint8List> audioBytes = {};
  final Map<String, _Sprite> _mattes = {};
  _Sprite? matteOf(String key) {
    if (_mattes.isEmpty) {
      for (final sp in sprites) {
        if (sp.key.endsWith('.matte')) _mattes[sp.key] = sp;
      }
    }
    return _mattes[key];
  }

  Duration get duration => Duration(milliseconds: (frames * 1000 / (fps <= 0 ? 20 : fps)).round());

  static _Frame _frame(Uint8List b) {
    final r = _R(b);
    final f = _Frame();
    double a = 1, bb = 0, c = 0, d = 1, tx = 0, ty = 0;
    bool hasT = false;
    while (r.more) {
      final k = r.varint();
      final fn = k >> 3, w = k & 7;
      if (fn == 1 && w == 5) {
        f.alpha = r.f32();
      } else if (fn == 2 && w == 2) {
        final l = _R(r.bytes());
        while (l.more) {
          final kk = l.varint();
          final n = kk >> 3;
          if ((kk & 7) == 5) {
            final v = l.f32();
            if (n == 1) f.lx = v;
            if (n == 2) f.ly = v;
            if (n == 3) f.lw = v;
            if (n == 4) f.lh = v;
          } else {
            l.skip(kk & 7);
          }
        }
      } else if (fn == 3 && w == 2) {
        hasT = true;
        a = 0;
        d = 0;
        final t = _R(r.bytes());
        while (t.more) {
          final kk = t.varint();
          final n = kk >> 3;
          if ((kk & 7) == 5) {
            final v = t.f32();
            if (n == 1) a = v;
            if (n == 2) bb = v;
            if (n == 3) c = v;
            if (n == 4) d = v;
            if (n == 5) tx = v;
            if (n == 6) ty = v;
          } else {
            t.skip(kk & 7);
          }
        }
      } else {
        r.skip(w);
      }
    }
    if (!hasT) {
      a = 1;
      d = 1;
    }
    f.m = Float64List.fromList([a, bb, 0, 0, c, d, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1]);
    return f;
  }

  /// الملفات المضمّنة مخزّنة خام (بروتوبف)؛ الملفات البعيدة مضغوطة بـ zlib (تبدأ بـ 0x78).
  static Uint8List _inflate(Uint8List data) {
    if (data.isEmpty || data[0] != 0x78) return data;
    final out = BytesBuilder(copy: false);
    final sink = _ChunkSink(out);
    final c = ZLibDecoder().startChunkedConversion(sink);
    c.add(data);
    c.close();
    return out.takeBytes();
  }

  static Future<SvgaMovie> decode(Uint8List data, {int? maxDim}) async {
    if (data.length > 1 && data[0] == 0x50 && data[1] == 0x4b) {
      throw 'SVGA 1.x غير مدعوم';
    }
    final raw = _inflate(data);
    final r = _R(raw);
    final mv = SvgaMovie();
    final imgBytes = <String, Uint8List>{};
    while (r.more) {
      final k = r.varint();
      final fn = k >> 3, w = k & 7;
      if (fn == 2 && w == 2) {
        final p = _R(r.bytes());
        while (p.more) {
          final kk = p.varint();
          final n = kk >> 3;
          if ((kk & 7) == 5) {
            final v = p.f32();
            if (n == 1) mv.w = v;
            if (n == 2) mv.h = v;
          } else if ((kk & 7) == 0) {
            final v = p.varint();
            if (n == 3) mv.fps = v;
            if (n == 4) mv.frames = v;
          } else {
            p.skip(kk & 7);
          }
        }
      } else if (fn == 3 && w == 2) {
        final e = _R(r.bytes());
        String key = '';
        Uint8List? val;
        while (e.more) {
          final kk = e.varint();
          if ((kk & 7) == 2) {
            final bs = e.bytes();
            if ((kk >> 3) == 1) {
              key = String.fromCharCodes(bs);
            } else {
              val = bs;
            }
          } else {
            e.skip(kk & 7);
          }
        }
        if (val != null) imgBytes[key] = val;
      } else if (fn == 4 && w == 2) {
        final s = _R(r.bytes());
        final sp = _Sprite();
        while (s.more) {
          final kk = s.varint();
          final n = kk >> 3;
          if (n == 1 && (kk & 7) == 2) {
            sp.key = String.fromCharCodes(s.bytes());
          } else if (n == 2 && (kk & 7) == 2) {
            sp.frames.add(_frame(s.bytes()));
          } else if (n == 3 && (kk & 7) == 2) {
            sp.matte = String.fromCharCodes(s.bytes());
          } else {
            s.skip(kk & 7);
          }
        }
        mv.sprites.add(sp);
      } else if (fn == 5 && w == 2) {
        final a = _R(r.bytes());
        final au = _Audio();
        while (a.more) {
          final kk = a.varint();
          final n = kk >> 3;
          if ((kk & 7) == 2) {
            final bs = a.bytes();
            if (n == 1) au.key = String.fromCharCodes(bs);
          } else if ((kk & 7) == 0) {
            final v = a.varint();
            if (n == 2) au.startFrame = v;
            if (n == 3) au.endFrame = v;
            if (n == 4) au.startTime = v;
          } else {
            a.skip(kk & 7);
          }
        }
        if (au.key.isNotEmpty) mv.audios.add(au);
      } else {
        r.skip(w);
      }
    }
    for (final au in mv.audios) {
      final b = imgBytes.remove(au.key);
      if (b != null) mv.audioBytes[au.key] = b;
    }
    for (final e in imgBytes.entries) {
      try {
        final b = e.value;
        int? tw;
        if (maxDim != null && b.length > 24 && b[0] == 0x89 && b[1] == 0x50) {
          final ow = (b[16] << 24) | (b[17] << 16) | (b[18] << 8) | b[19];
          final oh = (b[20] << 24) | (b[21] << 16) | (b[22] << 8) | b[23];
          if (ow > maxDim) {
            tw = maxDim;
            mv.imgSize[e.key] = Size(ow.toDouble(), oh.toDouble());
          }
        }
        final codec = await ui.instantiateImageCodec(b, targetWidth: tw);
        mv.images[e.key] = (await codec.getNextFrame()).image;
      } catch (_) {}
    }
    if (mv.w <= 0 || mv.h <= 0) throw 'ملف SVGA غير صالح (${raw.length} بايت، بدايته ${raw.isEmpty ? 0 : raw[0]})';
    if (mv.sprites.isEmpty) throw 'ملف SVGA بلا طبقات (${raw.length} بايت)';
    return mv;
  }

  static final Map<String, Future<SvgaMovie>> _cache = {};

  /// الملفات المضمّنة تُحمَّل وتُفكّ مرة واحدة وتُشارَك بين كل العناصر.
  static Future<SvgaMovie> load(String src, {int? maxDim}) {
    final ck = maxDim == null ? src : '$src|$maxDim';
    final name = src.split('/').last;
    final keep = src.startsWith('asset:') || (src.contains('/fx/') && !name.contains('entry') && !name.contains('bomb'));
    if (keep) {
      return _cache.putIfAbsent(ck, () => _load(src, maxDim: maxDim).catchError((e) {
            _cache.remove(ck);
            throw e;
          }));
    }
    // غيرها: نبقي آخر 6 ملفات مفكوكة حتى تتكرر الهدية فوراً دون إعادة فك
    final hit = _recent.remove(ck);
    final f = hit ??
        _load(src, maxDim: maxDim).catchError((e) {
          _recent.remove(ck);
          throw e;
        });
    _recent[ck] = f;
    _trim();
    f.then((mv) {
      _weight[ck] = mv.images.values.fold<int>(0, (a, i) => a + i.width * i.height * 4);
      _trim();
    }, onError: (_) {});
    return f;
  }

  static final Map<String, int> _weight = {};

  /// آخر 6 ملفات كحد أقصى، وبما لا يتجاوز 160 ميغا من الصور المفكوكة (ويبقى الأحدث دائماً).
  static void _trim() {
    int total() => _recent.keys.fold<int>(0, (a, k) => a + (_weight[k] ?? 0));
    while (_recent.length > 1 && (_recent.length > 6 || total() > 160 * 1024 * 1024)) {
      _weight.remove(_recent.keys.first);
      _recent.remove(_recent.keys.first);
    }
  }

  static final Map<String, Future<SvgaMovie>> _recent = {};

  static Future<SvgaMovie> _load(String src, {int? maxDim}) async {
    if (src.startsWith('asset:')) {
      final n = src.substring(6);
      final d = await rootBundle.load(n.startsWith('super/') ? 'assets/$n' : 'assets/gifts/svga/$n');
      return decode(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes), maxDim: maxDim);
    }
    try {
      final f = await AssetStore.fetch(src);
      try {
        return await decode(await f.readAsBytes(), maxDim: maxDim);
      } catch (_) {
        try {
          await f.delete(); // ملف تالف: نعيد تنزيله مرة واحدة
        } catch (_) {}
        AssetStore.forget(src);
        return await decode(await (await AssetStore.fetch(src)).readAsBytes(), maxDim: maxDim);
      }
    } on FileSystemException {
      final res = await http.get(Uri.parse(src)).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw 'download failed';
      return decode(res.bodyBytes, maxDim: maxDim);
    }
  }

  /// تحميل ملف تأثير من الخادم وحفظه على الهاتف (مرة واحدة).
  static Future<void> prefetch(String url) async {
    await AssetStore.fetch(url);
  }
}

class _SvgaPainter extends CustomPainter {
  final SvgaMovie mv;
  final Animation<double> t;
  final String? slotKey;
  final TextPainter? slotText;
  final bool cover;
  final Set<String> hide;
  final int from, count; // مقطع من اللقطات
  _SvgaPainter(this.mv, this.t, {this.slotKey, this.slotText, this.cover = false, this.hide = const {}, this.from = 0, required this.count}) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final idx = (from + (t.value * count).floor().clamp(0, count - 1)).clamp(0, mv.frames - 1);
    final sx = size.width / mv.w, sy = size.height / mv.h;
    final sc = cover ? (sx > sy ? sx : sy) : (sx < sy ? sx : sy);
    canvas.clipRect(Offset.zero & size);
    canvas.save();
    canvas.translate((size.width - mv.w * sc) / 2, (size.height - mv.h * sc) / 2);
    canvas.scale(sc);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    void drawSprite(_Sprite s) {
      if (idx >= s.frames.length) return;
      final f = s.frames[idx];
      if (f.alpha <= 0.001) return;
      if (hide.contains(s.key)) return;
      if (slotKey != null && s.key == slotKey) {
        // خانة الاسم: لا نرسم صورة الطبقة، بل نص المستخدم في مكانها وبين طبقات الشارة نفسها.
        final tp = slotText;
        if (tp == null) return;
        final slotW = f.lw > 0 ? f.lw : 185.0, slotH = f.lh > 0 ? f.lh : 22.0;
        canvas.save();
        canvas.transform(f.m!);
        canvas.clipRect(Rect.fromLTWH(f.lx, f.ly, slotW, slotH));
        final k = tp.width > slotW ? slotW / tp.width : 1.0;
        canvas.translate(f.lx + slotW / 2, f.ly + slotH / 2);
        canvas.scale(k);
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        canvas.restore();
        return;
      }
      final img = mv.images[s.key];
      if (img == null) return;
      paint.color = Color.fromRGBO(255, 255, 255, f.alpha.clamp(0.0, 1.0));
      canvas.save();
      canvas.transform(f.m!);
      final dst = (f.lw > 0 && f.lh > 0)
          ? Rect.fromLTWH(f.lx, f.ly, f.lw, f.lh)
          : Rect.fromLTWH(0, 0, (mv.imgSize[s.key]?.width ?? img.width.toDouble()), (mv.imgSize[s.key]?.height ?? img.height.toDouble()));
      canvas.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), dst, paint);
      canvas.restore();
    }

    for (final s in mv.sprites) {
      if (s.key.endsWith('.matte')) continue;
      final mt = s.matte.isEmpty ? null : mv.matteOf(s.matte);
      if (mt == null) {
        drawSprite(s);
      } else {
        // القناع: نرسم الطبقة ثم نبقي فقط ما يقع داخل شكل الـ matte
        canvas.saveLayer(null, Paint());
        drawSprite(s);
        canvas.saveLayer(null, Paint()..blendMode = BlendMode.dstIn);
        drawSprite(mt);
        canvas.restore();
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SvgaPainter old) => old.mv != mv || old.slotText != slotText || old.cover != cover;
}

/// يشغّل ملف SVGA (من رابط أو asset:اسم.svga). onFail عند الفشل، onDone عند انتهاء التشغيل (غير المكرر).
class SvgaView extends StatefulWidget {
  final String src;
  final bool loop;
  final VoidCallback? onDone;
  final void Function(Object error)? onFail;
  final VoidCallback? onReady;

  /// مفتاح طبقة تُستبدل بنص (slotKey) والنص نفسه (slotText) بنمط slotStyle.
  final String? slotKey;
  final String? slotText;
  final TextStyle? slotStyle;

  /// true = يملأ المساحة كاملة (قد يقصّ الأطراف)، false = يظهر كاملاً داخل المساحة.
  final bool cover;

  /// تشغيل صوت الملف (إن وُجد) مرة واحدة مع الحركة.
  final bool sound;

  /// طبقة فوق لوحة الـSVGA (مستطيل اللوحة بإحداثيات الودجت).
  final Positioned Function(Rect canvas)? overlay;

  /// مفاتيح طبقات لا تُرسم (لحذف تأثير معيّن).
  final Set<String> hideKeys;

  /// تصغير الصور عند الفك لتخفيف الذاكرة (للتأثيرات الصغيرة المتكررة).
  final int? maxDim;

  /// تشغيل مقطع فقط: من اللقطة [from] إلى ما قبل [to] (null = حتى النهاية).
  final int from;
  final int? to;

  /// للاستوديو: يظهر «جاري التحميل» أو سبب الفشل بدل الفراغ.
  final bool status;
  const SvgaView(
      {super.key,
      required this.src,
      this.loop = false,
      this.onDone,
      this.onFail,
      this.onReady,
      this.slotKey,
      this.slotText,
      this.slotStyle,
      this.cover = false,
      this.sound = false,
      this.overlay,
      this.hideKeys = const {},
      this.maxDim,
      this.from = 0,
      this.to,
      this.status = false});

  @override
  State<SvgaView> createState() => _SvgaViewState();
}

class _SvgaViewState extends State<SvgaView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  SvgaMovie? _mv;
  Object? _err;
  TextPainter? _tp;

  int _start(SvgaMovie mv) => widget.from.clamp(0, mv.frames - 1);
  int _count(SvgaMovie mv) => ((widget.to ?? mv.frames).clamp(_start(mv) + 1, mv.frames)) - _start(mv);
  final List<AudioPlayer> _players = [];
  final List<Timer> _timers = [];

  void _startSound(SvgaMovie mv) {
    if (!widget.sound || widget.loop) return;
    final fps = mv.fps <= 0 ? 20 : mv.fps;
    for (final au in mv.audios) {
      final bytes = mv.audioBytes[au.key];
      if (bytes == null) continue;
      final delay = Duration(milliseconds: (au.startFrame * 1000 / fps).round());
      _timers.add(Timer(delay, () async {
        if (!mounted) return;
        try {
          final pl = AudioPlayer();
          _players.add(pl);
          await pl.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
          await pl.play(BytesSource(bytes, mimeType: 'audio/mpeg'));
          if (au.startTime > 0) await pl.seek(Duration(milliseconds: au.startTime));
        } catch (e) {
          debugPrint('SVGA audio error: $e');
        }
      }));
      if (au.endFrame > au.startFrame) {
        final end = Duration(milliseconds: (au.endFrame * 1000 / fps).round());
        _timers.add(Timer(end, () {
          for (final p in _players) {
            p.stop();
          }
        }));
      }
    }
  }

  TextPainter? _makeText() {
    final t = widget.slotText;
    if (widget.slotKey == null || t == null || t.trim().isEmpty) return null;
    final ar = RegExp(r'[\u0600-\u06FF]').hasMatch(t);
    final tp = TextPainter(
      text: TextSpan(text: t.trim(), style: widget.slotStyle ?? const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      maxLines: 1,
    )..layout();
    return tp;
  }

  @override
  void didUpdateWidget(covariant SvgaView old) {
    super.didUpdateWidget(old);
    if (old.slotText != widget.slotText) setState(() => _tp = _makeText());
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final mv = await SvgaMovie.load(widget.src, maxDim: widget.maxDim);
      if (!mounted) return;
      _c.duration = Duration(milliseconds: (_count(mv) * 1000 / (mv.fps <= 0 ? 20 : mv.fps)).round());
      _tp = _makeText();
      setState(() => _mv = mv);
      widget.onReady?.call();
      _startSound(mv);
      if (widget.loop) {
        _c.repeat();
      } else {
        _c.forward().whenComplete(() => widget.onDone?.call());
      }
    } catch (e, st) {
      debugPrint('SVGA error: $e\n$st');
      if (mounted && widget.status) setState(() => _err = e);
      widget.onFail?.call(e);
    }
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    for (final p in _players) {
      p.stop();
      p.dispose();
    }
    _c.dispose();
    super.dispose();
  }

  Widget _statusBox() {
    final e = _err;
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: GestureDetector(
          onTap: e == null
              ? null
              : () {
                  setState(() => _err = null);
                  _load();
                },
          child: Container(
            padding: const EdgeInsets.all(10),
            constraints: const BoxConstraints(maxWidth: 220),
            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (e == null)
                const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              else
                const Icon(Icons.refresh_rounded, color: Colors.white, size: 28),
              const SizedBox(height: 6),
              Text(e == null ? 'جاري تحميل الحركة…' : 'تعذّر العرض، اضغط للإعادة\n$e',
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 11, decoration: TextDecoration.none)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mv = _mv;
    if (mv == null) return widget.status ? _statusBox() : const SizedBox.shrink();
    final cp = RepaintBoundary(child: CustomPaint(painter: _SvgaPainter(mv, _c, from: _start(mv), count: _count(mv), slotKey: widget.slotKey, slotText: _tp, cover: widget.cover, hide: widget.hideKeys), size: Size.infinite));
    final ov = widget.overlay;
    if (ov == null) return cp;
    return LayoutBuilder(builder: (context, bc) {
      final size = bc.biggest;
      final sx = size.width / mv.w, sy = size.height / mv.h;
      final sc = widget.cover ? (sx > sy ? sx : sy) : (sx < sy ? sx : sy);
      final rect = Rect.fromLTWH((size.width - mv.w * sc) / 2, (size.height - mv.h * sc) / 2, mv.w * sc, mv.h * sc);
      return Stack(clipBehavior: Clip.hardEdge, children: [Positioned.fill(child: cp), ov(rect)]);
    });
  }
}
