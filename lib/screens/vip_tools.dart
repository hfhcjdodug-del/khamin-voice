import 'package:cached_network_image/cached_network_image.dart';
import 'dart:math' as math;
import '../anim_frames.dart';
import '../widgets/net_image.dart';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../main.dart';
import '../mp3_trim.dart';
import '../media.dart';
import '../store_meta.dart';
import '../frame_tune.dart';
import '../svga.dart';
import '../super_admin.dart';
import '../entry_tune.dart';
import '../fx_slots.dart';
import '../honor.dart';
import '../honor_frames_meta.dart';
import '../theme.dart';
import '../widgets/gem_icon.dart';
import '../widgets/sheen.dart';

// ============================================================================
// أدوات مشتركة لميزات VIP
// ============================================================================

/// مستوى VIP الفعّال للمستخدم الحالي (0 إن لم يكن VIP).
Future<int> myVipLevel() async {
  try {
    final r = await supa.from('profiles').select('vip_level, vip_end').eq('id', myId).single();
    final end = DateTime.tryParse('${r['vip_end']}');
    if (end == null || !end.isAfter(DateTime.now())) return 0;
    final l = (r['vip_level'] as num?)?.toInt() ?? 0;
    return l <= 0 ? 1 : l;
  } catch (_) {
    return 0;
  }
}

/// يحذف ملفاً قديماً من Storage انطلاقاً من رابطه العام (إن كان لنا).
Future<void> deleteByUrl(String bucket, String? url) async {
  if (url == null) return;
  final key = '/object/public/$bucket/';
  final i = url.indexOf(key);
  if (i < 0) return;
  final path = Uri.decodeComponent(url.substring(i + key.length).split('?').first);
  if (!path.startsWith('$myId/')) return;
  try {
    await supa.storage.from(bucket).remove([path]);
  } catch (_) {}
}

String _mime(String ext) => switch (ext) {
      'gif' => 'image/gif',
      'webp' => 'image/webp',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'mp3' => 'audio/mpeg',
      'm4a' => 'audio/mp4',
      'aac' => 'audio/aac',
      'ogg' => 'audio/ogg',
      'wav' => 'audio/wav',
      _ => 'application/octet-stream',
    };

/// اختيار صورة من المعرض وضغطها ورفعها لمحادثة (VIP 3+). تعيد الرابط أو null.
Future<String?> pickAndUploadChatImage(BuildContext context) async {
  try {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 75);
    if (x == null) return null;
    final bytes = await x.readAsBytes();
    if (bytes.length > 4 * 1024 * 1024) {
      if (context.mounted) toast(context, 'الصورة كبيرة (الحد 4 ميغا)');
      return null;
    }
    final ext = extOf(x.name, ['jpg', 'jpeg', 'png', 'webp'], 'jpg');
    return await uploadMedia(
        bucket: 'avatars', folder: '$myId/chat', bytes: bytes, ext: ext, contentType: _mime(ext));
  } catch (e) {
    if (context.mounted) toast(context, friendlyError(e));
    return null;
  }
}

/// حذف صورة دردشة مؤقتة من التخزين (صور الغرف تُحذف بعد ثوانٍ لتوفير المساحة).
Future<void> removeChatImage(String url) async {
  try {
    final i = url.indexOf('/avatars/');
    if (i < 0) return;
    await supa.storage.from('avatars').remove([Uri.decodeComponent(url.substring(i + 9).split('?').first)]);
  } catch (_) {}
}

/// صورة داخل رسالة؛ تُكبَّر عند النقر.
class ChatImage extends StatelessWidget {
  final String url;
  const ChatImage(this.url, {super.key});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => showDialog<void>(
          context: context,
          builder: (d) => Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(10),
            child: GestureDetector(
              onTap: () => Navigator.pop(d),
              child: InteractiveViewer(child: NetImage(url, fit: BoxFit.contain)),
            ),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image(image: CachedNetworkImageProvider(url),
              width: 200,
              fit: BoxFit.cover,
              loadingBuilder: (c, w, p) => p == null
                  ? w
                  : const SizedBox(width: 200, height: 120, child: Center(child: CircularProgressIndicator(color: C.pink))),
              errorBuilder: (_, __, ___) => const SizedBox(
                  width: 200, height: 80, child: Center(child: Icon(Icons.broken_image_rounded, color: C.inkSoft)))),
        ),
      );
}

// نسبة قطر ثقب كل إطار VIP إلى عرض صورته (من الصور المقصوصة)
const _kHole = {1: 0.5852, 2: 0.5852, 3: 0.5921, 4: 0.5882, 5: 0.5846, 6: 0.5634};

/// صورة شخصية بإطار: إطار متجر مفعّل إن وُجد، وإلا إطار مستوى VIP تلقائياً.
/// حجم [size] هو قطر الصورة؛ الإطار يخرج حولها ويبقى ثابتاً في مكانه.
class FramedAvatar extends StatelessWidget {
  final Widget child;
  final double size;
  final String? frameUrl; // إطار صممه لاعب
  final String? selFrame; // كود إطار رسمي، 'hon' / 'hon:<رتبة>' للشرف، 'none' بدون إطار، أو null تلقائي
  final int vipLevel;
  final int honorPts; // نقاط الشرف لتحديد إطار المستوى
  final String? honorKey; // إجبار إطار شرف بعينه (للمحاكاة)
  final FrameTune? tune; // إجبار قيم الضبط (للمحاكاة)
  final String? userId; // لإظهار إطار Super Admin لصاحبه
  final bool forceSuper; // للمعاينة
  final bool speaking; // موجات الصوت أثناء الكلام
  final bool forceWave; // للمحاكاة
  final String? waveKey; // '2'..'6' أو 'super' (لإجبار الموجة في المحاكاة)
  final bool playIntro; // دخولية الإطار المتحرك (على المايك)
  const FramedAvatar(
      {super.key,
      required this.child,
      required this.size,
      this.frameUrl,
      this.selFrame,
      this.vipLevel = 0,
      this.honorPts = 0,
      this.honorKey,
      this.tune,
      this.userId,
      this.forceSuper = false,
      this.speaking = false,
      this.forceWave = false,
      this.waveKey,
      this.playIntro = false});

  /// مفتاح إطار الشرف المراد عرضه (مثل iron3) أو null.
  String? _honorKey() {
    final h = honorOf(honorPts);
    final sel = selFrame;
    if (sel != null && sel.startsWith('hon:')) {
      final t = sel.substring(4);
      final ti = kHonorTiers.indexWhere((x) => x.key == t);
      if (ti < 0 || h.idx < ti * 4 + 3) return null; // لا يُستعمل إطار رتبة لم تُكمل
      return '${kHonorTiers[ti].key}4';
    }
    if (h.idx < 0) return null;
    return '${kHonorTiers[h.tier].key}${h.sub + 1}';
  }

