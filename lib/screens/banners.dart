import 'package:cached_network_image/cached_network_image.dart';
import '../flavor.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart';
import '../media.dart';
import '../shop_screen.dart';
import 'family_screen.dart';
import 'rooms_tab.dart';
import 'farm_screen.dart';
import 'star_screen.dart';
import 'daily_reward.dart';
import 'guess_lobby_screen.dart';
import 'games_tab.dart';
import 'lucky.dart';
import 'family_affairs.dart';

/// فتح وجهة البانر عند النقر.
Future<void> openBannerTarget(BuildContext context, Map<String, dynamic> b) async {
  final kind = b['kind'] as String? ?? 'offer';
  final target = (b['target'] as String?)?.trim() ?? '';
  try {
    switch (kind) {
      case 'offer':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => OfferScreen(banner: b)));
      case 'shop' || 'noads' || 'topup':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopScreen()));
      case 'daily':
        await showDailyReward(context, manual: true);
      case 'event':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const StarScreen()));
      case 'lucky':
        await showLuckyWheel(context);
      case 'frames':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilySupportChatScreen()));
      case 'agent':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const AgentsScreen()));
      case 'games':
        await Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('الألعاب', style: TextStyle(fontWeight: FontWeight.w800))),
                      body: const GamesTab(active: true),
                    )));
      case 'game':
        if (target == 'farm') {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: const Text('المزرعة')), body: const FarmScreen())));
        } else if (target == 'guess') {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const GuessLobbyScreen()));
        }
      case 'family':
        if (target.isNotEmpty) await Navigator.push(context, MaterialPageRoute(builder: (_) => FamilyPage(familyId: target)));
      case 'room':
        if (target.isNotEmpty) {
          final r = await supa.from('rooms').select().eq('id', target).maybeSingle();
          if (r != null && context.mounted) await openRoom(context, Map<String, dynamic>.from(r));
        }
      case 'url':
        final u = Uri.tryParse(target);
        if (u != null && (u.scheme == 'https' || u.scheme == 'http')) await launchUrl(u, mode: LaunchMode.externalApplication);
    }
  } catch (_) {}
}

