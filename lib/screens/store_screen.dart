import 'package:flutter/material.dart';

import 'anim_frames_screen.dart';
import '../honor.dart';
import '../main.dart';
import '../super_admin.dart';
import '../shop_screen.dart';
import '../store_meta.dart';
import '../theme.dart';
import '../widgets/gem_icon.dart';
import 'vip_tools.dart';

const _tierLabels = {
  'common': 'عادية',
  'rare': 'نادرة',
  'excellent': 'ممتازة',
  'legendary': 'غالية جداً',
  'luxury': 'فخمة جداً',
};

const _tierColors = {
  'common': Color(0xFF94A3B8),
  'rare': Color(0xFF38BDF8),
  'excellent': Color(0xFFA78BFA),
  'legendary': Color(0xFFF5B82E),
  'luxury': Color(0xFFFF6B9D),
};

Widget _tierChip(String tier) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: (_tierColors[tier] ?? C.pink).withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
      child: Text(_tierLabels[tier] ?? tier,
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: _tierColors[tier] ?? C.pink)),
    );

// ============================================================================
// المتجر: إطارات ودخوليات (بالجواهر)
// ============================================================================

class StoreScreen extends StatefulWidget {
  const StoreScreen({super.key});

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  List<Map<String, dynamic>> _items = [];
  Set<String> _owned = {};
  Map<String, dynamic> _me = {};
  int _gems = 0;
  bool _loading = true;
  String _tier = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.from('store_items').select().eq('active', true).order('sort');
      final o = await supa.from('user_items').select('code').eq('user_id', myId).or('expires_at.is.null,expires_at.gt.${DateTime.now().toUtc().toIso8601String()}');
      _items = List<Map<String, dynamic>>.from(r);
      _owned = List<Map<String, dynamic>>.from(o).map((e) => '${e['code']}').toSet();
      _me = await vipInfo(myId);
      final w = await supa.from('wallets').select('gems').eq('user_id', myId).maybeSingle();
      _gems = (w?['gems'] as num?)?.toInt() ?? 0;
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _buy(Map<String, dynamic> it) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('شراء «${it['name']}»', style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Row(mainAxisSize: MainAxisSize.min, children: [
          const Text('السعر: '),
          GemAmount('${it['price']}', size: 18, style: const TextStyle(fontWeight: FontWeight.w900)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.pink),
              onPressed: () => Navigator.pop(d, true),
              child: const Text('شراء')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('buy_item', params: {'p_code': it['code']});
      if (mounted) toast(context, 'تم الشراء 🎉 فعّله من «مظهري»');
      await _load();
    } catch (e) {
      if (mounted) {
        final s = '$e';
        if (s.contains('not enough gems')) {
          toast(context, 'رصيدك من الجواهر لا يكفي');
        } else {
          toast(context, friendlyError(e));
        }
      }
    }
  }

  Widget _card(Map<String, dynamic> it) {
    final code = '${it['code']}';
    final isFrame = it['kind'] == 'frame';
    final owned = _owned.contains(code);
    final name = '${_me['name'] ?? 'اسمك'}';
    Widget preview;
    if (it['kind'] == 'bubble') {
      preview = Center(child: chatBubble(code, const Text('مرحباً بك 👋', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))));
    } else if (isFrame) {
      preview = Center(
        child: FramedAvatar(
          size: kStdAvatar,
          selFrame: code,
          child: Avatar(name: name, url: _me['avatar'] as String?, size: kStdAvatar),
        ),
      );
    } else {
      preview = Center(child: LayoutBuilder(builder: (_, c) => EntryBanner(level: 0, name: name, width: c.maxWidth, storeCode: code)));
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: owned ? C.pink.withValues(alpha: 0.5) : C.line),
        boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 8, offset: Offset(0, 3))],
      ),
      child: Column(children: [
        Row(children: [
          if (isFrame && it['num'] != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xFFF1F1F5), borderRadius: BorderRadius.circular(8)),
              child: Text('#${it['num']}', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Color(0xFF6B7280))),
            ),
          const Spacer(),
          _tierChip('${it['tier']}'),
        ]),
        Expanded(child: preview),
        const SizedBox(height: 4),
        Text('${it['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5)),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: owned
              ? Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(color: const Color(0xFFE8F8EE), borderRadius: BorderRadius.circular(12)),
                  child: const Center(child: Text('✓ تملكه', style: TextStyle(color: C.green, fontWeight: FontWeight.w900, fontSize: 13))),
                )
              : GestureDetector(
                  onTap: () => _buy(it),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.circular(12)),
                    child: Center(
                      child: GemAmount('${it['price']}', size: 15, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13.5)),
                    ),
                  ),
                ),
        ),
      ]),
    );
  }

  Widget _grid(String kind) {
    final list = _items.where((e) => e['kind'] == kind && (_tier == 'all' || e['tier'] == _tier)).toList();
    final tiers = kind == 'frame'
        ? const ['common', 'rare', 'excellent', 'legendary']
        : const ['common', 'excellent', 'luxury'];
    return Column(children: [
      SizedBox(
        height: 46,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          children: [
            for (final t in ['all', ...tiers])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(t == 'all' ? 'الكل' : _tierLabels[t]!),
                  selected: _tier == t,
                  selectedColor: C.pink.withValues(alpha: 0.18),
                  onSelected: (_) => setState(() => _tier = t),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _load,
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: kind == 'frame' ? 2 : 1,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: kind == 'frame' ? 0.84 : (kind == 'bubble' ? 2.6 : 2.1)),
            itemCount: list.length,
            itemBuilder: (_, i) => _card(list[i]),
          ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        backgroundColor: const Color(0xFFFFF7FA),
        appBar: AppBar(
          backgroundColor: Colors.white,
          title: const Text('المتجر', style: TextStyle(fontWeight: FontWeight.w900)),
          actions: [
            IconButton(
              tooltip: 'الإطارات المتحركة وحقيبتي',
              icon: const Icon(Icons.auto_awesome_motion_rounded, color: C.rose),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AnimFramesScreen())),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: const Color(0xFFFFEEF4), borderRadius: BorderRadius.circular(20)),
              child: Center(child: GemAmount('$_gems', size: 16, style: const TextStyle(fontWeight: FontWeight.w900))),
            ),
          ],
          bottom: TabBar(
            indicatorColor: C.rose,
            labelColor: C.rose,
            unselectedLabelColor: C.inkSoft,
            onTap: (_) => setState(() => _tier = 'all'),
            isScrollable: true,
            tabs: const [Tab(text: 'الإطارات'), Tab(text: 'الدخوليات'), Tab(text: 'الفقاعات'), Tab(text: 'إطارات اللاعبين')],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: C.pink))
            : TabBarView(children: [_grid('frame'), _grid('entry'), _grid('bubble'), const PlayerFramesShopTab()]),
      ),
    );
  }
}