  @override
  Widget build(BuildContext context) {
    // الإطار المتحرك يغلب إطار Super Admin وغيره
    final af = AnimFrames.idOf(selFrame);
    final base = af != null
        ? AnimFrameRing(key: ValueKey('af$af'), id: af, size: size, playIntro: playIntro, child: child)
        : _buildFramed(context, (selFrame?.startsWith('af:') ?? false) ? null : selFrame);
    final wk = !(speaking || forceWave)
        ? null
        : waveKey ?? (SuperAdmins.has(userId) ? 'super' : (vipLevel >= 2 ? '${vipLevel.clamp(2, 6)}' : null));
    if (wk == null) {
      // نفس البنية مع الموجة وبدونها حتى لا تُعاد الدخولية عند الكلام
      if (af == null) return base;
      return SizedBox(width: size, height: size, child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [KeyedSubtree(key: const ValueKey('base'), child: base)]));
    }
    final slot = FxSlots.active('wave:${wk == 'super' ? 'super' : 'vip$wk'}') ?? FxSlots.active('wave:vip6');
    final src = slot?.url ?? kWaveDefaultSrc;
    final ar = (slot?.w != null && slot?.h != null && slot!.h! > 0) ? slot.w! / slot.h! : 1.0;
    var side = size / 0.58;
    var hgt = side / ar;
    var left = (size - side) / 2;
    var top = (size - hgt) / 2;
    final t = tune ?? FrameTune.of('wave:$wk');
    if (t.scale != 1 || t.dx != 0 || t.dy != 0) {
      final ns = side * t.scale, nh = hgt * t.scale;
      left = left - (ns - side) / 2 + t.dx * size;
      top = top - (nh - hgt) / 2 + t.dy * size;
      side = ns;
      hgt = nh;
    }
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        Positioned(key: const ValueKey('wave'), left: left, top: top, width: side, height: hgt, child: IgnorePointer(child: SvgaView(src: src, loop: true, maxDim: 256))),
        KeyedSubtree(key: const ValueKey('base'), child: base),
      ]),
    );
  }

  Widget _buildFramed(BuildContext context, String? selFrame) {
    if (selFrame != 'none' && (forceSuper || SuperAdmins.has(userId))) {
      var side = size / 0.43 * 0.96;
      var h = side * 296 / 338;
      var left = (size - side) / 2;
      var top = size / 2 - h * 150 / 296;
      final t = tune ?? FrameTune.of('super');
      if (t.scale != 1 || t.dx != 0 || t.dy != 0) {
        final ns = side * t.scale, nh = h * t.scale;
        left = left - (ns - side) / 2 + t.dx * size;
        top = top - (nh - h) / 2 + t.dy * size;
        side = ns;
        h = nh;
      }
      return SizedBox(
        width: size,
        height: size,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          child,
          Positioned(left: left, top: top, width: side, height: h, child: IgnorePointer(child: SvgaView(src: kSuperFrameSrc, loop: true))),
        ]),
      );
    }
    final custom = selFrame != 'none' && frameUrl != null && frameUrl!.isNotEmpty;
    final lvl = vipLevel.clamp(0, 6);
    final official = !custom && selFrame != null && kStoreFrameHole.containsKey(selFrame);
    final wantsHonor = !custom && !official && selFrame != 'none' && selFrame != null && selFrame!.startsWith('hon');
    final autoNull = selFrame == null || selFrame == 'auto';
    final useVip = !custom && !official && !wantsHonor && selFrame != 'none' && lvl > 0 && autoNull;
    final hk = honorKey ?? ((wantsHonor || (autoNull && !useVip && !custom && !official)) ? _honorKey() : null);
    if (!custom && !official && !useVip && (hk == null || !kHonorFrame.containsKey(hk))) {
      return SizedBox(width: size, height: size, child: child);
    }
    double side, left, top, h;
    double honorScale = 1;
    Widget img;
    final honorMode = hk != null && !custom && !official && !useVip;
    if (honorMode) {
      final m = kHonorFrame[hk]!;
      side = math.min(size / (m[0] * 1.06), size * 1.9);
      honorScale = (side * m[0] * 1.06 / size).clamp(0.5, 1.0);
      h = side * m[3];
      left = size / 2 - m[1] * side;
      top = size / 2 - m[2] * h;
      img = Image.asset('assets/honor_frames/$hk.png', fit: BoxFit.fill, filterQuality: FilterQuality.medium);
    } else {
      side = custom
          ? size * 1.4
          : official
              ? size / kStoreFrameHole[selFrame]! * 0.96
              : size / _kHole[lvl]! * 0.96;
      h = side;
      left = (size - side) / 2;
      top = (size - side) / 2;
      final vslot = useVip ? FxSlots.active('frame:vip$lvl') : null;
      if (vslot != null && (vslot.w ?? 0) > 0 && (vslot.h ?? 0) > 0) {
        h = side * vslot.h! / vslot.w!;
        top = (size - h) / 2;
      }
      img = vslot != null
          ? SvgaView(src: vslot.url!, loop: true)
          : custom
          ? NetImage(frameUrl!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox())
          : official
              ? Sheen(level: 3, child: Image.asset('assets/store/$selFrame.webp', fit: BoxFit.contain))
              : Sheen(level: lvl, child: Image.asset('assets/vip/frame_$lvl.png', fit: BoxFit.contain));
    }
    final tuneKey = custom ? null : official ? selFrame : (honorMode ? 'hon:$hk' : 'vip:$lvl');
    final t = tune ?? FrameTune.of(tuneKey);
    if (t.scale != 1 || t.dx != 0 || t.dy != 0) {
      final ns = side * t.scale, nh = h * t.scale;
      left = left - (ns - side) / 2 + t.dx * size;
      top = top - (nh - h) / 2 + t.dy * size;
      side = ns;
      h = nh;
    }
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        child,
        Positioned(
          left: left,
          top: top,
          width: side,
          height: h,
          child: IgnorePointer(child: img),
        ),
      ]),
    );
  }
}

/// الصورة الشخصية العادية مع إطار VIP/المتجر عند وجوده.
class VipAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final double size;
  final int vipLevel;
  final String? frameUrl;
  final String? selFrame;
  final int honorPts;
  const VipAvatar(
      {super.key, required this.name, this.url, this.size = 40, this.vipLevel = 0, this.frameUrl, this.selFrame, this.honorPts = 0});

  @override
  Widget build(BuildContext context) => FramedAvatar(
      size: size,
      vipLevel: vipLevel,
      frameUrl: frameUrl,
      selFrame: selFrame,
      honorPts: honorPts,
      child: Avatar(name: name, url: url, size: size));
}