/// بانر العروض في الرئيسية (يتحرك تلقائياً، ويختفي إن لم توجد عروض).
class BannerCarousel extends StatefulWidget {
  final String placement; // home | games
  const BannerCarousel({super.key, this.placement = 'home'});
  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  List<Map<String, dynamic>> _items = [];
  bool _loaded = false;
  final _pc = PageController();
  int _i = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _load();
    _t = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_items.length < 2 || !_pc.hasClients) return;
      _pc.animateToPage((_i + 1) % _items.length, duration: const Duration(milliseconds: 450), curve: Curves.easeOut);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _pc.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await supa.from('app_banners').select().eq('active', true).inFilter('placement', [widget.placement, 'both']).order('sort_idx').order('created_at', ascending: false);
      final now = DateTime.now();
      final list = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).where((b) {
        final s = b['starts_at'] == null ? null : DateTime.tryParse('${b['starts_at']}')?.toLocal();
        final e = b['ends_at'] == null ? null : DateTime.tryParse('${b['ends_at']}')?.toLocal();
        // في نسخة Play لا تظهر البانرات التي تقود إلى الشحن أو الوكلاء أو خارج التطبيق
        if (kPlay && const ['shop', 'noads', 'topup', 'agent', 'url', 'offer'].contains('${b['kind']}')) return false;
        return (s == null || !now.isBefore(s)) && (e == null || !now.isAfter(e));
      }).toList();
      if (mounted) {
        setState(() {
          _items = list;
          _loaded = true;
        });
        // تحميل مسبق لكل الصور كي لا تظهر صفحة فارغة أثناء التبديل
        for (final b in list) {
          final u = b['image_url'] as String?;
          if (u != null && u.isNotEmpty) precacheImage(CachedNetworkImageProvider(u), context).catchError((_) {});
        }
      }
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      // مساحة محجوزة بنفس الارتفاع أثناء التحميل كي لا يقفز المحتوى
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AspectRatio(
          aspectRatio: 9 / 4,
          child: DecoratedBox(decoration: BoxDecoration(color: const Color(0xFFEDEEF7), borderRadius: BorderRadius.circular(20))),
        ),
      );
    }
    if (_items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AspectRatio(
        aspectRatio: 9 / 4,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(children: [
            const Positioned.fill(child: ColoredBox(color: Color(0xFFEDEEF7))),
            PageView.builder(
              controller: _pc,
              itemCount: _items.length,
              onPageChanged: (v) => setState(() => _i = v),
              itemBuilder: (_, k) => GestureDetector(
                onTap: () => openBannerTarget(context, _items[k]),
                child: Image(image: CachedNetworkImageProvider(_items[k]['image_url'] as String),
                    fit: BoxFit.cover,
                    width: double.infinity,
                    gaplessPlayback: true,
                    frameBuilder: (c, child, frame, sync) => sync
                        ? child
                        : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 250), child: child),
                    errorBuilder: (_, __, ___) => Container(color: const Color(0xFFE5E7EF))),
              ),
            ),
            if (_items.length > 1)
              Positioned(
                bottom: 8,
                left: 0,
                right: 0,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var k = 0; k < _items.length; k++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      width: k == _i ? 18 : 5,
                      height: 5,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: k == _i ? 1 : 0.55), borderRadius: BorderRadius.circular(3)),
                    ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

/// صفحة العرض التي يفتحها بانر من نوع «عرض».
class OfferScreen extends StatelessWidget {
  final Map<String, dynamic> banner;
  const OfferScreen({super.key, required this.banner});

  @override
  Widget build(BuildContext context) {
    final title = ((banner['offer_title'] ?? banner['title']) as String?) ?? '';
    final body = (banner['offer_body'] as String?) ?? '';
    final end = banner['ends_at'] == null ? null : DateTime.tryParse('${banner['ends_at']}')?.toLocal();
    String? left;
    if (end != null) {
      final d = end.difference(DateTime.now());
      if (d.isNegative) {
        left = 'انتهى العرض';
      } else {
        left = 'ينتهي خلال ${d.inDays} يوم ${d.inHours % 24} ساعة';
      }
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FC),
      body: ListView(padding: EdgeInsets.zero, children: [
        Stack(children: [
          AspectRatio(
            aspectRatio: 9 / 5,
            child: Image(image: CachedNetworkImageProvider(banner['image_url'] as String), fit: BoxFit.cover, width: double.infinity,
                errorBuilder: (_, __, ___) => Container(color: const Color(0xFF6A3FD6))),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: CircleAvatar(
                backgroundColor: Colors.black38,
                child: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_forward_rounded, color: Colors.white)),
              ),
            ),
          ),
        ]),
        Container(
          margin: const EdgeInsets.all(14),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x1F1E2864), blurRadius: 20, offset: Offset(0, 8))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF232A4D))),
            if (left != null) ...[
              const SizedBox(height: 6),
              Text(left, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFE2582C))),
            ],
            if (body.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(body, style: const TextStyle(fontSize: 14.5, height: 1.8, color: Color(0xFF4B5380))),
            ],
          ]),
        ),
        if (!kPlay) Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: const Color(0xFFFF7A59), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopScreen())),
            child: const Text('اذهب إلى الشحن', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 30),
      ]),
    );
  }
}

/// تبويب إدارة البانرات في لوحة المدير.
class BannersAdminTab extends StatefulWidget {
  const BannersAdminTab({super.key});
  @override
  State<BannersAdminTab> createState() => _BannersAdminTabState();
}

