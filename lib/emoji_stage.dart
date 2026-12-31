import 'dart:async';

import 'package:flutter/material.dart';

import 'main.dart';
import 'svga.dart';
import 'theme.dart';
import 'widgets/net_image.dart';

/// كتالوج الإيموجي المتحرك والألعاب والسحر (حزم + عناصر) من قاعدة البيانات.
class EmojiCatalog {
  static List<Map<String, dynamic>> packs = [];
  static List<Map<String, dynamic>> items = [];
  static bool loaded = false;

  static Future<void> load({bool force = false}) async {
    if (loaded && !force) return;
    try {
      packs = List<Map<String, dynamic>>.from(await supa.from('emoji_packs').select().order('sort').order('created_at'));
      items = List<Map<String, dynamic>>.from(await supa.from('emoji_items').select().order('sort').order('created_at'));
      loaded = true;
    } catch (_) {}
  }

  static List<Map<String, dynamic>> packsOf(String kind, {bool onlyActive = true}) =>
      packs.where((p) => p['kind'] == kind && (!onlyActive || p['active'] == true)).toList();

  static List<Map<String, dynamic>> itemsOf(String packId, {bool onlyActive = true}) =>
      items.where((i) => i['pack_id'] == packId && (!onlyActive || i['active'] == true)).toList();
}

String emojiPriceLabel(Map<String, dynamic> it) {
  final p = (it['price'] as num?)?.toInt() ?? 0;
  final c = '${it['currency'] ?? 'free'}';
  if (c == 'free' || p <= 0) return 'مجاني';
  return c == 'gems' ? '💎 $p' : '🪙 $p';
}

/// يعرض حركة إيموجي/لعبة فوق مايك أو خلفه (حسب placement). meta من رسالة kind=emoji.
/// الحجم والإزاحة نسبة إلى [size] (قطر صورة المايك).
class EmojiFxWidget extends StatefulWidget {
  final Map<String, dynamic> meta;
  final double size;
  final bool behind;
  final VoidCallback? onDone;
  final bool status; // للاستوديو
  const EmojiFxWidget({super.key, required this.meta, required this.size, this.behind = false, this.onDone, this.status = false});

  @override
  State<EmojiFxWidget> createState() => _EmojiFxWidgetState();
}

class _EmojiFxWidgetState extends State<EmojiFxWidget> {
  int _stage = 0; // 0 = الحركة الأساسية (أو التدحرج)، 1 = نتيجة اللعبة

