import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import '../theme.dart';
import '../widgets/coin_icon.dart';
import 'banners.dart';

bool _shownThisLaunch = false;

String _skipKey() {
  final n = DateTime.now().toUtc().add(const Duration(hours: 3));
  return 'daily_skip_${n.year}-${n.month}-${n.day}';
}

/// يعرض نافذة الهدايا اليومية تلقائياً مرة في اليوم إن لم تُستلم ولم يتخطَّها المستخدم.
Future<void> maybeShowDailyReward(BuildContext context) async {
  if (_shownThisLaunch) return;
  try {
    final sp = await SharedPreferences.getInstance();
    if (sp.getBool(_skipKey()) == true) return;
    final st = Map<String, dynamic>.from(await supa.rpc('coin_daily_status') as Map);
    if (st['claimed'] == true) return;
    _shownThisLaunch = true;
    if (!context.mounted) return;
    await showDailyReward(context, status: st);
  } catch (_) {}
}

/// النافذة نفسها. [manual] تعني فُتحت بنقرة المستخدم (لا تُحفظ فيها «تخطي»).
Future<void> showDailyReward(BuildContext context, {Map<String, dynamic>? status, bool manual = false}) async {
  Map<String, dynamic> st;
  try {
    st = status ?? Map<String, dynamic>.from(await supa.rpc('coin_daily_status') as Map);
  } catch (e) {
    if (context.mounted) toast(context, friendlyError(e));
    return;
  }
  if (!context.mounted) return;
  await showDialog<void>(context: context, barrierDismissible: false, barrierColor: Colors.black54, builder: (_) => _DailyDialog(st: st, manual: manual));
}

class _DailyDialog extends StatefulWidget {
  final Map<String, dynamic> st;
  final bool manual;
  const _DailyDialog({required this.st, required this.manual});
  @override
  State<_DailyDialog> createState() => _DailyDialogState();
}

class _DailyDialogState extends State<_DailyDialog> {
  late Map<String, dynamic> st = widget.st;
  bool _busy = false;

  List<Map<String, dynamic>> get _days => ((st['days'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  int get _next => (st['next_day'] as num?)?.toInt() ?? 1;
  bool get _claimed => st['claimed'] == true;

  Future<void> _skip() async {
    if (!widget.manual) {
      try {
        final sp = await SharedPreferences.getInstance();
        await sp.setBool(_skipKey(), true);
      } catch (_) {}
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _claim() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final r = Map<String, dynamic>.from(await supa.rpc('claim_coin_daily') as Map);
      final coins = (r['coins'] as num?)?.toInt() ?? 0;
      final item = r['item_name'] as String?;
      final parts = <String>[if (coins > 0) '$coins عملة', if (item != null) '$item لمدة ${r['item_days']} أيام'];
      if (mounted) {
        Navigator.pop(context);
        toast(context, 'حصلت على ${parts.join(' + ')} 🎁');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        final already = e.toString().contains('already claimed');
        toast(context, already ? 'استلمت هديتك اليوم، عُد غداً' : friendlyError(e));
        if (already) Navigator.pop(context);
      }
    }
  }

  Widget _tile(Map<String, dynamic> d, {bool wide = false}) {
    final day = (d['day'] as num).toInt();
    final done = _claimed ? day <= _next : day < _next;
    final today = !_claimed && day == _next;
    final item = d['item_name'] as String?;
    final coins = (d['coins'] as num?)?.toInt() ?? 0;
    return Container(
      height: wide ? 84 : 92,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: today
            ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27A), Color(0xFFFFB11F)])
            : LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0.08)]),
        border: Border.all(color: today ? Colors.white : const Color(0x33FFFFFF), width: today ? 2 : 1),
      ),
      child: Stack(children: [
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('اليوم $day', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: today ? const Color(0xFF5A3300) : const Color(0xFFD9D3FF))),
          const SizedBox(height: 4),
          if (coins > 0) ...[
            const CoinIcon(size: 26),
            const SizedBox(height: 3),
            Text('$coins', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: today ? const Color(0xFF5A3300) : Colors.white)),
          ],
          if (item != null) ...[
            Icon(Icons.card_giftcard_rounded, size: 24, color: today ? const Color(0xFF5A3300) : const Color(0xFFFFD36B)),
            Text(item, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11, color: today ? const Color(0xFF5A3300) : Colors.white)),
            Text('${d['item_days']} أيام', style: TextStyle(fontSize: 10.5, color: today ? const Color(0xFF5A3300) : const Color(0xFFD9D3FF))),
          ],
        ]),
        if (done) const Positioned(top: 0, left: 0, child: Icon(Icons.check_circle_rounded, color: Color(0xFF34D399), size: 20)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final days = _days;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5B3FD0), Color(0xFF2B1B7A)]),
          border: Border.all(color: const Color(0x66FFD36B), width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 30, offset: Offset(0, 14))],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            GestureDetector(
              onTap: _skip,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(color: const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(14)),
                child: const Text('تخطي', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
              ),
            ),
            const Spacer(),
          ]),
          const Text('هداياك اليومية', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFFFFD36B))),
          const SizedBox(height: 4),
          const Text('سجّل دخولك كل يوم لتحصل على مكافأة أكبر', style: TextStyle(color: Color(0xFFD9D3FF), fontSize: 12.5)),
          const SizedBox(height: 14),
          if (days.length == 7) ...[
            for (final r in [days.sublist(0, 3), days.sublist(3, 6)])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [for (var i = 0; i < r.length; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: _tile(r[i]))]]),
              ),
            _tile(days[6], wide: true),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: _claimed ? null : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27A), Color(0xFFFFB11F)]),
                color: _claimed ? const Color(0x26FFFFFF) : null,
                boxShadow: _claimed ? null : const [BoxShadow(color: Color(0x66FFB11F), blurRadius: 16, offset: Offset(0, 8))],
              ),
              child: TextButton(
                onPressed: _claimed ? () => Navigator.pop(context) : _claim,
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF5A3300)))
                    : Text(_claimed ? 'تم الاستلام اليوم، عُد غداً' : 'استلام', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: _claimed ? Colors.white : const Color(0xFF5A3300))),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// بانر صغير دائري يدور أسفل يسار الغرفة (يُغلق بعلامة ×).