class _BannersAdminTabState extends State<BannersAdminTab> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  final _minGems = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.from('app_banners').select().order('sort_idx').order('created_at', ascending: false);
      final s = await supa.from('app_settings').select('value').eq('key', 'overlay_min_gems').maybeSingle();
      if (!mounted) return;
      setState(() {
        _rows = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _minGems.text = '${s?['value'] ?? 5000}';
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveMin() async {
    final v = int.tryParse(_minGems.text.trim());
    if (v == null || v < 1) return;
    await supa.from('app_settings').upsert({'key': 'overlay_min_gems', 'value': '$v'});
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ حد الإشعار العلوي')));
  }

  Future<void> _edit([Map<String, dynamic>? b]) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => Directionality(textDirection: TextDirection.rtl, child: _BannerForm(banner: b)),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('بانر جديد')),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _minGems,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الإشعار العلوي: أقل قيمة هدية (ماسات)', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _saveMin, child: const Text('حفظ')),
            ]),
          ),
        ),
        if (_rows.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('لا توجد بانرات بعد'))),
        for (final b in _rows)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: ListTile(
              onTap: () => _edit(b),
              leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image(image: CachedNetworkImageProvider(b['image_url'] as String), width: 70, height: 40, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(width: 70, height: 40))),
              title: Text((b['title'] as String).isEmpty ? '(بدون عنوان)' : b['title'] as String, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${_kindName(b['kind'] as String)} · ترتيب ${b['sort_idx']}${b['active'] == true ? '' : ' · متوقف'}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('حذف البانر؟'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await supa.from('app_banners').delete().eq('id', b['id']);
                    _load();
                  }
                },
              ),
            ),
          ),
      ]),
    );
  }
}

String _kindName(String k) => switch (k) {
      'offer' => 'صفحة عرض',
      'room' => 'غرفة',
      'family' => 'عائلة',
      'shop' => 'المتجر',
      'noads' => 'إزالة الإعلانات',
      'topup' => 'الشحن',
      'game' => 'لعبة',
      'event' => 'فعالية نجمة الأسبوع',
      'daily' => 'الهدايا اليومية',
      'games' => 'صفحة الألعاب',
      'lucky' => 'روليت الحظ',
      'frames' => 'إطار العائلة (محادثة الإدارة)',
      'agent' => 'وكيل الماسة',
      _ => 'رابط'
    };

class _BannerForm extends StatefulWidget {
  final Map<String, dynamic>? banner;
  const _BannerForm({this.banner});
  @override
  State<_BannerForm> createState() => _BannerFormState();
}

