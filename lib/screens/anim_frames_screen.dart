import 'package:flutter/material.dart';

import '../anim_frames.dart';
import '../main.dart';
import '../theme.dart';
import 'frame_tune_screen.dart' show SampleFace;

const kAnimPlaceNames = {'store': 'المتجر', 'vip': 'VIP', 'super': 'Super Admin', 'gift': 'يُهدى'};

String animPriceLabel(Map o) {
  final d = (o['days'] as num).toInt(), p = (o['price'] as num).toInt();
  return '${d == 0 ? 'دائم' : '$d يوم'} · ${p == 0 ? 'مجاني' : '$p ${o['cur'] == 'coins' ? '🪙' : '💎'}'}';
}

/// متجر الإطارات المتحركة وحقيبتي.
class AnimFramesScreen extends StatefulWidget {
  final String? place; // null = كل الأماكن ، 'vip' / 'super'
  final int tab;
  const AnimFramesScreen({super.key, this.place, this.tab = 0});
  @override
  State<AnimFramesScreen> createState() => _AnimFramesScreenState();
}

class _AnimFramesScreenState extends State<AnimFramesScreen> {
  List<Map<String, dynamic>> _bag = [];
  String? _worn;
  bool _loading = true, _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await AnimFrames.load(force: true);
      _bag = List<Map<String, dynamic>>.from(await supa.from('user_anim_frames').select().eq('user_id', myId));
      final p = await supa.from('profiles').select('sel_frame').eq('id', myId).single();
      _worn = AnimFrames.idOf(p['sel_frame'] as String?);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _run(Future<void> Function() f, String ok) async {
    if (_busy) return;
    _busy = true;
    try {
      await f();
      await _load();
      if (mounted) toast(context, ok);
    } catch (e) {
      final s = '$e';
      const msgs = {
        'not enough': 'رصيدك لا يكفي',
        'already owned': 'الإطار مملوك دائماً',
        'locked': 'هذا الإطار خاص ولا تملك صلاحيته',
        'no user': 'لا يوجد مستخدم بهذا الآيدي',
        'self gift': 'لا يمكنك إهداء نفسك',
        'not giftable': 'هذا الخيار لا يُهدى',
      };
      final m = msgs.entries.where((e) => s.contains(e.key));
      if (mounted) toast(context, m.isEmpty ? friendlyError(e) : m.first.value);
    }
    _busy = false;
  }

  Future<void> _open(Map<String, dynamic> f) async {
    final places = List<String>.from(f['places'] as List);
    final prices = List<Map<String, dynamic>>.from(f['prices'] as List);
    final to = TextEditingController();
    var opt = 0;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF12123A),
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.viewInsetsOf(c).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.all(34),
              child: AnimFrameRing(size: 90, frame: f, playIntro: true, child: const SampleFace()),
            ),
            Text('${f['name']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              for (var i = 0; i < prices.length; i++) ChoiceChip(label: Text(animPriceLabel(prices[i])), selected: opt == i, onSelected: (_) => setS(() => opt = i)),
            ]),
            const SizedBox(height: 10),
            if (prices.isNotEmpty && places.any((p) => p != 'gift'))
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    Navigator.pop(c);
                    _run(() => supa.rpc('anim_frame_buy', params: {'p_id': f['id'], 'p_opt': opt}), 'وصل إلى حقيبتك');
                  },
                  child: const Text('احصل عليه'),
                ),
              ),
            if (places.contains('gift')) ...[
              const SizedBox(height: 8),
              TextField(controller: to, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(hintText: 'آيدي من تريد إهداءه', hintStyle: TextStyle(color: Colors.white54))),
              OutlinedButton.icon(
                onPressed: () {
                  final n = int.tryParse(to.text.trim());
                  if (n == null) return;
                  Navigator.pop(c);
                  _run(() => supa.rpc('anim_frame_buy', params: {'p_id': f['id'], 'p_opt': opt, 'p_to_num': n}), 'أُرسلت الهدية إلى حقيبته');
                },
                icon: const Icon(Icons.card_giftcard_rounded),
                label: const Text('إهداء'),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _grid(List<Widget> cells) => cells.isEmpty
      ? const Center(child: Text('لا توجد إطارات هنا بعد', style: TextStyle(color: C.inkSoft)))
      : GridView.count(crossAxisCount: 2, childAspectRatio: 0.78, padding: const EdgeInsets.all(12), mainAxisSpacing: 10, crossAxisSpacing: 10, children: cells);

  Widget _cell(Map<String, dynamic> f, String sub, Widget? action, VoidCallback? onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1E1B4B), Color(0xFF312E81)])),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(height: 120, child: Center(child: AnimFrameRing(size: 62, frame: f, child: const SampleFace()))),
            Text('${f['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFFFE9A8), fontSize: 11.5)),
            if (action != null) Padding(padding: const EdgeInsets.only(top: 6), child: action),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final shop = AnimFrames.m.values.where((f) {
      final p = List<String>.from(f['places'] as List);
      return f['published'] == true && f['active'] == true && p.isNotEmpty && (widget.place == null || p.contains(widget.place));
    }).toList();
    final now = DateTime.now();
    final bag = _bag.where((b) {
      final ex = DateTime.tryParse('${b['expires_at']}');
      return AnimFrames.m.containsKey(b['frame_id']) && (ex == null || ex.isAfter(now));
    }).toList();
    return DefaultTabController(
      length: 2,
      initialIndex: widget.tab,
      child: Scaffold(
        appBar: AppBar(title: const Text('الإطارات المتحركة'), bottom: const TabBar(tabs: [Tab(text: 'المعروض'), Tab(text: 'حقيبتي')])),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: C.pink))
            : TabBarView(children: [
                _grid([
                  for (final f in shop)
                    _cell(
                        f,
                        [
                          for (final p in List<String>.from(f['places'] as List))
                            if (p == 'vip') 'VIP ${f['vip_min']}+' else kAnimPlaceNames[p] ?? p
                        ].join(' · '),
                        null,
                        () => _open(f)),
                ]),
                _grid([
                  for (final b in bag)
                    _cell(
                      AnimFrames.m[b['frame_id']]!,
                      b['expires_at'] == null ? 'دائم' : 'حتى ${'${b['expires_at']}'.substring(0, 10)}',
                      _worn == b['frame_id']
                          ? OutlinedButton(onPressed: () => _run(() => supa.rpc('anim_frame_equip', params: {'p_id': null}), 'نُزع الإطار'), child: const Text('نزع'))
                          : FilledButton(onPressed: () => _run(() => supa.rpc('anim_frame_equip', params: {'p_id': b['frame_id']}), 'لبست الإطار'), child: const Text('لبس')),
                      null,
                    ),
                ]),
              ]),
      ),
    );
  }
}
