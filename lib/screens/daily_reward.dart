
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import '../theme.dart';
import '../widgets/coin_icon.dart';
import 'banners.dart';
import 'vip_tools.dart' show FramedAvatar, vipInfo;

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

// مواضع المربعات الستة داخل صورة اللوحة (1212×1297): يسار، أعلى، يمين، أسفل
const _kBoardW = 1212.0, _kBoardH = 1297.0;
const List<List<double>> _kTiles = [
  [105, 505, 440, 805],
  [450, 505, 775, 805],
  [785, 505, 1110, 805],
  [105, 835, 445, 1215],
  [455, 835, 780, 1215],
  [800, 835, 1110, 1215],
];

class _DailyDialogState extends State<_DailyDialog> with SingleTickerProviderStateMixin {
  late Map<String, dynamic> st = widget.st;
  bool _busy = false;
  Map<String, dynamic> _me = {};
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    vipInfo(myId).then((m) {
      if (mounted) setState(() => _me = m);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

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
      final code = r['item_code'] as String?;
      final days = (r['item_days'] as num?)?.toInt() ?? 0;
      if (!mounted) return;
      final nav = Navigator.of(context);
      final ctx = nav.context;
      nav.pop();
      if (coins > 0 && ctx.mounted) await _showGotCoins(ctx, coins);
      if (code != null && ctx.mounted) await _showGotFrame(ctx, code, days, _me);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        final already = e.toString().contains('already claimed');
        toast(context, already ? 'استلمت هديتك اليوم، عُد غداً' : friendlyError(e));
        if (already) Navigator.pop(context);
      }
    }
  }

  Widget _overlay(int idx, double scale) {
    final day = idx + 1;
    final t = _kTiles[idx];
    final done = _claimed ? day <= _next : day < _next;
    final today = !_claimed && day == _next;
    if (!done && !today) return const SizedBox();
    return Positioned(
      left: t[0] * scale,
      top: t[1] * scale,
      width: (t[2] - t[0]) * scale,
      height: (t[3] - t[1]) * scale,
      child: IgnorePointer(
        child: today
            ? AnimatedBuilder(
                animation: _pulse,
                builder: (_, __) => DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18 * scale * 2),
                    border: Border.all(color: Color.lerp(const Color(0xFFFFE27A), Colors.white, _pulse.value)!, width: 3.5),
                    boxShadow: [BoxShadow(color: const Color(0xFFFFD36B).withValues(alpha: 0.35 + 0.35 * _pulse.value), blurRadius: 18, spreadRadius: 1)],
                  ),
                ),
              )
            : DecoratedBox(
                decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(18 * scale * 2)),
                child: const Center(child: Icon(Icons.check_circle_rounded, color: Color(0xFF34D399), size: 44)),
              ),
      ),
    );
  }

  Widget _frameInTile(double scale) {
    final d = _days.where((e) => e['day'] == 4).toList();
    final code = d.isNotEmpty ? d.first['item_code'] as String? : null;
    if (code == null) return const SizedBox();
    final size = 0.055 * _kBoardW * scale;
    // مركز ثقب الإطار في المربع الرابع
    final cx = 264 * scale, cy = 960 * scale;
    return Positioned(
      left: cx - size / 2,
      top: cy - size / 2,
      width: size,
      height: size,
      child: IgnorePointer(
        child: FramedAvatar(size: size, selFrame: code, child: Avatar(name: '${_me['name'] ?? ''}', url: _me['avatar'] as String?, size: size)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: GestureDetector(
              onTap: _skip,
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(color: const Color(0x55000000), borderRadius: BorderRadius.circular(14)),
                child: const Text('تخطي', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
              ),
            ),
          ),
          LayoutBuilder(builder: (_, c) {
            final w = c.maxWidth;
            final scale = w / _kBoardW;
            return SizedBox(
              width: w,
              height: _kBoardH * scale,
              child: Stack(children: [
                Positioned.fill(child: Image.asset('assets/hi/daily_board.webp', fit: BoxFit.fill)),
                for (var i = 0; i < 6; i++) _overlay(i, scale),
                _frameInTile(scale),
              ]),
            );
          }),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: _claimed ? null : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27A), Color(0xFFFFB11F)]),
                color: _claimed ? const Color(0x55000000) : null,
                border: Border.all(color: const Color(0xFFB8862B), width: 1.5),
                boxShadow: _claimed ? null : const [BoxShadow(color: Color(0x66FFB11F), blurRadius: 16, offset: Offset(0, 8))],
              ),
              child: TextButton(
                onPressed: _claimed ? () => Navigator.pop(context) : _claim,
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF3B0373)))
                    : Text(_claimed ? 'تم الاستلام اليوم، عُد غداً' : 'استلام', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: _claimed ? Colors.white : const Color(0xFF3B0373))),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