/// معلومات VIP لمستخدم: المستوى الفعّال والإطار والاسم والصورة.
Future<Map<String, dynamic>> vipInfo(String uid) async {
  try {
    final r = await supa
        .from('profiles')
        .select('name, avatar_url, anim_url, vip_level, vip_end, frame_url, sel_frame, sel_entry, sel_bubble, honor_pts, verified')
        .eq('id', uid)
        .single();
    final end = DateTime.tryParse('${r['vip_end']}');
    final active = end != null && end.isAfter(DateTime.now());
    final l = (r['vip_level'] as num?)?.toInt() ?? 0;
    return {
      'name': r['name'] ?? '',
      'avatar': active && '${r['anim_url'] ?? ''}'.isNotEmpty ? r['anim_url'] : r['avatar_url'],
      'level': active ? (l <= 0 ? 1 : l.clamp(1, 6)) : 0,
      'frame': r['frame_url'],
      'honor': (r['honor_pts'] as num?)?.toInt() ?? 0,
      'selFrame': r['sel_frame'],
      'selEntry': r['sel_entry'],
      'selBubble': r['sel_bubble'],
    };
  } catch (_) {
    return {'name': '', 'avatar': null, 'level': 0, 'frame': null, 'selFrame': null, 'selEntry': null};
  }
}

/// أعمدة الملف الشخصي اللازمة لعرض مظهر VIP (تُستعمل في الرومات).
/// حجم موحّد لصورة الحساب (داخل الإطار) في كل التطبيق
const double kStdAvatar = 54;
/// حجم صورة المستخدم على مقعد الغرفة (الروم الواسع): أصغر من الحجم القياسي
const double kSeatAvatar = 44;

/// حجم الصورة في ملف المستخدم (أكبر قليلاً من المقعد لتبدو أجذب).
const double kProfileAvatar = 66;

const kVipCols = 'id, name, avatar_url, xp, vip_level, vip_end, frame_url, sel_frame, sel_entry, sel_bubble, honor_pts, fam_tag, fam_rank, fam_name, anim_url';

/// المستوى الفعّال (0 إن لم يكن VIP أو انتهى) من صف ملف شخصي.
int vipLevelOfRow(Map? r) {
  if (r == null) return 0;
  final end = DateTime.tryParse('${r['vip_end']}');
  if (end == null || !end.isAfter(DateTime.now())) return 0;
  final l = (r['vip_level'] as num?)?.toInt() ?? 0;
  return l <= 0 ? 1 : l.clamp(1, 6);
}

/// صورة الحساب: المتحركة لصاحب VIP إن رفعها، وإلا العادية.
String? vipPicture(Map? r) {
  final a = r?['anim_url'] as String?;
  return vipLevelOfRow(r) > 0 && a != null && a.isNotEmpty ? a : r?['avatar_url'] as String?;
}

/// صورة شخصية بمظهر VIP كاملاً (إطار) انطلاقاً من صف ملف شخصي.
Widget rowAvatar(Map? r, String name, double size, {bool speaking = false, bool ring = true, bool playIntro = false}) => FramedAvatar(
      key: !playIntro || r?['id'] == null ? null : ValueKey('av${r!['id']}'),
      playIntro: playIntro,
      size: size,
      userId: r?['id'] as String?,
      vipLevel: vipLevelOfRow(r),
      frameUrl: r?['frame_url'] as String?,
      selFrame: r?['sel_frame'] as String?,
      honorPts: (r?['honor_pts'] as num?)?.toInt() ?? 0,
      speaking: speaking,
      child: Avatar(name: name, url: vipPicture(r), size: size, speaking: speaking && ring),
    );

// ============================================================================
// الألقاب (صف الألقاب في الملف الشخصي) — تتسع لألقاب المستقبل
// ============================================================================

String? titleAsset(String code) {
  final m = RegExp(r'^vip([3-6])$').firstMatch(code);
  return m == null ? null : 'assets/vip/title_${m.group(1)}.png';
}

/// لقب VIP: ملف SVGA مرفوع من الاستوديو إن وُجد، وإلا الصورة المضمّنة (من VIP3).
class VipTitleImage extends StatelessWidget {
  final int level;
  final double height;
  const VipTitleImage({super.key, required this.level, this.height = 36});

  @override
  Widget build(BuildContext context) {
    if (level < 3 || level > 6) return const SizedBox.shrink();
    final s = FxSlots.active('title:vip$level');
    if (s != null && (s.w ?? 0) > 0 && (s.h ?? 0) > 0) {
      return SizedBox(width: height * s.w! / s.h!, height: height, child: SvgaView(src: s.url!, loop: true));
    }
    return Image.asset('assets/vip/title_$level.png', height: height, fit: BoxFit.contain);
  }
}

/// نافذة اللقب: نفس شكل نافذة لقب Super Admin لكن بعبارة «حاصل على VIP N».
void showVipTitleDialog(BuildContext context, int level) {
  showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A0A12), Color(0xFF1B0509)]),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFF5C76A), width: 1.6),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          VipTitleImage(level: level, height: 120),
          const SizedBox(height: 8),
          Text('حاصل على VIP $level',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFFFFE9A8), fontWeight: FontWeight.w900, fontSize: 17, height: 1.5)),
        ]),
      ),
    ),
  );
}

class TitlesRow extends StatelessWidget {
  final List<String> codes;
  final double height;
  final bool superAdmin; // لقب Super Admin يأتي أول الألقاب
  const TitlesRow({super.key, required this.codes, this.height = 36, this.superAdmin = false});

  @override
  Widget build(BuildContext context) {
    final items = codes.where((c) => titleAsset(c) != null).toList()..sort();
    if (items.isEmpty && !superAdmin) return const SizedBox.shrink();
    final off = superAdmin ? 1 : 0;
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: items.length + off,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          if (superAdmin && i == 0) return SuperTitle(height: height);
          final lv = int.parse(items[i - off].substring(3));
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => showVipTitleDialog(context, lv),
            child: VipTitleImage(level: lv, height: height),
          );
        },
      ),
    );
  }
}

// ============================================================================
// الدخولية: شريط يعبر الشاشة باسم المستخدم وصورته
// ============================================================================

// لكل مستوى: نسبة العرض/الارتفاع، مركز دائرة الصورة (x,y) وقطرها (نسب)، ومربع الاسم (x0,x1,y0,y1)
const _kEntry = {
  1: (4.799, 0.1382, 0.5405, 0.1186, 0.4197, 0.667, 0.3684, 0.7081),
  2: (4.9296, 0.1426, 0.5331, 0.1228, 0.419, 0.6758, 0.3467, 0.7136),
  3: (4.7018, 0.1525, 0.5595, 0.1195, 0.4273, 0.6741, 0.3899, 0.7248),
  4: (4.6776, 0.1487, 0.5469, 0.1204, 0.4256, 0.6773, 0.3738, 0.715),
  5: (4.4, 0.1558, 0.5603, 0.123, 0.418, 0.668, 0.3957, 0.7217),
  6: (4.1774, 0.1648, 0.5806, 0.1187, 0.4131, 0.666, 0.4315, 0.7258),
};

