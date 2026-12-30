import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../asset_store.dart';

/// بديل Image.network: تخزين على القرص + فك ترميز بحجم العرض فقط (أسرع وأخف ذاكرة).
class NetImage extends StatelessWidget {
  final String url;
  final BoxFit? fit;
  final double? width, height;
  final Alignment alignment;
  final Color? color;
  final BlendMode? colorBlendMode;
  final FilterQuality filterQuality;
  final int? cacheWidth;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;

  const NetImage(this.url,
      {super.key,
      this.fit,
      this.width,
      this.height,
      this.alignment = Alignment.center,
      this.color,
      this.colorBlendMode,
      this.filterQuality = FilterQuality.low,
      this.cacheWidth,
      this.errorBuilder});

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    int? mw = cacheWidth;
    if (mw == null && width != null && width!.isFinite) mw = (width! * dpr).round();
    mw ??= 900;
    final file = AssetStore.local(url);
    if (file != null) {
      return Image.file(file,
          fit: fit,
          width: width,
          height: height,
          alignment: alignment,
          color: color,
          colorBlendMode: colorBlendMode,
          filterQuality: filterQuality,
          cacheWidth: mw,
          gaplessPlayback: true,
          errorBuilder: errorBuilder ?? (_, __, ___) => const SizedBox.shrink());
    }
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      color: color,
      colorBlendMode: colorBlendMode,
      filterQuality: filterQuality,
      memCacheWidth: mw,
      fadeInDuration: const Duration(milliseconds: 120),
      fadeOutDuration: Duration.zero,
      placeholder: (_, __) => const SizedBox.shrink(),
      errorWidget: (c, u, e) => errorBuilder != null ? errorBuilder!(c, e, null) : const SizedBox.shrink(),
    );
  }
}
