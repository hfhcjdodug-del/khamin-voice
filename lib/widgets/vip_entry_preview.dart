import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../store_meta.dart';
import '../fx_slots.dart';
import '../svga.dart';

/// معاينة دخولية VIP4+: صورة ثابتة، وعند النقر تعمل الحركة مصغّرة مكان الصورة ثم تعود الصورة.
class VipEntryPreview extends StatefulWidget {
  final int level;
  final double height;
  const VipEntryPreview({super.key, required this.level, this.height = 230});
  @override
  State<VipEntryPreview> createState() => _VipEntryPreviewState();
}

class _VipEntryPreviewState extends State<VipEntryPreview> {
  bool _play = false;
  String? _err;

  @override
  Widget build(BuildContext context) {
    final slot = FxSlots.active('entry:vip${widget.level}');
    final src = slot?.url ?? kVipEntrySvga[widget.level];
    if (src == null) return const SizedBox.shrink();
    final h = widget.height;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      GestureDetector(
        onTap: () => setState(() {
          _err = null;
          _play = !_play;
        }),
        child: SizedBox(
          height: h,
          width: h * 9 / 16 + 40,
          child: Stack(alignment: Alignment.center, children: [
            if (!_play)
              slot?.cover != null
                  ? Image(image: CachedNetworkImageProvider(slot!.cover!), height: h, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink())
                  : (kVipEntrySvga.containsKey(widget.level) && slot == null)
                      ? Image.asset('assets/vip/entry_${widget.level}.webp', height: h, fit: BoxFit.contain)
                      : Container(
                          width: h * 9 / 16,
                          height: h,
                          decoration: BoxDecoration(color: const Color(0xFF14101F), borderRadius: BorderRadius.circular(16)),
                        ),
            if (_play)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: h * 9 / 16,
                  height: h,
                  color: const Color(0xFF14101F),
                  child: SvgaView(
                    key: ValueKey('vipfx${widget.level}$_play'),
                    src: src,
                    sound: true,
                    onDone: () {
                      if (mounted) setState(() => _play = false);
                    },
                    onFail: (e) {
                      if (mounted) setState(() {
                        _play = false;
                        _err = 'تعذر تشغيل الحركة';
                      });
                    },
                    cover: slot?.fullscreen ?? true,
                  ),
                ),
              ),
            if (!_play)
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 32),
              ),
          ]),
        ),
      ),
      const SizedBox(height: 4),
      Text(_err ?? (_play ? 'اضغط للإيقاف' : 'اضغط على الصورة لمشاهدة الحركة'),
          style: TextStyle(fontSize: 11.5, color: _err == null ? const Color(0xFF6B7280) : const Color(0xFFB91C1C))),
    ]);
  }
}