/// معاينة الدخولية الحركية: دائرة تحميل ثم الحركة، وعند الفشل يظهر سبب الخطأ (لا فراغ صامت).
class _FxPreview extends StatefulWidget {
  final String src;
  const _FxPreview({required this.src});
  @override
  State<_FxPreview> createState() => _FxPreviewState();
}

class _FxPreviewState extends State<_FxPreview> {
  String? _err;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    // إن لم تظهر الحركة خلال 6 ثوانٍ نعرض رسالة بدل الفراغ
    Future<void>.delayed(const Duration(seconds: 6), () {
      if (mounted && !_shown && _err == null) setState(() => _err = 'تأخر التحميل');
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_err != null) {
      return Center(child: Text('تعذر عرض الحركة\n$_err', textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Color(0xFFB91C1C))));
    }
    return Stack(children: [
      if (!_shown) const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2))),
      Positioned.fill(
        child: SvgaView(
          src: widget.src,
          loop: true,
          onFail: (e) {
            if (mounted) setState(() => _err = '$e');
          },
          onReady: () {
            if (mounted) setState(() => _shown = true);
          },
        ),
      ),
    ]);
  }
}

/// الشريط نفسه كعنصر ثابت (يُستخدم في الدخولية وفي معاينة شاشة VIP).
class EntryBanner extends StatelessWidget {
  final int level;
  final String name;
  final String? avatarUrl;
  final double width;
  final String? storeCode; // دخولية المتجر (اسم فقط بلا صورة)
  const EntryBanner(
      {super.key, required this.level, required this.name, this.avatarUrl, required this.width, this.storeCode});

  @override
  Widget build(BuildContext context) {
    if (storeCode != null && kStoreEntrySvga.containsKey(storeCode)) {
      // معاينة الدخولية الحركية: الحركة مكررة مع الاسم تحتها
      return SizedBox(
        width: width,
        height: width / 2.3,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(child: _FxPreview(src: kStoreEntrySvga[storeCode]!)),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ),
        ]),
      );
    }
    if (storeCode != null && kStoreEntry.containsKey(storeCode)) {
      final e = kStoreEntry[storeCode]!;
      final w = width, h = width / e.$1;
      return SizedBox(
        width: w,
        height: h,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
              child: Sheen(level: 3, child: Image.asset('assets/store/$storeCode.webp', fit: BoxFit.fill))),
          Positioned(
            left: e.$2 * w,
            width: (e.$3 - e.$2) * w,
            top: e.$4 * h,
            height: (e.$5 - e.$4) * h,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(name,
                  maxLines: 1,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                      shadows: [Shadow(blurRadius: 4, color: Colors.black87)])),
            ),
          ),
        ]),
      );
    }
    final e = _kEntry[level.clamp(1, 6)]!;
    final w = width, h = width / e.$1;
    final d = e.$4 * w * 1.06;
    return SizedBox(
      width: w,
      height: h,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: e.$2 * w - d / 2,
          top: e.$3 * h - d / 2,
          width: d,
          height: d,
          child: ClipOval(
            child: (avatarUrl ?? '').isEmpty
                ? Container(color: Colors.white24, child: const Icon(Icons.person_rounded, color: Colors.white70))
                : NetImage(avatarUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: Colors.white24)),
          ),
        ),
        Positioned.fill(
            child: Sheen(level: level.clamp(1, 6), child: Image.asset('assets/vip/entry_${level.clamp(1, 6)}.png', fit: BoxFit.fill))),
        Positioned(
          left: e.$5 * w,
          width: (e.$6 - e.$5) * w,
          top: e.$7 * h,
          height: (e.$8 - e.$7) * h,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(name,
                maxLines: 1,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                    shadows: [Shadow(blurRadius: 4, color: Colors.black87)])),
          ),
        ),
      ]),
    );
  }
}

/// يعرض الدخولية: تنزلق من حافة الشاشة اليمنى بسلاسة، تثبت قليلاً، ثم تعود إلى اليمين.
/// [entryCode]: كود دخولية متجر، أو 'none' بدون، أو null = دخولية مستوى VIP (إن وُجد).
Future<void> showVipEntrance(BuildContext context,
    {required int level, required String name, String? avatarUrl, String? entryCode}) async {
  final store = entryCode != null && kStoreEntry.containsKey(entryCode);
  if (entryCode == 'none') return;
  if (entryCode != null && kStoreEntrySvga.containsKey(entryCode)) {
    final ov = Overlay.maybeOf(context, rootOverlay: true);
    if (ov == null) return;
    final sw = MediaQuery.sizeOf(context).width;
    final sh = MediaQuery.sizeOf(context).height;
    late OverlayEntry fx;
    var closed = false;
    void close() {
      if (closed) return;
      closed = true;
      fx.remove();
    }

    fx = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: Stack(children: [
          Positioned(
            top: sh * 0.12,
            left: 0,
            width: sw,
            height: sw,
            child: SvgaView(
                src: kStoreEntrySvga[entryCode]!,
                sound: true,
                overlay: (r) => entryNameOverlay(r, EntryTune.of('store:$entryCode'), name),
                onDone: close,
                onFail: (_) => Future<void>.delayed(const Duration(seconds: 3), close)),
          ),
        ]),
      ),
    );
    ov.insert(fx);
    await Future<void>.delayed(const Duration(seconds: 12));
    close();
    return;
  }
  if (entryCode == null) {
    final lv = level.clamp(0, 6);
    final slot = FxSlots.active('entry:vip$lv');
    final builtIn = kVipEntrySvga[lv];
    if (slot != null || builtIn != null) {
      await showEntryFx(context,
          src: slot?.url ?? builtIn!,
          fullscreen: slot?.fullscreen ?? true,
          w: (slot?.w ?? 0).toDouble(),
          h: (slot?.h ?? 0).toDouble(),
          tuneKey: 'vip:$lv',
          name: name);
      return;
    }
  }
  if (!store && level < 1) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final screen = MediaQuery.sizeOf(context).width;
  final w = screen * 0.94;
  final top = MediaQuery.paddingOf(context).top + 70;
  final ctl = ValueNotifier<double>(1); // 1 = خارج الشاشة يميناً، 0 = في مكانه
  final entry = OverlayEntry(
    builder: (_) => ValueListenableBuilder<double>(
      valueListenable: ctl,
      builder: (_, v, __) => Positioned(
        top: top,
        left: (screen - w) / 2 + v * (screen + 20),
        width: w,
        child: IgnorePointer(
            child: EntryBanner(
                level: level, name: name, avatarUrl: avatarUrl, width: w, storeCode: store ? entryCode : null)),
      ),
    ),
  );
  overlay.insert(entry);
  Future<void> tween(double from, double to, int ms, Curve curve) async {
    const step = 16;
    final n = ms ~/ step;
    for (var i = 1; i <= n; i++) {
      ctl.value = from + (to - from) * curve.transform(i / n);
      await Future<void>.delayed(const Duration(milliseconds: step));
    }
    ctl.value = to;
  }

  try {
    await tween(1, 0, 700, Curves.easeOutCubic);
    await Future<void>.delayed(const Duration(milliseconds: 1800));
    await tween(0, 1, 650, Curves.easeInCubic);
  } finally {
    entry.remove();
  }
}