class RoomMiniBanner extends StatefulWidget {
  const RoomMiniBanner({super.key});
  @override
  State<RoomMiniBanner> createState() => _RoomMiniBannerState();
}

class _RoomMiniBannerState extends State<RoomMiniBanner> {
  List<Map<String, dynamic>> _b = [];
  int _i = 0;
  bool _hidden = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _load();
    _t = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted && _b.length > 1) setState(() => _i = (_i + 1) % _b.length);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      final r = await supa
          .from('app_banners')
          .select()
          .eq('active', true)
          .eq('placement', 'room')
          .or('starts_at.is.null,starts_at.lte.$now')
          .or('ends_at.is.null,ends_at.gt.$now')
          .order('sort_idx');
      if (mounted) setState(() => _b = List<Map<String, dynamic>>.from(r));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_hidden || _b.isEmpty) return const SizedBox.shrink();
    final b = _b[_i % _b.length];
    final img = (b['image_url'] as String?) ?? '';
    return SizedBox(
      width: 66,
      height: 66,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () {
              if (b['kind'] == 'daily') {
                showDailyReward(context, manual: true);
              } else {
                openBannerTarget(context, b);
              }
            },
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: Container(
                key: ValueKey(b['id']),
                margin: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFF8AD0), Color(0xFF7B4DFF)]),
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 4))],
                ),
                child: ClipOval(
                  child: img.startsWith('http')
                      ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 30))
                      : const Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 30),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: -2,
          left: -2,
          child: GestureDetector(
            onTap: () => setState(() => _hidden = true),
            child: Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(color: Color(0xCC000000), shape: BoxShape.circle),
              child: const Icon(Icons.close_rounded, color: Colors.white, size: 13),
            ),
          ),
        ),
      ]),
    );
  }
}

/// إعدادات الهدايا اليومية للمدير: عملات كل يوم، وجائزة غرض من المتجر (مؤقت).
class DailyAdminTab extends StatefulWidget {
  const DailyAdminTab({super.key});
  @override
  State<DailyAdminTab> createState() => _DailyAdminTabState();
}

class _DailyAdminTabState extends State<DailyAdminTab> {
  final _coins = List.generate(7, (_) => TextEditingController(text: '0'));
  final _days = List.generate(7, (_) => TextEditingController(text: '3'));
  final List<String?> _item = List.filled(7, null);
  List<Map<String, dynamic>> _store = [];
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await supa.from('coin_daily_cfg').select().order('day');
      final s = await supa.from('store_items').select('code,name,kind,price').eq('active', true).order('kind').order('price');
      if (!mounted) return;
      setState(() {
        _store = List<Map<String, dynamic>>.from(s);
        for (final r in c) {
          final i = (r['day'] as int) - 1;
          _coins[i].text = '${r['coins']}';
          _days[i].text = '${r['item_days']}';
          _item[i] = r['item_code'] as String?;
        }
        _busy = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, friendlyError(e));
      }
    }
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      for (var i = 0; i < 7; i++) {
        await supa.from('coin_daily_cfg').update({
          'coins': int.tryParse(_coins[i].text.trim()) ?? 0,
          'item_code': _item[i],
          'item_days': (int.tryParse(_days[i].text.trim()) ?? 3).clamp(1, 365),
        }).eq('day', i + 1);
      }
      if (mounted) toast(context, 'تم الحفظ');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_busy && _store.isEmpty) return const Center(child: CircularProgressIndicator());
    const kinds = {'frame': 'إطار', 'bubble': 'فقاعة', 'entry': 'دخول'};
    return ListView(padding: const EdgeInsets.all(14), children: [
      const Text('الهدايا اليومية: عملات كل يوم، ويمكن إضافة غرض من المتجر لمدة محددة (مثل إطار 3 أيام). إن كان المستخدم يملكه دائماً يأخذ 500 عملة بدلاً منه.', style: TextStyle(fontSize: 12.5)),
      for (var i = 0; i < 7; i++)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('اليوم ${i + 1}', style: const TextStyle(fontWeight: FontWeight.w900)),
            Row(children: [
              Expanded(child: TextField(controller: _coins[i], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عملات', floatingLabelBehavior: FloatingLabelBehavior.always))),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String?>(
                  isExpanded: true,
                  value: _store.any((e) => e['code'] == _item[i]) ? _item[i] : null,
                  decoration: const InputDecoration(labelText: 'غرض من المتجر', floatingLabelBehavior: FloatingLabelBehavior.always),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('بدون غرض')),
                    for (final it in _store) DropdownMenuItem<String?>(value: it['code'] as String, child: Text('${kinds[it['kind']] ?? it['kind']}: ${it['name']}', overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setState(() => _item[i] = v),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(width: 60, child: TextField(controller: _days[i], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أيام', floatingLabelBehavior: FloatingLabelBehavior.always))),
            ]),
          ]),
        ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy ? null : _save, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)), child: const Text('حفظ')),
    ]);
  }
}
