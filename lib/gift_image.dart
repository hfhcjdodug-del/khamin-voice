import 'package:flutter/material.dart';
import 'asset_store.dart';
import 'widgets/net_image.dart';
import 'package:lottie/lottie.dart';

/// صورة الهدية: من داخل التطبيق (asset:gifts/5.png) أو رابط مرفوع، وإلا الرمز البديل.
/// الروابط المنتهية بـ .json تُعرض كحركة Lottie، وGIF/WebP المتحركة تتحرك تلقائياً.
class GiftImage extends StatelessWidget {
  final String? image;
  final String emoji;
  final double size;
  const GiftImage({super.key, this.image, this.emoji = '🎁', this.size = 48});

  static bool isLottie(String? u) => u != null && u.toLowerCase().split('?').first.endsWith('.json');

  @override
  Widget build(BuildContext context) {
    final fallback = Text(emoji, style: TextStyle(fontSize: size * 0.8));
    final img = image;
    if (img == null || img.isEmpty) return SizedBox(width: size, height: size, child: Center(child: fallback));
    if (img.startsWith('asset:')) {
      return Image.asset('assets/${img.substring(6)}',
          width: size, height: size, fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback);
    }
    if (isLottie(img)) {
      final file = AssetStore.local(img);
      if (file != null) {
        return Lottie.file(file, width: size, height: size, fit: BoxFit.contain, repeat: true, errorBuilder: (_, __, ___) => SizedBox(width: size, height: size, child: Center(child: fallback)));
      }
      return _CachedLottie(key: ValueKey(img), url: img, size: size, fallback: fallback);
    }
    return NetImage(img,
        width: size, height: size, fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback);
  }
}

/// ينزّل حركة Lottie مرة واحدة ثم يقرأها من الهاتف.
class _CachedLottie extends StatefulWidget {
  final String url;
  final double size;
  final Widget fallback;
  const _CachedLottie({super.key, required this.url, required this.size, required this.fallback});
  @override
  State<_CachedLottie> createState() => _CachedLottieState();
}

class _CachedLottieState extends State<_CachedLottie> {
  late final _file = AssetStore.fetch(widget.url);

  @override
  Widget build(BuildContext context) {
    final empty = SizedBox(width: widget.size, height: widget.size, child: Center(child: widget.fallback));
    return FutureBuilder(
      future: _file,
      builder: (_, s) => s.data == null
          ? empty
          : Lottie.file(s.data!, width: widget.size, height: widget.size, fit: BoxFit.contain, repeat: true, errorBuilder: (_, __, ___) => empty),
    );
  }
}