// ============================================================================
// ملفي المميز: صورة متحركة (VIP 1+) وموسيقى (VIP 2+)
// ============================================================================

class VipMediaScreen extends StatefulWidget {
  const VipMediaScreen({super.key});

  @override
  State<VipMediaScreen> createState() => _VipMediaScreenState();
}

class _VipMediaScreenState extends State<VipMediaScreen> {
  int _lvl = 0;
  String? _anim, _music, _title;
  bool _busy = false, _loading = true;
  AudioPlayer? _pl;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pl?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _lvl = await myVipLevel();
    try {
      final r = await supa.from('profiles').select('anim_url, music_url, music_title').eq('id', myId).single();
      _anim = r['anim_url'] as String?;
      _music = r['music_url'] as String?;
      _title = r['music_title'] as String?;
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _pickAnim() => _run(() async {
        final r = await FilePicker.platform.pickFiles(
            type: FileType.custom, allowedExtensions: ['gif', 'webp', 'png', 'jpg', 'jpeg'], withData: true);
        if (r == null || r.files.isEmpty) return;
        final f = r.files.first;
        final Uint8List? b = f.bytes;
        if (b == null) throw 'تعذّر قراءة الملف';
        if (b.length > 3 * 1024 * 1024) throw 'الحجم كبير، الحد الأقصى 3 ميغا';
        final ext = extOf(f.name, ['gif', 'webp', 'png', 'jpg', 'jpeg'], 'gif');
        final old = _anim;
        final url = await uploadMedia(
            bucket: 'avatars', folder: '$myId/anim', bytes: b, ext: ext, contentType: _mime(ext));
        await supa.rpc('set_vip_media', params: {'p_kind': 'anim', 'p_url': url});
        await deleteByUrl('avatars', old);
        if (mounted) toast(context, 'تم تحديث صورتك المتحركة ✨');
      });

  Future<void> _removeAnim() => _run(() async {
        final old = _anim;
        await supa.rpc('set_vip_media', params: {'p_kind': 'anim', 'p_url': ''});
        await deleteByUrl('avatars', old);
      });

  Future<void> _pickMusic() => _run(() async {
        final r = await FilePicker.platform
            .pickFiles(type: FileType.custom, allowedExtensions: ['mp3'], withData: true);
        if (r == null || r.files.isEmpty) return;
        final f = r.files.first;
        final Uint8List? b = f.bytes;
        if (b == null) throw 'تعذّر قراءة الملف';
        if (b.length > 25 * 1024 * 1024) throw 'الملف كبير جداً (الحد 25 ميغا)';
        final info = parseMp3(b);
        if (info == null) throw 'الملف غير مدعوم. اختر ملف MP3 صالحاً';
        if (!mounted) return;
        final clip = await showDialog<Uint8List>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _TrimDialog(bytes: b, info: info),
        );
        if (clip == null) return;
        final title = f.name.contains('.') ? f.name.substring(0, f.name.lastIndexOf('.')) : f.name;
        final old = _music;
        final url = await uploadMedia(
            bucket: 'songs', folder: '$myId/profile', bytes: clip, ext: 'mp3', contentType: 'audio/mpeg');
        await supa.rpc('set_vip_media', params: {'p_kind': 'music', 'p_url': url, 'p_title': title});
        await deleteByUrl('songs', old);
        await _stop();
        if (mounted) toast(context, 'تم تحديث موسيقى ملفك 🎵');
      });

  Future<void> _removeMusic() => _run(() async {
        final old = _music;
        await supa.rpc('set_vip_media', params: {'p_kind': 'music', 'p_url': ''});
        await deleteByUrl('songs', old);
        await _stop();
      });

  Future<void> _stop() async {
    try {
      await _pl?.stop();
    } catch (_) {}
    if (mounted) setState(() => _playing = false);
  }

  Future<void> _togglePlay() async {
    if (_music == null) return;
    try {
      if (_playing) {
        await _stop();
      } else {
        _pl ??= AudioPlayer();
        await _pl!.setReleaseMode(ReleaseMode.loop);
        await _pl!.play(UrlSource(_music!));
        if (mounted) setState(() => _playing = true);
      }
    } catch (_) {}
  }

  Widget _card({required IconData icon, required String title, required String sub, required Widget body, bool locked = false}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: C.line),
          boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 8, offset: Offset(0, 3))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: locked ? C.iconSoft : C.pink),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15))),
          ]),
          const SizedBox(height: 4),
          Text(sub, style: const TextStyle(color: C.inkSoft, fontSize: 12.5, height: 1.5)),
          const SizedBox(height: 12),
          body,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('ملفي المميز', style: TextStyle(fontWeight: FontWeight.w800))),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
              _card(
                icon: Icons.gif_box_rounded,
                title: 'صورة متحركة للملف الشخصي (VIP 1)',
                sub: 'تظهر بدل صورتك الثابتة في ملفك الشخصي. GIF أو WebP متحرك، الحد الأقصى 3 ميغا.',
                locked: _lvl < 1,
                body: _lvl < 1
                    ? const Text('تحتاج VIP 1 أو أعلى', style: TextStyle(color: C.inkMid, fontWeight: FontWeight.w700))
                    : Row(children: [
                        if (_anim != null)
                          ClipOval(child: NetImage(_anim!, width: 64, height: 64, fit: BoxFit.cover))
                        else
                          const CircleAvatar(radius: 32, backgroundColor: C.glass, child: Icon(Icons.person_rounded, color: C.inkSoft)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Wrap(spacing: 8, runSpacing: 6, children: [
                            FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: C.pink, visualDensity: VisualDensity.compact),
                                onPressed: _busy ? null : _pickAnim,
                                child: Text(_anim == null ? 'اختيار صورة' : 'تغيير')),
                            if (_anim != null)
                              OutlinedButton(
                                  style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                                  onPressed: _busy ? null : _removeAnim,
                                  child: const Text('إزالة')),
                          ]),
                        ),
                      ]),
              ),
              _card(
                icon: Icons.music_note_rounded,
                title: 'موسيقى ملفك الشخصي (VIP 2)',
                sub: 'يسمعها كل من يزور ملفك. ملف MP3 فقط. تختار مقطعاً مدته 20 ثانية كحد أقصى، ولا تُرفع الأغنية كاملة.',
                locked: _lvl < 2,
                body: _lvl < 2
                    ? const Text('تحتاج VIP 2 أو أعلى', style: TextStyle(color: C.inkMid, fontWeight: FontWeight.w700))
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (_music != null)
                          Row(children: [
                            IconButton.filled(
                              style: IconButton.styleFrom(backgroundColor: C.pink),
                              onPressed: _togglePlay,
                              icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(_title ?? 'موسيقاي',
                                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))),
                          ]),
                        const SizedBox(height: 8),
                        Wrap(spacing: 8, runSpacing: 6, children: [
                          FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: C.pink, visualDensity: VisualDensity.compact),
                              onPressed: _busy ? null : _pickMusic,
                              child: Text(_music == null ? 'اختيار أغنية' : 'تغيير الأغنية')),
                          if (_music != null)
                            OutlinedButton(
                                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                                onPressed: _busy ? null : _removeMusic,
                                child: const Text('إزالة')),
                        ]),
                      ]),
              ),
              if (_busy) const LinearProgressIndicator(color: C.pink),
            ]),
    );
  }
}

