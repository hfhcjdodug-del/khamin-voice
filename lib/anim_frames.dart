import 'package:flutter/material.dart';

import 'main.dart';
import 'svga.dart';

/// كتالوج الإطارات المتحركة (دخولية التفاف + إطار باقٍ).
class AnimFrames {
  static Map<String, Map<String, dynamic>> m = {};
  static Future<void>? _loading;
  static DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  static Future<void> load({bool force = false}) {
    if (!force && DateTime.now().difference(_last).inSeconds < 60) return _loading ?? Future.value();
    _last = DateTime.now();
    return _loading = () async {
      try {
        final r = List<Map<String, dynamic>>.from(await supa.from('anim_frames').select().order('sort').order('created_at'));
        m = {for (final f in r) '${f['id']}': f};
      } catch (_) {
        _last = DateTime.fromMillisecondsSinceEpoch(0);
      }
    }();
  }

  /// من قيمة sel_frame بصيغة af:<id>:<انتهاء>؛ null إن لم تكن إطاراً متحركاً أو انتهت مدته.
  static String? idOf(String? sel) {
    if (sel == null || !sel.startsWith('af:')) return null;
    final p = sel.split(':');
    if (p.length < 3) return null;
    final ex = int.tryParse(p[2]) ?? 0;
    if (ex > 0 && ex * 1000 < DateTime.now().millisecondsSinceEpoch) return null;
    return p[1];
  }
}

/// ضبط [الحجم نسبة لقطر الصورة، الإزاحة أفقياً، عمودياً].
List<double> animTune(Map<String, dynamic>? tune, String k) {
  final v = tune?[k] ?? tune?['loop'];
  if (v is List && v.length == 3) return [for (final x in v) (x as num).toDouble()];
  return [1.7, 0, 0];
}

/// الصورة وحولها الإطار المتحرك. مع [playIntro] تعمل الدخولية مرة واحدة ثم يبقى الإطار.
class AnimFrameRing extends StatefulWidget {
  final Widget child;
  final double size;
  final String? id;
  final Map<String, dynamic>? frame; // للمعاينة في الاستوديو
  final bool playIntro;
  const AnimFrameRing({super.key, required this.child, required this.size, this.id, this.frame, this.playIntro = false});

  @override
  State<AnimFrameRing> createState() => _AnimFrameRingState();
}

class _AnimFrameRingState extends State<AnimFrameRing> {
  late bool _intro = widget.playIntro;

  @override
  void initState() {
    super.initState();
    if (widget.frame == null && !AnimFrames.m.containsKey(widget.id)) {
      AnimFrames.load().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.frame ?? AnimFrames.m[widget.id];
    final size = widget.size;
    Widget? fx;
    var t = [1.7, 0.0, 0.0];
    if (f != null) {
      final loop = '${f['loop_url'] ?? ''}';
      final intro = '${f['intro_url'] ?? ''}';
      final cut = (f['cut_frame'] as num?)?.toInt() ?? 0;
      final tune = f['tune'] is Map ? Map<String, dynamic>.from(f['tune'] as Map) : null;
      final playing = _intro && (intro.isNotEmpty || cut > 0);
      t = animTune(tune, playing && intro.isNotEmpty ? 'intro' : 'loop');
      final src = playing && intro.isNotEmpty ? intro : loop;
      if (src.isNotEmpty) {
        fx = SvgaView(
          key: ValueKey('$src|$playing|$cut'),
          src: src,
          loop: !playing,
          from: (!playing && intro.isEmpty) ? cut : 0,
          to: (playing && intro.isEmpty) ? cut : null,
          maxDim: 384,
          status: widget.frame != null && size >= 80,
          onDone: playing
              ? () {
                  if (mounted) setState(() => _intro = false);
                }
              : null,
          onFail: playing
              ? (_) {
                  if (mounted) setState(() => _intro = false);
                }
              : null,
        );
      }
    }
    final side = size * t[0];
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        widget.child,
        if (fx != null)
          Positioned(left: (size - side) / 2 + t[1] * size, top: (size - side) / 2 + t[2] * size, width: side, height: side, child: IgnorePointer(child: fx)),
      ]),
    );
  }
}