class _BannerFormState extends State<_BannerForm> {
  late final _title = TextEditingController(text: widget.banner?['title'] as String? ?? '');
  late final _target = TextEditingController(text: widget.banner?['target'] as String? ?? '');
  late final _oTitle = TextEditingController(text: widget.banner?['offer_title'] as String? ?? '');
  late final _oBody = TextEditingController(text: widget.banner?['offer_body'] as String? ?? '');
  late final _sort = TextEditingController(text: '${widget.banner?['sort_idx'] ?? 0}');
  late String _place = widget.banner?['placement'] as String? ?? 'home';
  late String _kind = widget.banner?['kind'] as String? ?? 'offer';
  late String? _img = widget.banner?['image_url'] as String?;
  late bool _active = widget.banner?['active'] as bool? ?? true;
  DateTime? _start;
  DateTime? _end;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _start = widget.banner?['starts_at'] == null ? null : DateTime.tryParse('${widget.banner!['starts_at']}')?.toLocal();
    _end = widget.banner?['ends_at'] == null ? null : DateTime.tryParse('${widget.banner!['ends_at']}')?.toLocal();
  }

  Future<void> _pick() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 88);
    if (f == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await f.readAsBytes();
      final ext = extOf(f.name, ['jpg', 'jpeg', 'png', 'webp'], 'jpg');
      final u = await uploadMedia(bucket: 'banners', folder: 'b', bytes: bytes, ext: ext, contentType: 'image/${ext == 'jpg' ? 'jpeg' : ext}');
      setState(() => _img = u);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر رفع الصورة: $e')));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<DateTime?> _date(DateTime? cur) async {
    final d = await showDatePicker(context: context, initialDate: cur ?? DateTime.now(), firstDate: DateTime(2024), lastDate: DateTime(2035));
    return d;
  }

  Future<void> _save() async {
    if (_img == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ارفع صورة البانر أولاً')));
      return;
    }
    setState(() => _busy = true);
    final row = {
      'title': _title.text.trim(),
      'image_url': _img,
      'kind': _kind,
      'placement': _place,
      'target': _target.text.trim().isEmpty ? null : _target.text.trim(),
      'offer_title': _oTitle.text.trim().isEmpty ? null : _oTitle.text.trim(),
      'offer_body': _oBody.text.trim().isEmpty ? null : _oBody.text.trim(),
      'starts_at': _start?.toUtc().toIso8601String(),
      'ends_at': _end == null ? null : DateTime(_end!.year, _end!.month, _end!.day, 23, 59).toUtc().toIso8601String(),
      'sort_idx': int.tryParse(_sort.text.trim()) ?? 0,
      'active': _active,
    };
    try {
      if (widget.banner == null) {
        await supa.from('app_banners').insert(row);
      } else {
        await supa.from('app_banners').update(row).eq('id', widget.banner!['id']);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر الحفظ: $e')));
      }
    }
  }

  String _d(DateTime? d) => d == null ? 'غير محدد' : '${d.day}/${d.month}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final needsTarget = _kind == 'room' || _kind == 'family' || _kind == 'url' || _kind == 'game';
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.banner == null ? 'بانر جديد' : 'تعديل البانر', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _busy ? null : _pick,
            child: AspectRatio(
              aspectRatio: 9 / 4,
              child: Container(
                decoration: BoxDecoration(color: const Color(0xFFF1F3FA), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFD9DEF0))),
                clipBehavior: Clip.antiAlias,
                child: _img == null
                    ? const Center(child: Text('اضغط لرفع صورة البانر (يفضل 900×400)'))
                    : Image(image: CachedNetworkImageProvider(_img!), fit: BoxFit.cover, width: double.infinity),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const SizedBox(height: 4),
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'عنوان داخلي', floatingLabelBehavior: FloatingLabelBehavior.always)),
          const SizedBox(height: 14),
          const Text('مكان الظهور', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          Wrap(spacing: 6, children: [
            for (final e in const [('home', 'الرئيسية'), ('games', 'الألعاب'), ('both', 'الاثنان')])
              ChoiceChip(label: Text(e.$2), selected: _place == e.$1, onSelected: (_) => setState(() => _place = e.$1)),
          ]),
          const SizedBox(height: 10),
          const Text('عند النقر يذهب إلى', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          Wrap(spacing: 6, children: [
            for (final k in ['offer', 'room', 'family', 'shop', 'noads', 'topup', 'game', 'event', 'daily', 'games', 'lucky', 'frames', 'agent', 'url'])
              ChoiceChip(label: Text(_kindName(k)), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)),
          ]),
          if (needsTarget)
            TextField(
              controller: _target,
              decoration: InputDecoration(labelText: _kind == 'game' ? 'اسم اللعبة: guess أو farm' : _kind == 'room' ? 'معرّف الغرفة (id)' : _kind == 'family' ? 'معرّف العائلة (id)' : 'الرابط (https://…)'),
            ),
          if (_kind == 'offer') ...[
            TextField(controller: _oTitle, decoration: const InputDecoration(labelText: 'عنوان صفحة العرض')),
            TextField(controller: _oBody, maxLines: 4, decoration: const InputDecoration(labelText: 'تفاصيل العرض')),
          ],
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () async { final d = await _date(_start); if (d != null) setState(() => _start = d); }, child: Text('يبدأ: ${_d(_start)}'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: () async { final d = await _date(_end); if (d != null) setState(() => _end = d); }, child: Text('ينتهي: ${_d(_end)}'))),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: TextField(controller: _sort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الترتيب', helperText: 'الأصغر يظهر أولاً', floatingLabelBehavior: FloatingLabelBehavior.always))),
            const SizedBox(width: 12),
            const Text('فعّال'),
            Switch(value: _active, onChanged: (v) => setState(() => _active = v)),
          ]),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _busy ? null : _save,
            child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('حفظ البانر'),
          ),
        ]),
      ),
    );
  }
}