// ============================================================================
// الأيدي المميز (VIP 4: 4 أرقام، VIP 5: 3 أرقام، VIP 6: رقمان)
// ============================================================================

class VipIdScreen extends StatefulWidget {
  const VipIdScreen({super.key});

  @override
  State<VipIdScreen> createState() => _VipIdScreenState();
}

class _VipIdScreenState extends State<VipIdScreen> {
  int _lvl = 0;
  int _digits = 4;
  List<int> _ids = [];
  int? _myNum, _base;
  bool _busy = false, _loading = true;

  List<int> get _allowed => [if (_lvl >= 4) 4, if (_lvl >= 5) 3, if (_lvl >= 6) 2];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _lvl = await myVipLevel();
    await _me();
    if (_allowed.isNotEmpty) {
      _digits = _allowed.first;
      await _suggest();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _me() async {
    try {
      final r = await supa.from('profiles').select('num, base_num').eq('id', myId).single();
      _myNum = (r['num'] as num?)?.toInt();
      _base = (r['base_num'] as num?)?.toInt();
    } catch (_) {}
  }

  Future<void> _suggest() async {
    try {
      final r = await supa.rpc('vip_special_ids', params: {'p_digits': _digits}) as List;
      _ids = r.map((e) => ((e is Map ? e['num'] : e) as num).toInt()).toList();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() {});
  }

  Future<void> _choose(int n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('اعتماد الـ ID', style: TextStyle(fontWeight: FontWeight.w800)),
        content: Text('سيصبح رقمك $n ولا يمكن تغييره أو استخدامه من غيرك، ويبقى لك حتى ينتهي VIP ثم يعود رقمك الأصلي تلقائياً.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('اعتماد')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await supa.rpc('vip_set_id', params: {'p_num': n});
      await _me();
      if (mounted) toast(context, 'تم اعتماد الـ ID $n ✨');
      await _suggest();
    } catch (e) {
      if (mounted) {
        toast(context, e.toString().contains('id locked') ? 'لديك ID مميز بالفعل ولا يمكن تغييره حتى ينتهي VIP' : friendlyError(e));
      }
      await _suggest();
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('الـ ID المميز', style: TextStyle(fontWeight: FontWeight.w800))),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFFFFBEA), Color(0xFFFFEFC4)]),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFF1D58A)),
                ),
                child: Row(children: [
                  const Icon(Icons.tag_rounded, size: 32, color: Color(0xFFF5B82E)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('رقمك الحالي', style: TextStyle(color: C.inkMid, fontWeight: FontWeight.w700, fontSize: 13)),
                      Text('${_myNum ?? '-'}', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                      if (_base != null)
                        Text('رقمك الأصلي: $_base', style: const TextStyle(color: C.inkSoft, fontSize: 12)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              const Text(
                'VIP 4: ID من 4 أرقام · VIP 5: من 3 أرقام · VIP 6: من رقمين. يختفي الـ ID المميز عند انتهاء صلاحية VIP ويعود رقمك الأصلي.',
                style: TextStyle(color: C.inkSoft, fontSize: 12.5, height: 1.6),
              ),
              const SizedBox(height: 14),
              if (_allowed.isEmpty)
                const Text('تحتاج VIP 4 أو أعلى لاختيار ID مميز.', style: TextStyle(color: C.inkMid, fontWeight: FontWeight.w800))
              else ...[
                Row(children: [
                  for (final d in _allowed) ...[
                    ChoiceChip(
                      label: Text('$d أرقام'),
                      selected: _digits == d,
                      onSelected: (_) async {
                        setState(() => _digits = d);
                        await _suggest();
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Spacer(),
                  TextButton.icon(onPressed: _busy ? null : _suggest, icon: const Icon(Icons.refresh_rounded), label: const Text('اقتراحات جديدة')),
                ]),
                const SizedBox(height: 10),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final n in _ids)
                    GestureDetector(
                      onTap: _busy ? null : () => _choose(n),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF8DC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFF1D58A)),
                        ),
                        child: Text('$n', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF8A6508))),
                      ),
                    ),
                ]),
                if (_ids.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('لا توجد أرقام متاحة بهذا الطول حالياً.', style: TextStyle(color: C.inkSoft)),
                  ),
              ],
            ]),
    );
  }
}

// ============================================================================
// الإطارات: المتجر، إطاراتي، وعرض إطار للبيع (VIP 4)
// ============================================================================

class FramesScreen extends StatefulWidget {
  const FramesScreen({super.key});

  @override
  State<FramesScreen> createState() => _FramesScreenState();
}

class _FramesScreenState extends State<FramesScreen> {
  int _lvl = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    myVipLevel().then((l) {
      if (mounted) setState(() {
            _lvl = l;
            _loading = false;
          });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator(color: C.pink)));
    const canSell = false; // بيع الإطارات ملغى
    return DefaultTabController(
      length: canSell ? 3 : 2,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: const Text('الإطارات', style: TextStyle(fontWeight: FontWeight.w800)),
          bottom: TabBar(indicatorColor: C.pink, tabs: [
            const Tab(text: 'المتجر'),
            const Tab(text: 'إطاراتي'),
            if (canSell) const Tab(text: 'عرض إطار'),
          ]),
        ),
        body: TabBarView(children: [
          const PlayerFramesShopTab(),
          const _MyFramesTab(),
          if (canSell) const _SellFrameTab(),
        ]),
      ),
    );
  }
}

class PlayerFramesShopTab extends StatefulWidget {
  const PlayerFramesShopTab();

  @override
  State<PlayerFramesShopTab> createState() => PlayerFramesShopTabState();
}

