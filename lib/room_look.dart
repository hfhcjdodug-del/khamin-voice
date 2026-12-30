import 'asset_store.dart';
import 'widgets/net_image.dart';
import 'package:flutter/material.dart';

/// صورة خلفية: رابط شبكة، أو 'asset:مسار' لخلفية مضمّنة في التطبيق.
Widget bgImage(String url, {BoxFit fit = BoxFit.cover, Widget Function(BuildContext, Object, StackTrace?)? errorBuilder}) {
  if (url.startsWith('asset:')) {
    return Image.asset(url.substring(6), fit: fit, errorBuilder: errorBuilder);
  }
  return NetImage(url, fit: fit, errorBuilder: errorBuilder);
}

/// خلفيات الغرفة الجاهزة (المعرّف يُحفظ في rooms.bg_preset).
class RoomBgPreset {
  final String id;
  final String name;
  final Gradient gradient;
  const RoomBgPreset(this.id, this.name, this.gradient);
}

const roomBgPresets = <RoomBgPreset>[
  RoomBgPreset('night', 'ليل النجوم', LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xFF0A2A66), Color(0xFF1B4A9C), Color(0xFF0C2252)], stops: [0, 0.5, 1])),
  RoomBgPreset('violet', 'بنفسجي', LinearGradient(
      begin: Alignment.topRight, end: Alignment.bottomLeft,
      colors: [Color(0xFF1E1B4B), Color(0xFF6D28D9), Color(0xFFBE185D)], stops: [0, 0.6, 1])),
  RoomBgPreset('teal', 'أزرق مخضر', LinearGradient(
      begin: Alignment.topRight, end: Alignment.bottomLeft,
      colors: [Color(0xFF0F172A), Color(0xFF0E7490), Color(0xFF134E4A)], stops: [0, 0.7, 1])),
  RoomBgPreset('pink', 'وردي', LinearGradient(
      begin: Alignment.topRight, end: Alignment.bottomLeft,
      colors: [Color(0xFF3B0764), Color(0xFFBE185D)])),
  RoomBgPreset('indigo', 'نيلي', LinearGradient(
      begin: Alignment.topRight, end: Alignment.bottomLeft,
      colors: [Color(0xFF111827), Color(0xFF312E81), Color(0xFF7C3AED)], stops: [0, 0.6, 1])),
  RoomBgPreset('galaxy', 'مجرة', RadialGradient(
      center: Alignment(0.4, -0.6), radius: 1.2,
      colors: [Color(0xFFC4B5FD), Color(0xFF4C1D95), Color(0xFF0A0618)], stops: [0, 0.45, 0.85])),
  RoomBgPreset('amber', 'ذهبي', LinearGradient(
      begin: Alignment.topRight, end: Alignment.bottomLeft,
      colors: [Color(0xFF451A03), Color(0xFFB45309), Color(0xFF7C2D12)], stops: [0, 0.6, 1])),
  RoomBgPreset('green', 'أخضر', LinearGradient(
      begin: Alignment.topRight, end: Alignment.bottomLeft,
      colors: [Color(0xFF052E16), Color(0xFF15803D), Color(0xFF064E3B)], stops: [0, 0.6, 1])),
];

RoomBgPreset roomBgOf(String? id) =>
    roomBgPresets.firstWhere((p) => p.id == id, orElse: () => roomBgPresets.first);

/// خلفية الغرفة: صورة مرفوعة إن وجدت وإلا التدرّج الجاهز.
class RoomBackground extends StatelessWidget {
  final String? preset;
  final String? url;
  final double dim;
  const RoomBackground({super.key, this.preset, this.url, this.dim = 0.35});

  @override
  Widget build(BuildContext context) {
    final grad = DecoratedBox(decoration: BoxDecoration(gradient: roomBgOf(preset).gradient));
    return Stack(fit: StackFit.expand, children: [
      if (url != null && url!.isNotEmpty)
        bgImage(url!, errorBuilder: (_, __, ___) => grad)
      else
        grad,
      if ((url == null || url!.isEmpty) && roomBgOf(preset).id == 'night')
        const CustomPaint(painter: _StarsPainter()),
      ColoredBox(color: Colors.black.withValues(alpha: (url == null || url!.isEmpty) && roomBgOf(preset).id == 'night' ? 0.0 : dim)),
    ]);
  }
}