  String get _url => '${widget.meta['url'] ?? ''}';
  String get _res => '${widget.meta['result_url'] ?? ''}';
  bool get _isGame => _res.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_url.isEmpty && _isGame) _stage = 1;
  }

  double _n(String k, double d) => (widget.meta[k] as num?)?.toDouble() ?? d;

  @override
  Widget build(BuildContext context) {
    final isBehind = '${widget.meta['placement'] ?? 'front'}' == 'behind';
    if (isBehind != widget.behind) return const SizedBox.shrink();
    final src = _stage == 0 ? _url : _res;
    if (src.isEmpty) return const SizedBox.shrink();
    final sc = _n('scale', 1.6);
    final box = widget.size * sc;
    return Positioned.fill(
      child: IgnorePointer(
        child: OverflowBox(
          maxWidth: double.infinity,
          maxHeight: double.infinity,
          child: Transform.translate(
            offset: Offset(_n('dx', 0) * widget.size, _n('dy', 0) * widget.size),
            child: SizedBox(
              width: box,
              height: box,
              child: SvgaView(
                key: ValueKey('$src#$_stage'),
                src: src,
                loop: _stage == 1 || !_isGame,
                status: widget.status,
                onDone: () {
                  if (_stage == 0 && _isGame) {
                    if (mounted) setState(() => _stage = 1);
                  }
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// رسالة خطأ تظهر فوق اللوحة المنبثقة (الإشعار السفلي يختفي خلفها).
void showSendError(BuildContext context, String msg) => showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(content: Text(msg), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('حسناً'))]),
    );

/// مدة بقاء التأثير على المايك بالمللي ثانية.
int emojiFxDurationMs(Map<String, dynamic> meta) {
  final base = (meta['ms'] as num?)?.toInt() ?? 3000;
  final isGame = '${meta['result_url'] ?? ''}'.isNotEmpty;
  return isGame ? base + 4000 : base;
}

/// شبكة عناصر قابلة للنقر (للوحة الإيموجي وللسحر).
class EmojiItemGrid extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final void Function(Map<String, dynamic>) onTap;
  const EmojiItemGrid({super.key, required this.items, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final w = (MediaQuery.of(context).size.width - 32) / 4;
    return Wrap(runSpacing: 10, children: [
      for (final it in items)
        SizedBox(
          width: w,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onTap(it),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(color: const Color(0xFFF4F6FB), borderRadius: BorderRadius.circular(16)),
                clipBehavior: Clip.antiAlias,
                child: emojiThumb(it),
              ),
              const SizedBox(height: 3),
              Text('${it['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF1F1650))),
              Text(emojiPriceLabel(it), style: const TextStyle(fontSize: 10.5, color: Color(0xFFB45309), fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
    ]);
  }
}

Widget emojiThumb(Map<String, dynamic> it) {
  final cover = '${it['cover_url'] ?? ''}';
  if (cover.isNotEmpty) return NetImage(cover, fit: BoxFit.cover);
  final s = '${it['svga_url'] ?? ''}';
  if (s.isNotEmpty) return SvgaView(key: ValueKey('t$s'), src: s, loop: true, maxDim: 160, status: true);
  final r = (it['result_urls'] as List?) ?? const [];
  if (r.isNotEmpty) return SvgaView(key: ValueKey('t${r.first}'), src: '${r.first}', loop: true, maxDim: 160, status: true);
  return const Center(child: Icon(Icons.emoji_emotions_outlined, color: Colors.black38));
}

/// لوحة الإيموجي المتحرك في الغرفة: تبويب لكل حزمة، والنقر يُرسل الحركة فوق المايك.
Future<void> showEmojiPicker(BuildContext context, {required String roomId}) async {
  await EmojiCatalog.load(force: true);
  if (!context.mounted) return;
  final packs = [...EmojiCatalog.packsOf('emoji'), ...EmojiCatalog.packsOf('game')]
      .where((p) => EmojiCatalog.itemsOf('${p['id']}').isNotEmpty)
      .toList();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: Colors.black54,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (c) => _EmojiPickerSheet(roomId: roomId, packs: packs),
  );
}

class _EmojiPickerSheet extends StatefulWidget {
  final String roomId;
  final List<Map<String, dynamic>> packs;
  const _EmojiPickerSheet({required this.roomId, required this.packs});
  @override
  State<_EmojiPickerSheet> createState() => _EmojiPickerSheetState();
}

class _EmojiPickerSheetState extends State<_EmojiPickerSheet> {
  int _tab = 0;
  bool _busy = false;

  Future<void> _send(Map<String, dynamic> it) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await supa.rpc('send_emoji', params: {'p_room': widget.roomId, 'p_item': it['id']});
      if (mounted) Navigator.pop(context);
    } catch (e) {
      final s = '$e';
      if (mounted) {
        setState(() => _busy = false);
        showSendError(context, s.contains('not enough gems') ? 'رصيد الماسات لا يكفي' : s.contains('not enough') ? 'رصيدك لا يكفي' : friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final packs = widget.packs;
    final tabColor = const Color(0xFF7C3AED);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: packs.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: Text('لا توجد إيموجيات متحركة بعد — قريباً', style: TextStyle(color: Colors.black54))),
                )
              : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: packs.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => ChoiceChip(
                        label: Text('${packs[i]['name']}'),
                        selected: _tab == i,
                        selectedColor: tabColor.withValues(alpha: 0.18),
                        onSelected: (_) => setState(() => _tab = i),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: EmojiItemGrid(items: EmojiCatalog.itemsOf('${packs[_tab]['id']}'), onTap: _send),
                    ),
                  ),
                ]),
        ),
      ),
    );
  }
}