class PlayerFramesShopTabState extends State<PlayerFramesShopTab> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('shop_frames') as List;
      if (mounted) setState(() => _items = r.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _buy(Map<String, dynamic> f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('شراء «${f['name']}»'),
        content: Text('السعر ${f['price']} جوهرة. هل تريد المتابعة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('شراء')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('buy_frame', params: {'p_id': f['id']});
      if (mounted) toast(context, 'تم الشراء 🎉 فعّله من «إطاراتي»');
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: C.pink));
    if (_items.isEmpty) {
      return const Center(child: Text('لا توجد إطارات في المتجر بعد', style: TextStyle(color: C.inkSoft)));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: GridView.builder(
        padding: const EdgeInsets.all(14),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.82),
        itemCount: _items.length,
        itemBuilder: (_, i) {
          final f = _items[i];
          final owned = f['owned'] == true;
          return Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: C.glass, borderRadius: BorderRadius.circular(18)),
            child: Column(children: [
              Expanded(child: _FramePreview(url: f['image_url'] as String)),
              const SizedBox(height: 6),
              Text('${f['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
              Text('من ${f['owner_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.inkSoft, fontSize: 11)),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: owned
                    ? const Center(child: Text('✓ تملكه', style: TextStyle(color: C.green, fontWeight: FontWeight.w800)))
                    : FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: C.pink, visualDensity: VisualDensity.compact),
                        onPressed: () => _buy(f),
                        child: GemAmount('${f['price']}', size: 14, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                      ),
              ),
            ]),
          );
        },
      ),
    );
  }
}

/// معاينة إطار على صورة دائرية افتراضية.
class _FramePreview extends StatelessWidget {
  final String url;
  const _FramePreview({required this.url});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (c, box) {
        final s = (box.maxHeight < box.maxWidth ? box.maxHeight : box.maxWidth) * 0.62;
        return Center(
          child: FramedAvatar(
            size: s,
            frameUrl: url,
            child: CircleAvatar(radius: s / 2, backgroundColor: Colors.white, child: const Icon(Icons.person_rounded, color: C.iconSoft)),
          ),
        );
      });
}

class _MyFramesTab extends StatefulWidget {
  const _MyFramesTab();

  @override
  State<_MyFramesTab> createState() => _MyFramesTabState();
}

class _MyFramesTabState extends State<_MyFramesTab> {
  List<Map<String, dynamic>> _items = [];
  String? _current;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa
          .from('user_frames')
          .select('frame_id, frames(id, name, image_url, status)')
          .eq('user_id', myId);
      _items = List<Map<String, dynamic>>.from(r)
          .map((e) => Map<String, dynamic>.from(e['frames'] as Map))
          .where((f) => f['status'] == 'approved')
          .toList();
      final p = await supa.from('profiles').select('frame_url').eq('id', myId).single();
      _current = p['frame_url'] as String?;
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _equip(String? id) async {
    try {
      await supa.rpc('equip_frame', params: {'p_id': id});
      await _load();
      if (mounted) toast(context, id == null ? 'تمت إزالة الإطار' : 'تم تفعيل الإطار ✨');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: C.pink));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(14), children: [
        if (_current != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(onPressed: () => _equip(null), icon: const Icon(Icons.block_rounded), label: const Text('إزالة الإطار الحالي')),
          ),
        if (_items.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 80),
            child: Center(child: Text('لا تملك إطارات بعد. اشترِ من المتجر.', style: TextStyle(color: C.inkSoft))),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.9),
            itemCount: _items.length,
            itemBuilder: (_, i) {
              final f = _items[i];
              final on = f['image_url'] == _current;
              return Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: C.glass,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: on ? C.pink : Colors.transparent, width: 2),
                ),
                child: Column(children: [
                  Expanded(child: _FramePreview(url: f['image_url'] as String)),
                  Text('${f['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: on ? C.green : C.pink, visualDensity: VisualDensity.compact),
                      onPressed: on ? null : () => _equip(f['id'] as String),
                      child: Text(on ? 'مفعّل' : 'تفعيل'),
                    ),
                  ),
                ]),
              );
            },
          ),
      ]),
    );
  }
}

class _SellFrameTab extends StatefulWidget {
  const _SellFrameTab();

  @override
  State<_SellFrameTab> createState() => _SellFrameTabState();
}

class _SellFrameTabState extends State<_SellFrameTab> {
  final _name = TextEditingController();
  final _price = TextEditingController(text: '100');
  Uint8List? _bytes;
  String _ext = 'png';
  bool _busy = false;
  List<Map<String, dynamic>> _mine = [];

  @override
  void initState() {
    super.initState();
    _loadMine();
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _loadMine() async {
    try {
      final r = await supa
          .from('frames')
          .select('id, name, image_url, price, status, reject_reason, sales')
          .eq('owner', myId)
          .order('created_at', ascending: false);
      if (mounted) setState(() => _mine = List<Map<String, dynamic>>.from(r));
    } catch (_) {}
  }

  Future<void> _pick() async {
    final r = await FilePicker.platform
        .pickFiles(type: FileType.custom, allowedExtensions: ['png', 'webp', 'gif'], withData: true);
    if (r == null || r.files.isEmpty) return;
    final f = r.files.first;
    if (f.bytes == null) return;
    if (f.bytes!.length > 2 * 1024 * 1024) {
      if (mounted) toast(context, 'الحجم كبير، الحد الأقصى 2 ميغا');
      return;
    }
    setState(() {
      _bytes = f.bytes;
      _ext = extOf(f.name, ['png', 'webp', 'gif'], 'png');
    });
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final price = int.tryParse(_price.text.trim()) ?? 0;
    if (_bytes == null) return toast(context, 'اختر صورة الإطار');
    if (name.length < 2) return toast(context, 'اكتب اسم الإطار');
    if (price < 10 || price > 100000) return toast(context, 'السعر بين 10 و 100000 جوهرة');
    setState(() => _busy = true);
    try {
      final url = await uploadMedia(
          bucket: 'avatars', folder: '$myId/frames', bytes: _bytes!, ext: _ext, contentType: _mime(_ext));
      await supa.rpc('submit_frame', params: {'p_name': name, 'p_url': url, 'p_price': price});
      if (mounted) {
        toast(context, 'أُرسل الإطار للمراجعة ✅');
        setState(() {
          _bytes = null;
          _name.clear();
        });
      }
      await _loadMine();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  String _st(String s) => switch (s) { 'approved' => 'منشور في المتجر', 'rejected' => 'مرفوض', _ => 'قيد المراجعة' };

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text(
        'صمّم إطاراً (PNG أو WebP أو GIF بخلفية شفافة وفراغ في المنتصف للصورة الشخصية)، حدّد سعره بالجواهر، وبعد موافقة الإدارة يُعرض في المتجر وتربح حصة من كل عملية بيع.',
        style: TextStyle(color: C.inkSoft, fontSize: 12.5, height: 1.6),
      ),
      const SizedBox(height: 12),
      GestureDetector(
        onTap: _busy ? null : _pick,
        child: Container(
          height: 150,
          decoration: BoxDecoration(color: C.glass, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line)),
          child: _bytes == null
              ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.add_photo_alternate_rounded, size: 36, color: C.iconSoft),
                  SizedBox(height: 6),
                  Text('اختيار صورة الإطار', style: TextStyle(color: C.inkSoft)),
                ]))
              : Padding(
                  padding: const EdgeInsets.all(8),
                  child: FramedAvatar(
                    size: 100,
                    child: const CircleAvatar(radius: 50, backgroundColor: Colors.white, child: Icon(Icons.person_rounded, color: C.iconSoft)),
                    frameUrl: null,
                  ),
                ),
        ),
      ),
      if (_bytes != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Center(child: Image.memory(_bytes!, height: 110)),
        ),
      const SizedBox(height: 12),
      TextField(controller: _name, maxLength: 30, decoration: const InputDecoration(labelText: 'اسم الإطار', counterText: '')),
      const SizedBox(height: 10),
      TextField(
        controller: _price,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(labelText: 'السعر بالجواهر (10 - 100000)'),
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: C.pink, padding: const EdgeInsets.symmetric(vertical: 13)),
        onPressed: _busy ? null : _submit,
        icon: _busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.send_rounded),
        label: const Text('إرسال للمراجعة', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      if (_mine.isNotEmpty) ...[
        const SizedBox(height: 22),
        const Text('إطاراتي المعروضة', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        const SizedBox(height: 8),
        for (final f in _mine)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: C.glass, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              NetImage(f['image_url'] as String, width: 48, height: 48, errorBuilder: (_, __, ___) => const Icon(Icons.image_rounded)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${f['name']} · ${f['price']} جوهرة', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(
                      '${_st('${f['status']}')}${f['status'] == 'approved' ? ' · بيع ${f['sales']} مرة' : ''}${f['status'] == 'rejected' && (f['reject_reason'] ?? '').toString().isNotEmpty ? ' — ${f['reject_reason']}' : ''}',
                      style: const TextStyle(color: C.inkSoft, fontSize: 12)),
                ]),
              ),
            ]),
          ),
      ],
    ]);
  }
}