/// نجوم ثابتة (بذرة ثابتة حتى لا تتغير بين إعادات الرسم).
class _StarsPainter extends CustomPainter {
  const _StarsPainter();
  @override
  void paint(Canvas canvas, Size size) {
    var seed = 20241208;
    double rnd() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    }

    final p = Paint();
    for (var i = 0; i < 150; i++) {
      final x = rnd() * size.width;
      final y = rnd() * size.height * 0.9;
      final r = rnd() < 0.12 ? 1.6 : (rnd() < 0.5 ? 1.0 : 0.7);
      p.color = Colors.white.withValues(alpha: 0.35 + rnd() * 0.65);
      canvas.drawCircle(Offset(x, y), r, p);
    }
    // أشجار داكنة شبه شفافة في الأسفل
    final t = Paint()..color = const Color(0xFF02081C).withValues(alpha: 0.28);
    final path = Path()
      ..moveTo(size.width, size.height)
      ..lineTo(size.width, size.height * 0.45)
      ..lineTo(size.width * 0.9, size.height * 0.62)
      ..lineTo(size.width * 0.94, size.height * 0.62)
      ..lineTo(size.width * 0.82, size.height * 0.8)
      ..lineTo(size.width * 0.86, size.height * 0.8)
      ..lineTo(size.width * 0.7, size.height)
      ..close();
    canvas.drawPath(path, t);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// خلفيات المايكات (rooms.mic_skin).
const micSkinIds = ['none', 'neon', 'gold', 'galaxy', 'crystal', 'emerald'];
const micSkinNames = {
  'none': 'بدون',
  'neon': 'نيون',
  'gold': 'ذهبي',
  'galaxy': 'مجرة',
  'crystal': 'بلّور',
  'emerald': 'زمرد',
};

Gradient? _skinGradient(String id) {
  switch (id) {
    case 'neon':
      return const RadialGradient(colors: [
        Colors.transparent, Colors.transparent, Color(0xD98B5CF6), Color(0x80EC4899), Colors.transparent,
      ], stops: [0, 0.52, 0.6, 0.7, 0.78]);
    case 'gold':
      return const SweepGradient(colors: [
        Color(0xFFF59E0B), Color(0xFFFDE68A), Color(0xFFF59E0B), Color(0xFFB45309), Color(0xFFF59E0B),
      ]);
    case 'galaxy':
      return const RadialGradient(
          center: Alignment(0, -0.4), colors: [Color(0xFF6366F1), Color(0xFF1E1B4B)], stops: [0, 0.7]);
    case 'crystal':
      return const SweepGradient(colors: [
        Color(0xFF22D3EE), Color(0xFF3B82F6), Color(0xFF8B5CF6), Color(0xFF22D3EE),
      ]);
    case 'emerald':
      return const RadialGradient(colors: [
        Colors.transparent, Colors.transparent, Color(0xCC34D399), Colors.transparent,
      ], stops: [0, 0.5, 0.6, 0.78]);
  }
  return null;
}

/// طبقة خلف صورة الشخص على المقعد. [size] قطر الصورة.
class MicSkin extends StatelessWidget {
  final String skin;
  final String? url;
  final double size;
  const MicSkin({super.key, required this.skin, this.url, required this.size});

  @override
  Widget build(BuildContext context) {
    final d = size * 1.32;
    final hasImg = url != null && url!.isNotEmpty;
    final g = hasImg ? null : _skinGradient(skin);
    if (!hasImg && g == null) return SizedBox(width: d, height: d);
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: g,
        border: hasImg ? Border.all(color: Colors.white54, width: 2) : null,
        image: hasImg ? DecorationImage(image: AssetStore.image(url!), fit: BoxFit.cover) : null,
      ),
    );
  }
}