/// متجر الشحن: شراء الجواهر (الشاشة القديمة)
class ChargeStoreScreen extends StatelessWidget {
  const ChargeStoreScreen({super.key});
  @override
  Widget build(BuildContext context) => const ShopScreen();
}

// ============================================================================
// مظهري: اختيار الدخولية والإطار وعرض الألقاب
// ============================================================================

class LookScreen extends StatefulWidget {
  const LookScreen({super.key});

  @override
  State<LookScreen> createState() => _LookScreenState();
}

class _LookScreenState extends State<LookScreen> {
  Map<String, dynamic> _me = {};
  List<Map<String, dynamic>> _owned = []; // عناصر المتجر المملوكة
  List<Map<String, dynamic>> _players = []; // إطارات لاعبين مملوكة {id,name,image_url}
  List<String> _titles = [];
  String? _frameSel; // 'auto' | 'none' | كود | 'p:<id>'
  String? _entrySel; // 'auto' | 'none' | كود
  String _bubbleSel = 'none';
  bool _loading = true, _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _me = await vipInfo(myId);
      final o = await supa.from('user_items').select('code, store_items(code, kind, tier, name, num)').eq('user_id', myId).or('expires_at.is.null,expires_at.gt.${DateTime.now().toUtc().toIso8601String()}');
      _owned = List<Map<String, dynamic>>.from(o)
          .map((e) => Map<String, dynamic>.from(e['store_items'] as Map))
          .toList();
      final pf = await supa.from('user_frames').select('frames(id, name, image_url, status)').eq('user_id', myId);
      _players = List<Map<String, dynamic>>.from(pf)
          .map((e) => Map<String, dynamic>.from(e['frames'] as Map))
          .where((f) => f['status'] == 'approved')
          .toList();
      final t = await supa.from('user_titles').select('code').eq('user_id', myId);
      _titles = List<Map<String, dynamic>>.from(t).map((e) => '${e['code']}').toList();
      final fu = (_me['frame'] as String?) ?? '';
      final sf = _me['selFrame'] as String?;
      if (fu.isNotEmpty) {
        final m = _players.where((f) => f['image_url'] == fu);
        _frameSel = m.isEmpty ? 'auto' : 'p:${m.first['id']}';
      } else {
        _frameSel = sf ?? 'auto';
      }
      _entrySel = (_me['selEntry'] as String?) ?? 'auto';
      _bubbleSel = (_me['selBubble'] as String?) ?? 'none';
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _saveFrame() async {
    setState(() => _saving = true);
    try {
      final s = _frameSel ?? 'auto';
      if (s.startsWith('af:')) {
        // إطار متحرك ملبوس أصلاً — لا تغيير
      } else if (s.startsWith('p:')) {
        await supa.rpc('equip_frame', params: {'p_id': s.substring(2)});
      } else {
        await supa.rpc('equip_item', params: {'p_kind': 'frame', 'p_code': s == 'auto' ? null : s});
      }
      if (mounted) toast(context, 'تم حفظ الإطار ✨');
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _saveEntry() async {
    setState(() => _saving = true);
    try {
      final s = _entrySel ?? 'auto';
      await supa.rpc('equip_item', params: {'p_kind': 'entry', 'p_code': s == 'auto' ? null : s});
      if (mounted) toast(context, 'تم حفظ الدخولية ✨');
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _saving = false);
  }

  Widget _empty(String what) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const SizedBox(height: 20),
          Icon(Icons.storefront_rounded, size: 46, color: C.pink.withValues(alpha: 0.6)),
          const SizedBox(height: 10),
          Text('ليس لديك $what حالياً', style: const TextStyle(fontWeight: FontWeight.w800, color: C.inkMid)),
          const SizedBox(height: 10),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.pink),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen()));
              await _load();
            },
            child: const Text('اذهب إلى المتجر'),
          ),
        ]),
      );

  Widget _opt({required bool on, required VoidCallback tap, required Widget child, required String label}) => GestureDetector(
        onTap: tap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? C.rose : C.line, width: on ? 2.2 : 1),
          ),
          child: Column(children: [
            Expanded(child: Center(child: child)),
            const SizedBox(height: 4),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: on ? C.rose : C.ink)),
          ]),
        ),
      );

  Widget _animButton({String? place}) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => AnimFramesScreen(place: place, tab: place == null ? 1 : 0)));
          if (mounted) await _load();
        },
        icon: const Icon(Icons.auto_awesome_motion_rounded),
        label: Text(place == 'super' ? 'إطارات Super Admin المتحركة' : 'الإطارات المتحركة وحقيبتي', style: const TextStyle(fontWeight: FontWeight.w900)),
      );

  Widget _framesTab() {
    final lvl = (_me['level'] as int?) ?? 0;
    final name = '${_me['name'] ?? ''}';
    final av = _me['avatar'] as String?;
    final frames = _owned.where((e) => e['kind'] == 'frame').toList();
    final hp = (_me['honor'] as int?) ?? 0;
    final hinfo = honorOf(hp);
    Widget sample(String? sel, {String? url}) => FramedAvatar(
        size: kStdAvatar, selFrame: sel, frameUrl: url, vipLevel: sel == 'auto' ? lvl : 0, honorPts: hp, child: Avatar(name: name, url: av, size: kStdAvatar));
    final cur = _frameSel ?? 'auto';
    String? curSel;
    String? curUrl;
    if (cur.startsWith('p:')) {
      final m = _players.where((f) => 'p:${f['id']}' == cur);
      curUrl = m.isEmpty ? null : m.first['image_url'] as String?;
    } else if (cur != 'auto') {
      curSel = cur;
    }
    return ListView(padding: const EdgeInsets.all(14), children: [
      Center(
        child: SizedBox(
          width: 130,
          height: 130,
          child: Center(
            child: FramedAvatar(
              size: kStdAvatar,
              vipLevel: cur == 'auto' ? lvl : 0,
              selFrame: curSel,
              frameUrl: curUrl,
              honorPts: hp,
              child: Avatar(name: name, url: av, size: kStdAvatar),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: _animButton(),
      ),
      if (frames.isEmpty && _players.isEmpty) _empty('إطارات') else
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.82,
          children: [
            if (lvl > 0)
              _opt(on: cur == 'auto', tap: () => setState(() => _frameSel = 'auto'), label: 'إطار VIP', child: SizedBox(width: 90, height: 90, child: Center(child: sample('auto')))),
            if (hinfo.ranked)
              _opt(on: cur == 'hon', tap: () => setState(() => _frameSel = 'hon'), label: 'إطار مستواي', child: SizedBox(width: 90, height: 90, child: Center(child: sample('hon')))),
            for (var t = 0; t < kHonorTiers.length; t++)
              if (hinfo.idx >= t * 4 + 3)
                _opt(
                    on: cur == 'hon:${kHonorTiers[t].key}',
                    tap: () => setState(() => _frameSel = 'hon:${kHonorTiers[t].key}'),
                    label: kHonorTiers[t].name,
                    child: SizedBox(width: 90, height: 90, child: Center(child: sample('hon:${kHonorTiers[t].key}')))),
            _opt(
                on: cur == 'none',
                tap: () => setState(() => _frameSel = 'none'),
                label: 'بدون إطار',
                child: const Icon(Icons.block_rounded, color: C.iconSoft, size: 30)),
            for (final f in frames)
              _opt(
                  on: cur == f['code'],
                  tap: () => setState(() => _frameSel = '${f['code']}'),
                  label: f['num'] != null ? '#${f['num']} ${f['name']}' : '${f['name']}',
                  child: SizedBox(width: 90, height: 90, child: Center(child: sample('${f['code']}')))),
            for (final f in _players)
              _opt(
                  on: cur == 'p:${f['id']}',
                  tap: () => setState(() => _frameSel = 'p:${f['id']}'),
                  label: '${f['name']}',
                  child: SizedBox(width: 90, height: 90, child: Center(child: sample(null, url: f['image_url'] as String?)))),
          ],
        ),
      const SizedBox(height: 16),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: C.pink, padding: const EdgeInsets.symmetric(vertical: 13)),
        onPressed: _saving ? null : _saveFrame,
        child: const Text('حفظ', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
    ]);
  }

  Widget _entriesTab() {
    final lvl = (_me['level'] as int?) ?? 0;
    final name = '${_me['name'] ?? ''}';
    final av = _me['avatar'] as String?;
    final entries = _owned.where((e) => e['kind'] == 'entry').toList();
    final cur = _entrySel ?? 'auto';
    Widget banner(String? code) => LayoutBuilder(
        builder: (_, c) => EntryBanner(level: code == null ? lvl : 0, name: name, avatarUrl: av, width: c.maxWidth, storeCode: code));
    Widget optRow({required bool on, required VoidCallback tap, required String label, required Widget child}) => GestureDetector(
          onTap: tap,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: on ? C.rose : C.line, width: on ? 2.2 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(on ? Icons.check_circle_rounded : Icons.circle_outlined, color: on ? C.rose : C.iconSoft, size: 20),
                const SizedBox(width: 6),
                Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              ]),
              const SizedBox(height: 8),
              child,
            ]),
          ),
        );
    return ListView(padding: const EdgeInsets.all(14), children: [
      if (lvl > 0)
        optRow(on: cur == 'auto', tap: () => setState(() => _entrySel = 'auto'), label: 'دخولية VIP $lvl', child: banner(null)),
      optRow(
          on: cur == 'none',
          tap: () => setState(() => _entrySel = 'none'),
          label: 'بدون دخولية',
          child: const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('لن تظهر دخولية عند دخولك', style: TextStyle(color: C.inkSoft, fontSize: 12.5)))),
      if (entries.isEmpty && lvl == 0) _empty('دخوليات'),
      for (final e in entries)
        optRow(on: cur == e['code'], tap: () => setState(() => _entrySel = '${e['code']}'), label: '${e['name']}', child: banner('${e['code']}')),
      if (entries.isEmpty && lvl > 0)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Center(child: Text('تملك دخولية VIP فقط، يمكنك شراء المزيد من المتجر', style: TextStyle(color: C.inkSoft.withValues(alpha: 0.9), fontSize: 12.5))),
        ),
      const SizedBox(height: 8),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: C.pink, padding: const EdgeInsets.symmetric(vertical: 13)),
        onPressed: _saving ? null : _saveEntry,
        child: const Text('حفظ', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
    ]);
  }

  Future<void> _saveBubble() async {
    setState(() => _saving = true);
    try {
      await supa.rpc('equip_item', params: {'p_kind': 'bubble', 'p_code': _bubbleSel == 'none' ? null : _bubbleSel});
      if (mounted) toast(context, 'تم حفظ الفقاعة ✨');
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _saving = false);
  }

  Widget _bubblesTab() {
    final list = _owned.where((e) => e['kind'] == 'bubble').toList();
    Widget row(String code, String label, Widget preview) => GestureDetector(
          onTap: () => setState(() => _bubbleSel = code),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _bubbleSel == code ? C.rose : C.line, width: _bubbleSel == code ? 2.2 : 1),
            ),
            child: Row(children: [
              Icon(_bubbleSel == code ? Icons.check_circle_rounded : Icons.circle_outlined, color: _bubbleSel == code ? C.rose : C.iconSoft, size: 20),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              const Spacer(),
              preview,
            ]),
          ),
        );
    return ListView(padding: const EdgeInsets.all(14), children: [
      row('none', 'بدون فقاعة', const Text('رسالة عادية', style: TextStyle(color: C.inkSoft))),
      if (list.isEmpty)
        const Padding(padding: EdgeInsets.all(20), child: Center(child: Text('لا تملك فقاعات بعد، اشترِ من المتجر', style: TextStyle(color: C.inkSoft)))),
      for (final e in list)
        row('${e['code']}', '${e['name']}', chatBubble('${e['code']}', const Text('مرحباً بك 👋', style: TextStyle(fontWeight: FontWeight.w700)))),
      const SizedBox(height: 8),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: C.pink, padding: const EdgeInsets.symmetric(vertical: 13)),
        onPressed: _saving ? null : _saveBubble,
        child: const Text('حفظ', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
    ]);
  }

  Widget _suitTab() {
    final on = SuperAdmins.me;
    return ListView(padding: const EdgeInsets.all(14), children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: on ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(14)),
        child: Text(on ? 'بدلة Super Admin فعّالة على حسابك وتظهر تلقائياً للجميع' : 'لا تملك Super Admin بعد. تظهر لك البدلة هنا ويمكنك تجربتها.',
            textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      const SizedBox(height: 12),
      const SuperSuitShowcase(dark: false),
      const SizedBox(height: 12),
      _animButton(place: 'super'),
      if (!on) ...[
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB91C1C), minimumSize: const Size.fromHeight(50)),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SuperAdminScreen())),
          child: const Text('شراء Super Admin', style: TextStyle(fontWeight: FontWeight.w900)),
        ),
      ],
    ]);
  }

  Widget _titlesTab() {
    final codes = _titles.where((c) => titleAsset(c) != null).toList()..sort();
    if (codes.isEmpty) {
      return const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('لا توجد ألقاب بعد. تُكتسب ألقاب VIP عند وصولك لكل مستوى.', textAlign: TextAlign.center, style: TextStyle(color: C.inkSoft, height: 1.6))));
    }
    return GridView.count(
      padding: const EdgeInsets.all(14),
      crossAxisCount: 3,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 0.9,
      children: [
        for (final c in codes)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
            child: Column(children: [
              Expanded(child: Image.asset(titleAsset(c)!, fit: BoxFit.contain)),
              const SizedBox(height: 4),
              Text('VIP ${c.substring(3)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
            ]),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: const Color(0xFFFFF7FA),
        appBar: AppBar(
          backgroundColor: Colors.white,
          title: const Text('مظهري', style: TextStyle(fontWeight: FontWeight.w900)),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: C.pink, visualDensity: VisualDensity.compact),
                onPressed: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen()));
                  await _load();
                },
                icon: const Icon(Icons.storefront_rounded, size: 18),
                label: const Text('المتجر'),
              ),
            ),
          ],
          bottom: const TabBar(
            indicatorColor: C.rose,
            labelColor: C.rose,
            unselectedLabelColor: C.inkSoft,
            isScrollable: true,
            tabs: [Tab(text: 'الدخوليات'), Tab(text: 'الإطارات'), Tab(text: 'الفقاعات'), Tab(text: 'الألقاب'), Tab(text: 'بدلة السوبر أدمن')],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: C.pink))
            : TabBarView(children: [_entriesTab(), _framesTab(), _bubblesTab(), _titlesTab(), _suitTab()]),
      ),
    );
  }
}