Future<void> _showGotCoins(BuildContext context, int coins) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black54,
    builder: (d) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(builder: (_, c) {
        final w = c.maxWidth;
        const iw = 1222.0, ih = 1287.0;
        final k = w / iw;
        return SizedBox(
          width: w,
          height: ih * k,
          child: Stack(children: [
            Positioned.fill(child: Image.asset('assets/hi/got_coins.webp', fit: BoxFit.fill)),
            Positioned(
              left: 430 * k,
              top: 880 * k,
              width: 530 * k,
              height: 140 * k,
              child: Center(child: FittedBox(child: Text('$coins', style: const TextStyle(color: Color(0xFFFFE27A), fontWeight: FontWeight.w900, fontSize: 40)))),
            ),
            Positioned(left: 300 * k, top: 1065 * k, width: 615 * k, height: 165 * k, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => Navigator.pop(d))),
          ]),
        );
      }),
    ),
  );
}

Future<void> _showGotFrame(BuildContext context, String code, int days, Map<String, dynamic> me) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black54,
    builder: (d) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(builder: (_, c) {
        final w = c.maxWidth;
        const iw = 1225.0, ih = 1284.0;
        final k = w / iw;
        final size = 0.108 * iw * k;
        return SizedBox(
          width: w,
          height: ih * k,
          child: Stack(children: [
            Positioned.fill(child: Image.asset('assets/hi/got_frame.webp', fit: BoxFit.fill)),
            Positioned(
              left: 620 * k - size / 2,
              top: 725 * k - size / 2,
              width: size,
              height: size,
              child: FramedAvatar(size: size, selFrame: code, child: Avatar(name: '${me['name'] ?? ''}', url: me['avatar'] as String?, size: size)),
            ),
            if (days != 3)
              Positioned(left: 380 * k, top: 962 * k, width: 470 * k, height: 90 * k, child: Center(child: Text('مؤقت لمدة $days أيام', style: const TextStyle(color: Color(0xFFFFE27A), fontWeight: FontWeight.w900, fontSize: 16)))),
            Positioned(left: 390 * k, top: 1085 * k, width: 445 * k, height: 140 * k, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => Navigator.pop(d))),
          ]),
        );
      }),
    ),
  );
}

/// إعدادات الهدايا اليومية للمدير: عملات كل يوم، وجائزة غرض من المتجر (مؤقت).
class DailyAdminTab extends StatefulWidget {
  const DailyAdminTab({super.key});
  @override
  State<DailyAdminTab> createState() => _DailyAdminTabState();
}

class _DailyAdminTabState extends State<DailyAdminTab> {
  final _coins = List.generate(6, (_) => TextEditingController(text: '0'));
  final _days = List.generate(6, (_) => TextEditingController(text: '3'));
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
      final s = await supa.from('store_items').select('code,name,kind,price,num').eq('active', true).order('kind').order('price');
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
      for (var i = 0; i < 6; i++) {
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
      const Text('الهدايا اليومية (6 أيام). تنبيه: المبالغ مطبوعة في صورة اللوحة (100، 200، 300، 400، 500) فاجعل المبالغ هنا مطابقة لها. اليوم 4 هو الإطار: اختر الإطار برقمه. عملات كل يوم، ويمكن إضافة غرض من المتجر لمدة محددة (مثل إطار 3 أيام). إن كان المستخدم يملكه دائماً يأخذ 500 عملة بدلاً منه.', style: TextStyle(fontSize: 12.5)),
      for (var i = 0; i < 6; i++)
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
                    for (final it in _store) DropdownMenuItem<String?>(value: it['code'] as String, child: Text('${kinds[it['kind']] ?? it['kind']}${it['num'] != null ? ' رقم ${it['num']}' : ''}: ${it['name']}', overflow: TextOverflow.ellipsis)),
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
