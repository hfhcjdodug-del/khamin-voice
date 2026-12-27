import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// موضع اسم صاحب الدخولية داخل لوحة الدخولية. القيم نسب من أبعاد لوحة الـSVGA نفسها،
/// فيبقى الاسم في مكانه مهما كان حجم الشاشة. يحددها المدير من محاكاة الدخوليات.
class EntryTune {
  final double x, y, w, size;
  final String color, font;
  const EntryTune({this.x = 0.5, this.y = 0.8, this.w = 0.6, this.size = 0.055, this.color = 'gold', this.font = ''});

  EntryTune copyWith({double? x, double? y, double? w, double? size, String? color, String? font}) =>
      EntryTune(x: x ?? this.x, y: y ?? this.y, w: w ?? this.w, size: size ?? this.size, color: color ?? this.color, font: font ?? this.font);

  static const _defaults = <String, EntryTune>{
    'super': EntryTune(x: 0.5, y: 0.84, w: 0.52, size: 0.055),
    'vip:4': EntryTune(x: 0.5, y: 0.85, w: 0.6, size: 0.055),
    'vip:5': EntryTune(x: 0.5, y: 0.85, w: 0.6, size: 0.055),
    'vip:6': EntryTune(x: 0.5, y: 0.85, w: 0.6, size: 0.055),
    'namebadge:vip6': EntryTune(x: 0.5, y: 0.5, w: 0.62, size: 0.07),
  };

  static final Map<String, EntryTune> _m = {};
  static bool _loaded = false;

  static bool isTuned(String key) => _m.containsKey(key);
  static EntryTune of(String key) => _m[key] ?? _defaults[key] ?? const EntryTune();

  static Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    try {
      final r = await Supabase.instance.client.from('entry_tune').select();
      _m.clear();
      for (final e in List<Map<String, dynamic>>.from(r)) {
        _m['${e['key']}'] = EntryTune(
            x: (e['x'] as num).toDouble(),
            y: (e['y'] as num).toDouble(),
            w: (e['w'] as num).toDouble(),
            size: (e['size'] as num).toDouble(),
            color: '${e['color']}',
            font: '${e['font']}');
      }
      _loaded = true;
    } catch (_) {}
  }

  static Future<void> save(String key, EntryTune t) async {
    await Supabase.instance.client.from('entry_tune').upsert({
      'key': key,
      'x': t.x,
      'y': t.y,
      'w': t.w,
      'size': t.size,
      'color': t.color,
      'font': t.font,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
    _m[key] = t;
  }

  static Future<void> reset(String key) async {
    await Supabase.instance.client.from('entry_tune').delete().eq('key', key);
    _m.remove(key);
  }
}

const kEntryFonts = <String>[
  '', 'Cairo', 'Tajawal', 'Lalezar', 'Reem Kufi', 'Aref Ruqaa', 'El Messiri', 'Changa', 'Lemonada', 'Rakkas', 'Katibeh', 'Amiri', 'Almarai', 'Markazi Text'
];

const kEntryColors = <String, List<Color>>{
  'gold': [Color(0xFFFFF3B0), Color(0xFFF5C76A), Color(0xFFB8860B)],
  'white': [Colors.white, Color(0xFFF3F4F6), Color(0xFFD1D5DB)],
  'rose': [Color(0xFFFFE4EC), Color(0xFFFF7AA8), Color(0xFFD6336C)],
  'ice': [Color(0xFFE0F7FF), Color(0xFF7DD3FC), Color(0xFF0EA5E9)],
  'violet': [Color(0xFFF3E8FF), Color(0xFFC084FC), Color(0xFF7E22CE)],
  'fire': [Color(0xFFFFF1B8), Color(0xFFFF9A3C), Color(0xFFE11D48)],
};

TextStyle _entryFont(String font, double size) {
  const base = TextStyle(fontWeight: FontWeight.w900, decoration: TextDecoration.none, height: 1.1);
  if (font.isEmpty) return base.copyWith(fontSize: size);
  try {
    return GoogleFonts.getFont(font, textStyle: base.copyWith(fontSize: size, fontWeight: FontWeight.w800));
  } catch (_) {
    return base.copyWith(fontSize: size);
  }
}

/// الاسم مطبوعاً داخل لوحة الدخولية: تدرج لوني + حدّ داكن + ظل. [canvas] هو مستطيل لوحة الـSVGA داخل الودجت.
Positioned entryNameOverlay(Rect canvas, EntryTune t, String name) {
  final fs = t.size * canvas.width;
  final bw = t.w * canvas.width;
  final bh = fs * 1.9;
  final cols = kEntryColors[t.color] ?? kEntryColors['gold']!;
  final style = _entryFont(t.font, fs);
  return Positioned(
    left: canvas.left + t.x * canvas.width - bw / 2,
    top: canvas.top + t.y * canvas.height - bh / 2,
    width: bw,
    height: bh,
    child: IgnorePointer(
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Stack(alignment: Alignment.center, children: [
            Text(name,
                maxLines: 1,
                style: style.copyWith(
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = fs * 0.16
                      ..strokeJoin = StrokeJoin.round
                      ..color = const Color(0xFF2A1200),
                    shadows: const [Shadow(color: Colors.black87, blurRadius: 8, offset: Offset(0, 2))])),
            Text(name,
                maxLines: 1,
                style: style.copyWith(
                    foreground: Paint()
                      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cols)
                          .createShader(Rect.fromLTWH(0, 0, bw, fs * 1.4)))),
          ]),
        ),
      ),
    ),
  );
}