/// نافذة اختيار مقطع (حتى 20 ثانية) من أغنية MP3
class _TrimDialog extends StatefulWidget {
  final Uint8List bytes;
  final Mp3Info info;
  const _TrimDialog({required this.bytes, required this.info});

  @override
  State<_TrimDialog> createState() => _TrimDialogState();
}

class _TrimDialogState extends State<_TrimDialog> {
  static const _maxLen = 20.0;
  double _start = 0;
  AudioPlayer? _pl;
  bool _playing = false;

  double get _len => widget.info.total < _maxLen ? widget.info.total : _maxLen;
  double get _maxStart => (widget.info.total - _maxLen).clamp(0, double.infinity);

  @override
  void dispose() {
    _pl?.dispose();
    super.dispose();
  }

  String _fmt(double s) {
    final m = s ~/ 60;
    final r = (s % 60).floor();
    return '$m:${r.toString().padLeft(2, '0')}';
  }

  Uint8List? _clip() => trimMp3(widget.bytes, widget.info, _start, _len);

  Future<void> _preview() async {
    try {
      if (_playing) {
        await _pl?.stop();
        setState(() => _playing = false);
        return;
      }
      final c = _clip();
      if (c == null) return;
      _pl ??= AudioPlayer();
      await _pl!.setReleaseMode(ReleaseMode.stop);
      await _pl!.play(BytesSource(c));
      setState(() => _playing = true);
      _pl!.onPlayerComplete.first.then((_) {
        if (mounted) setState(() => _playing = false);
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('اختر مقطع الأغنية', style: TextStyle(fontWeight: FontWeight.w900)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('مدة الأغنية ${_fmt(widget.info.total)} · المقطع ${_len.round()} ثانية كحد أقصى',
            style: const TextStyle(color: C.inkSoft, fontSize: 12.5)),
        const SizedBox(height: 10),
        if (_maxStart > 0) ...[
          Text('يبدأ من ${_fmt(_start)}', style: const TextStyle(fontWeight: FontWeight.w800)),
          Slider(
            value: _start.clamp(0, _maxStart),
            max: _maxStart,
            activeColor: C.pink,
            onChanged: (v) async {
              await _pl?.stop();
              setState(() {
                _start = v;
                _playing = false;
              });
            },
          ),
        ],
        Center(
          child: OutlinedButton.icon(
            onPressed: _preview,
            icon: Icon(_playing ? Icons.stop_rounded : Icons.play_arrow_rounded),
            label: Text(_playing ? 'إيقاف' : 'معاينة المقطع'),
          ),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: C.pink),
          onPressed: () => Navigator.pop(context, _clip()),
          child: const Text('رفع المقطع'),
        ),
      ],
    );
  }
}


// ============================================================================
// اسم اللاعب بلون VIP متحرك (يراه الجميع)
// ============================================================================

const Map<int, List<Color>> _kVipNameColors = {
  2: [Color(0xFFFDE047), Color(0xFFF59E0B), Color(0xFFFFF3A3), Color(0xFFEAB308)],
  3: [Color(0xFF60A5FA), Color(0xFF1D4ED8), Color(0xFF93C5FD), Color(0xFF1E3A8A)],
  4: [Color(0xFFC084FC), Color(0xFF7E22CE), Color(0xFFE9D5FF), Color(0xFF6B21A8)],
  5: [Color(0xFF7DD3FC), Color(0xFF0EA5E9), Color(0xFFE0F2FE), Color(0xFF38BDF8)],
  6: [Color(0xFFFEF08A), Color(0xFFF97316), Color(0xFFDC2626), Color(0xFF7F1D1D)],
};

class VipName extends StatefulWidget {
  final String text;
  final int level;
  final TextStyle style;
  final int maxLines;
  final bool softWrap;
  const VipName(this.text, {super.key, required this.level, required this.style, this.maxLines = 1, this.softWrap = true});

  @override
  State<VipName> createState() => _VipNameState();
}

class _VipNameState extends State<VipName> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  bool get _on => _kVipNameColors.containsKey(widget.level);

  @override
  void initState() {
    super.initState();
    if (_on) _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
  }

  @override
  void didUpdateWidget(VipName o) {
    super.didUpdateWidget(o);
    if (_on && _c == null) {
      _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
    } else if (!_on && _c != null) {
      _c!.dispose();
      _c = null;
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Text(widget.text,
        maxLines: widget.maxLines, softWrap: widget.softWrap, overflow: TextOverflow.ellipsis, style: widget.style);
    final cols = _kVipNameColors[widget.level];
    if (cols == null || _c == null) return t;
    final fiery = widget.level == 6;
    final glow = fiery ? const [Shadow(blurRadius: 8, color: Color(0xAAF97316))] : widget.style.shadows;
    return AnimatedBuilder(
      animation: _c!,
      builder: (_, __) {
        final v = _c!.value;
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => LinearGradient(
            colors: cols,
            tileMode: TileMode.mirror,
            begin: Alignment(-1 + v * 4, -0.3),
            end: Alignment(1 + v * 4, 0.3),
          ).createShader(r),
          child: Text(widget.text,
              maxLines: widget.maxLines,
              softWrap: widget.softWrap,
              overflow: TextOverflow.ellipsis,
              style: widget.style.copyWith(color: Colors.white, shadows: glow)),
        );
      },
    );
  }
}
