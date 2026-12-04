import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../level.dart';
import '../main.dart';
import '../shop_screen.dart';
import '../theme.dart';
import 'admin_screen.dart';
import 'challenge.dart';
import 'follows_screen.dart';
import 'challenges_screen.dart';
import 'chat_screen.dart';
import 'edit_profile_screen.dart';
import 'profile_actions.dart';
import 'rewards_screen.dart';
import 'settings_screen.dart';
import 'visitors_screen.dart';
import '../vip.dart';
import '../widgets/gem_icon.dart';

const _ink = Color(0xFF1F2937);
const _ink2 = Color(0xFF4A4458);
const _sub = Color(0xFF9AA0AE);
const _line = Color(0xFFEDEEF3);
const _soft = Color(0xFFF7F7FA);
const _violet = Color(0xFFFF3B7F);

class ProfileScreen extends StatefulWidget {
  final String userId;
  final bool embedded;
  final Map<String, dynamic>? seed; // للاختبار فقط
  const ProfileScreen({super.key, required this.userId, this.embedded = false, this.seed});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _p;
  bool _loading = true;
  bool _viewerAdmin = false;
  ({int gems, bool adsFree, int rubyPts})? _wallet;
  bool _converting = false;
  List<Map<String, dynamic>> _gifts = [];
  int _vipLevel = 0;
  Map<String, dynamic>? _couple;

  Future<void> _loadGifts() async {
    try {
      final r = await supa.rpc('user_gifts', params: {'p_id': widget.userId}) as List;
      if (mounted) setState(() => _gifts = List<Map<String, dynamic>>.from(r));
    } catch (_) {}
  }

  Widget _giftsCard() {
    if (_gifts.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: C.glass, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('الهدايا المستلمة', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 8, children: [
          for (final g in _gifts)
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text((g['emoji'] as String?) ?? '🎁', style: const TextStyle(fontSize: 26)),
              Text('${g['name']} ×${g['qty']}', style: const TextStyle(fontSize: 11)),
            ]),
        ]),
      ]),
    );
  }
  int _tab = 1; // 0 المنشورات، 1 الملف الشخصي، 2 الشرف، 3 العلاقة
  Map<String, dynamic> _extra = {}; // photos / tags / birthday (من v12)
  DateTime? _created;

  bool get _isMe => widget.userId == myId;

  Future<void> _loadWallet() async {
    if (!_isMe) return;
    try {
      final w = await fetchWallet();
      if (mounted) setState(() => _wallet = w);
    } catch (_) {}
  }

  Future<void> _convert(int n) async {
    if (_converting) return;
    setState(() => _converting = true);
    try {
      final g = await supa.rpc('convert_rubies', params: {'p_count': n}) as int;
      if (mounted) toast(context, 'تم تحويل الياقوت إلى $g 💎');
      await _loadWallet();
    } catch (e) {
      if (mounted) toast(context, e.toString().contains('no rubies') ? 'لا توجد ياقوتات كافية' : friendlyError(e));
    } finally {
      if (mounted) setState(() => _converting = false);
    }
  }

  Widget _walletCard() {
    final w = _wallet;
    final rubies = (w?.rubyPts ?? 0) ~/ rubyPtsPer;
    final part = (w?.rubyPts ?? 0) % rubyPtsPer;
    const red = Color(0xFFFF5C8A);
    Widget conv(String label, int n, bool on) => Expanded(
          child: OutlinedButton(
            onPressed: on && !_converting ? () => _convert(n) : null,
            style: OutlinedButton.styleFrom(
                foregroundColor: _ink,
                side: BorderSide(color: on ? red : _line),
                padding: const EdgeInsets.symmetric(horizontal: 4)),
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: const TextStyle(fontSize: 12))),
          ),
        );
    return _lcard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: InkWell(
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopScreen()));
                _loadWallet();
              },
              child: Row(children: [
                const GemIcon(size: 24),
                const SizedBox(width: 6),
                Text('${w?.gems ?? 0}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                const SizedBox(width: 4),
                const Text('جوهرة', style: TextStyle(color: _sub, fontSize: 12)),
                const SizedBox(width: 4),
                const Icon(Icons.add_circle_rounded, size: 18, color: C.pink),
              ]),
            ),
          ),
          Container(width: 1, height: 28, color: _line),
          const SizedBox(width: 12),
          Expanded(
            child: Row(children: [
              const GemIcon(size: 24, ruby: true),
              const SizedBox(width: 6),
              Text('$rubies', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
              const SizedBox(width: 4),
              const Text('ياقوت', style: TextStyle(color: _sub, fontSize: 12)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Text(
            rubies == 0
                ? 'تحصل على ياقوتة عن كل $rubyPtsPer جوهرة تُهدى إليك (تبقى $part/$rubyPtsPer)'
                : 'ياقوتاتك تساوي ${rubies * rubyToGems} 💎  (الياقوتة = $rubyToGems 💎)',
            style: const TextStyle(color: _sub, fontSize: 12)),
        const SizedBox(height: 8),
        InkWell(
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const RewardsScreen()));
            _loadWallet();
          },
          child: const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Text('🎁', style: TextStyle(fontSize: 16)),
              SizedBox(width: 6),
              Text('مكافآت مجانية: ماسات يومية وروليت ومهام',
                  style: TextStyle(color: Color(0xFFB45309), fontSize: 12, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
        Row(children: [
          conv('تحويل 1', 1, rubies >= 1),
          const SizedBox(width: 6),
          conv('تحويل 5', 5, rubies >= 5),
          const SizedBox(width: 6),
          conv('تحويل الكل (${rubies * rubyToGems} 💎)', 0, rubies >= 1),
        ]),
      ]),
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.seed != null) {
      _p = widget.seed;
      _loading = false;
      _extra = {
        for (final k in const ['photos', 'tags', 'birthday'])
          if (widget.seed!.containsKey(k)) k: widget.seed![k]
      };
    }
    _load();
    _loadExtra();
    _loadWallet();
    _loadGifts();
    if (!_isMe) {
      Future(() async {
        try {
          await supa.rpc('visit_profile', params: {'p_id': widget.userId});
        } catch (_) {}
      });
    }
  }

  Future<void> _load() async {
    try {
      final a = await supa.rpc('am_i_admin');
      if (mounted) setState(() => _viewerAdmin = a == true);
    } catch (_) {}
    try {
      final r = await supa.rpc('get_profile', params: {'p_id': widget.userId}) as List;
      if (!mounted) return;
      setState(() {
        _p = r.isEmpty ? null : Map<String, dynamic>.from(r.first as Map);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      toast(context, friendlyError(e));
    }
  }

  Future<void> _toggleFollow() async {
    final p = _p!;
    final f = p['is_following'] == true;
    try {
      await supa.rpc(f ? 'unfollow_user' : 'follow_user', params: {'p_id': p['id']});
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _toggleVerified() async {
    final p = _p!;
    try {
      await supa.rpc('admin_set_verified',
          params: {'p_id': p['id'], 'p_v': !(p['verified'] == true)});
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _vip(int days) async {
    try {
      await supa.rpc('admin_set_vip', params: {'p_id': _p!['id'], 'p_days': days});
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _giveVip() async {
    final lv = await showDialog<int>(
      context: context,
      builder: (d) => SimpleDialog(
        title: const Text('اختر مستوى VIP (30 يوماً)'),
        children: [
          for (final t in kVipTiers)
            SimpleDialogOption(
                onPressed: () => Navigator.pop(d, t.level), child: Text('${t.level} · ${t.name}')),
        ],
      ),
    );
    if (lv == null) return;
    try {
      await supa.rpc('admin_give_vip', params: {'p_id': _p!['id'], 'p_level': lv, 'p_days': 30});
      await _load();
      await _loadExtra();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _setLevel() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('تعيين المستوى (1 - 100)'),
        content: TextField(controller: c, keyboardType: TextInputType.number),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('تطبيق')),
        ],
      ),
    );
    final l = int.tryParse(c.text.trim());
    if (ok != true || l == null) return;
    try {
      await supa.rpc('admin_set_level', params: {'p_id': _p!['id'], 'p_level': l});
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _edit() async {
    final base = {..._p!, ..._extra};
    final ch = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => EditProfileScreen(profile: base)));
    if (ch == true) {
      await _load();
      await _loadExtra();
    }
  }

  Future<void> _cover() async {
    if (await changeCover(context)) await _load();
  }

  Future<void> _avatar() async {
    if (await changeAvatar(context)) await _load();
  }

  int _n(String k) => (_p![k] as num?)?.toInt() ?? 0;

  Future<void> _loadExtra() async {
    try {
      final r = await supa.from('profiles').select('created_at').eq('id', widget.userId).single();
      _created = DateTime.tryParse('${r['created_at']}')?.toLocal();
    } catch (_) {}
    try {
      final r = await supa
          .from('profiles')
          .select('photos, tags, birthday')
          .eq('id', widget.userId)
          .single();
      _extra = Map<String, dynamic>.from(r);
    } catch (_) {} // الأعمدة غير موجودة قبل تشغيل v12
    try {
      final v = await supa.from('profiles').select('vip_level').eq('id', widget.userId).single();
      _vipLevel = (v['vip_level'] as num?)?.toInt() ?? 0;
    } catch (_) {} // قبل تشغيل v23
    _couple = await fetchActiveCouple(widget.userId);
    if (mounted) setState(() {});
  }


  Widget _defaultCover() => Image.asset('assets/theme/knight_banner.jpg', fit: BoxFit.cover);
  Widget _vipCard(Map<String, dynamic> p) {
    final st = vipState(p);
    final gold = const [Color(0xFFFBBF24), Color(0xFFF97316)];
    String title, sub;
    if (st == 'active') {
      title = 'عضو VIP';
      sub = 'من ${fmtDate(p['vip_start'])} · ينتهي ${fmtDate(p['vip_end'])} (باقي ${vipDaysLeft(p)} يوم)';
    } else if (st == 'former') {
      title = 'VIP سابق';
      sub = 'كان VIP من ${fmtDate(p['vip_start'])} حتى ${fmtDate(p['vip_end'])}';
    } else {
      title = 'بدون VIP';
      sub = 'لم يشترك بعد';
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: st == 'active' ? LinearGradient(colors: gold) : null,
        color: st == 'active' ? null : _soft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: st == 'active' ? _sub : _line),
      ),
      child: Row(children: [
        Icon(Icons.diamond_rounded,
            color: st == 'active' ? Colors.white : (st == 'former' ? C.orange : _sub),
            size: 30),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            Text(sub,
                style: TextStyle(
                    fontSize: 12, color: st == 'active' ? Colors.white : _sub)),
          ]),
        ),
      ]),
    );
  }

  Widget _tile(IconData icon, List<Color> colors, String title, String sub, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _lcard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: colors),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text(sub, style: const TextStyle(color: _sub, fontSize: 12)),
            ]),
          ),
          const Icon(Icons.chevron_left_rounded, color: _sub),
        ]),
      ),
    );
  }

  // ======================= الواجهة الجديدة (ورقة فاتحة) =======================

  Widget _lcard({required Widget child, VoidCallback? onTap, EdgeInsets padding = const EdgeInsets.all(14)}) {
    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: _soft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: child,
    );
    return onTap == null ? box : GestureDetector(onTap: onTap, child: box);
  }

  static const _signs = [
    'الجدي', 'الدلو', 'الحوت', 'الحمل', 'الثور', 'الجوزاء',
    'السرطان', 'الأسد', 'العذراء', 'الميزان', 'العقرب', 'القوس', 'الجدي',
  ];
  static const _cuts = [20, 19, 21, 20, 21, 21, 23, 23, 23, 23, 22, 22];

  String _zodiac(DateTime d) => 'برج ${_signs[d.day < _cuts[d.month - 1] ? d.month - 1 : d.month]}';

  String _since(DateTime d) {
    final days = DateTime.now().difference(d).inDays;
    if (days < 1) return 'اليوم';
    if (days < 30) return '$days يوم';
    if (days < 365) return '${days ~/ 30} شهر';
    return '${days ~/ 365} سنة';
  }

  String _k(int n) => n >= 1000 ? '${(n / 1000).toStringAsFixed(1)}k' : '$n';

  List<String> _plist(String k) => ((_extra[k] ?? const []) as List).map((e) => '$e').toList();

  Widget _roundBtn(IconData i, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(color: Colors.black38, shape: BoxShape.circle),
          child: Icon(i, size: 24, color: Colors.white),
        ),
      );

  Widget _pill(Widget child, {VoidCallback? onTap}) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(16)),
          child: child,
        ),
      );

  Widget _header(Map<String, dynamic> p) {
    final h = (MediaQuery.sizeOf(context).height * 0.44).clamp(340.0, 440.0).toDouble();
    final cover = (p['cover_url'] ?? '') as String;
    final av = (p['avatar_url'] ?? '') as String;
    final img = cover.isNotEmpty ? cover : av;
    final g = (p['gender'] ?? '').toString();
    final female = g.contains('أنثى') || g.toLowerCase().contains('female');
    final male = g.contains('ذكر') || g.toLowerCase() == 'male';
    final age = p['age'];
    return SizedBox(
      height: h,
      child: Stack(fit: StackFit.expand, children: [
        if (img.isNotEmpty)
          Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _defaultCover())
        else
          _defaultCover(),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x73000000), Color(0x00000000), Color(0x00000000), Color(0xCC000000)],
              stops: [0, 0.25, 0.5, 1],
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: Row(children: [
                if (!widget.embedded)
                  _roundBtn(Icons.chevron_right_rounded, () => Navigator.pop(context))
                else
                  const SizedBox(width: 40),
                const Spacer(),
                if (_isMe) ...[
                  _roundBtn(Icons.edit_rounded, _edit),
                  const SizedBox(width: 8),
                ],
                _roundBtn(Icons.more_horiz_rounded, _menu),
              ]),
            ),
          ),
        ),
        // الصورة والاسم والأرقام (يمين الغلاف)
        Positioned(
          right: 16,
          left: 16,
          bottom: 66,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (activeVipLevel(p, _vipLevel) > 0)
              VipAvatarFrame(
                  name: p['name'] as String,
                  url: av.isEmpty ? null : av,
                  size: 84,
                  level: activeVipLevel(p, _vipLevel))
            else
            Container(
              width: 92,
              height: 92,
              padding: const EdgeInsets.all(2.5),
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: brandGradient),
              child: ClipOval(
                child: av.isEmpty
                    ? _avatarFallback(p['name'] as String)
                    : Image.network(av,
                        fit: BoxFit.cover,
                        width: 87,
                        height: 87,
                        errorBuilder: (_, __, ___) => _avatarFallback(p['name'] as String)),
              ),
            ),
            const SizedBox(height: 8),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: Text(p['name'] as String,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(blurRadius: 6, color: Colors.black54)])),
              ),
              if (p['verified'] == true) ...[
                const SizedBox(width: 6),
                const Icon(Icons.verified_rounded, color: Color(0xFF4DA3FF), size: 22),
              ],
              if (vipState(p) == 'active') ...[
                const SizedBox(width: 6),
                const Icon(Icons.diamond_rounded, color: Color(0xFFFBBF24), size: 20),
              ],
              if (age != null || male || female) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(
                      color: const Color(0xFFE3F1FF), borderRadius: BorderRadius.circular(14)),
                  child: Text('${age ?? ''} ${female ? '♀' : (male ? '♂' : '')}'.trim(),
                      style: TextStyle(
                          color: female ? const Color(0xFFE0407F) : const Color(0xFF3B9BFF),
                          fontWeight: FontWeight.w800,
                          fontSize: 14)),
                ),
              ],
            ]),
            const SizedBox(height: 8),
            Row(mainAxisSize: MainAxisSize.min, children: [
              _pill(
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('ID:${p['num']}',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 6),
                  const Icon(Icons.copy_rounded, size: 15, color: Colors.white70),
                ]),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: '${p['num']}'));
                  toast(context, 'تم نسخ الرقم');
                },
              ),
              const SizedBox(width: 8),
              _pill(
                Text('${_k(_n('followers'))} متابعين',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                onTap: () => _openFollows(true),
              ),
            ]),
            if (_couple != null) ...[
              const SizedBox(height: 8),
              _pill(
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.favorite_rounded, size: 15, color: Color(0xFFFF8FB1)),
                  const SizedBox(width: 6),
                  Text(
                      '${_couple!['partner_name']} · ${(_couple!['days'] as int) == 0 ? 'اليوم' : '${_couple!['days']} يوم'}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ]),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ProfileScreen(userId: _couple!['partner_id'] as String))),
              ),
            ],
          ]),
        ),
        // حافة بيضاء مدورة تتداخل مع الغلاف
        Positioned(
          left: 0,
          right: 0,
          bottom: -1,
          child: Container(
            height: 24,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _avatarFallback(String name) {
    final t = name.trim();
    return Container(
      color: C.pink,
      alignment: Alignment.center,
      child: Text(t.isEmpty ? '?' : t.characters.first,
          style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: Colors.white)),
    );
  }

  Widget _sec(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
      );

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 118, child: Text(k, style: const TextStyle(color: _sub, fontSize: 16))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w500))),
        ]),
      );

  Widget _chipSoft(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(color: const Color(0xFFF3F3F6), borderRadius: BorderRadius.circular(22)),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
      );

  void _viewPhoto(String url) => showDialog(
        context: context,
        builder: (c) => Dialog.fullscreen(
          backgroundColor: const Color(0xFF374151),
          child: GestureDetector(
            onTap: () => Navigator.pop(c),
            child: InteractiveViewer(child: Center(child: Image.network(url))),
          ),
        ),
      );

  Widget _infoSection(Map<String, dynamic> p) {
    final photos = _plist('photos');
    final tags = _plist('tags');
    final hobbies = ((p['hobbies'] ?? []) as List).cast<String>();
    final bd = DateTime.tryParse('${_extra['birthday'] ?? ''}');
    final rows = <(String, String)>[
      if (bd != null) ('الكوكبة', _zodiac(bd)),
      if (((p['region'] ?? '') as String).isNotEmpty) ('المنطقة', p['region'] as String),
      if (((p['nationality'] ?? '') as String).isNotEmpty) ('الجنسية', p['nationality'] as String),
      if (((p['gender'] ?? '') as String).isNotEmpty) ('الجنس', p['gender'] as String),
      if (((p['language'] ?? '') as String).isNotEmpty) ('اللغة', p['language'] as String),
      if (((p['marital'] ?? '') as String).isNotEmpty) ('الحالة', p['marital'] as String),
      if (_created != null) ('العمر في نستأنس', _since(_created!)),
      if (((p['bio'] ?? '') as String).isNotEmpty) ('السيرة الذاتية', p['bio'] as String),
      if (((p['interests'] ?? '') as String).isNotEmpty) ('الاهتمامات', p['interests'] as String),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (photos.isNotEmpty) ...[
        _sec('المنشورات'),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final u in photos)
              GestureDetector(
                onTap: () => _viewPhoto(u),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(u, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: _line)),
                ),
              ),
          ],
        ),
      ],
      _sec('عني'),
      if (tags.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: [for (final t in tags) _chipSoft(t)]),
      if (tags.isNotEmpty) const SizedBox(height: 8),
      if (rows.isEmpty && tags.isEmpty)
        Text(_isMe ? 'اضغط زر التعديل في الأعلى لإضافة معلوماتك' : 'لم يضف معلومات بعد',
            style: const TextStyle(color: _sub, fontSize: 15)),
      for (final r in rows) _kv(r.$1, r.$2),
      if (hobbies.isNotEmpty) ...[
        _sec('الهوايات'),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final h in hobbies) _chipSoft(h)]),
      ],
    ]);
  }

  void _sheet(Widget child) => showModalBottomSheet(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (_) => SafeArea(
          child: Padding(padding: const EdgeInsets.all(20), child: SingleChildScrollView(child: child)),
        ),
      );

  Widget _statItem(String label, Object v, {VoidCallback? onTap}) => Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(children: [
            Text('$v', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: _ink)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: _sub, fontSize: 13)),
          ]),
        ),
      );

  Widget _statsRow(Map<String, dynamic> p) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Row(children: [
          _statItem('الزوار', p['visits'] ?? 0,
              onTap: _isMe ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VisitorsScreen())) : null),
          _statItem('المتابعون', p['followers'] ?? 0, onTap: () => _openFollows(true)),
          _statItem('يتابع', p['following'] ?? 0, onTap: () => _openFollows(false)),
        ]),
      );

  Widget _summaryCard(Color bg, String label, Widget icon, Widget value, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              icon,
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _ink)),
                  const SizedBox(height: 4),
                  value,
                ]),
              ),
            ]),
          ),
        ),
      );

  Widget _summaryCards(Map<String, dynamic> p) {
    final w = _wallet;
    final ach = achievements.where((a) => a.test(p)).toList();
    return Row(children: [
      _summaryCard(
        const Color(0xFFEAF3FF),
        'الجواهر',
        const GemIcon(size: 26),
        Text('${w?.gems ?? 0}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: _ink)),
        () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopScreen())),
      ),
      const SizedBox(width: 10),
      _summaryCard(
        const Color(0xFFFFF1E6),
        'الإنجازات',
        const Icon(Icons.emoji_events_rounded, size: 26, color: Color(0xFFF59E0B)),
        Text('${ach.length}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: _ink)),
        () => _sheet(Wrap(spacing: 10, runSpacing: 12, children: [
          for (final a in achievements) AchBadge(a: a, earned: a.test(p), size: 52),
        ])),
      ),
    ]);
  }

  Widget _inviteCard() => _lcard(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          const Icon(Icons.card_giftcard_rounded, color: C.pink),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('ادعُ أصدقاءك إلى نستأنس', style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.pink),
            onPressed: () => _share(_p!),
            child: const Text('+ دعوة صديق'),
          ),
        ]),
      );

  Widget _gridTile(String label, IconData icon, Color bg, VoidCallback onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
            child: Icon(icon, size: 28, color: _ink2),
          ),
          const SizedBox(height: 6),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _ink)),
        ]),
      );

  Widget _featureGrid(Map<String, dynamic> p) {
    const soon = 'قريباً';
    void later() => toast(context, soon);
    final tiles = <Widget>[
      _gridTile('VIP', Icons.diamond_rounded, const Color(0xFFFEF3C7), () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const VipScreen()));
        await _load();
        await _loadExtra();
      }),
      _gridTile('مستوى اللعبة', Icons.sports_esports_rounded, const Color(0xFFFCE7F3), later),
      _gridTile('النبيل', Icons.workspace_premium_rounded, const Color(0xFFFFEDD5), later),
      _gridTile('مستوى الشرف', Icons.military_tech_rounded, const Color(0xFFEDE9FE), later),
      _gridTile('متجر', Icons.storefront_rounded, const Color(0xFFE0F2FE),
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopScreen()))),
      _gridTile('كابلز', Icons.favorite_rounded, const Color(0xFFFCE7F3), () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const CoupleScreen()));
        await _loadExtra();
      }),
      _gridTile('الغرفة المتقدمة', Icons.castle_rounded, const Color(0xFFF3E8FF), later),
      _gridTile('العائلة', Icons.shield_rounded, const Color(0xFFCCFBF1), later),
    ];
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 14,
      crossAxisSpacing: 8,
      childAspectRatio: 0.72,
      children: tiles,
    );
  }

  void _openFollows(bool followers) => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => FollowsScreen(userId: widget.userId, followers: followers)));

  Future<void> _share(Map<String, dynamic> p) => Share.share(
      'تعال تابعني على «نستأنس» 🎮\n${p['name']} — @${p['username']} (ID ${p['num']})');

  void _menu() {
    final p = _p!;
    Widget item(IconData i, String t, VoidCallback f) => ListTile(
          leading: Icon(i),
          title: Text(t),
          onTap: () {
            Navigator.pop(context);
            f();
          },
        );
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_isMe) ...[
              item(Icons.edit_rounded, 'تعديل الملف الشخصي', _edit),
              item(Icons.image_rounded, 'تغيير صورة الغلاف', _cover),
              item(Icons.flag_rounded, 'لوحة التحديات',
                  () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => ChallengesScreen(profile: p)))),
              item(Icons.settings_rounded, 'الإعدادات', () async {
                await Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
                _load();
              }),
              if (_viewerAdmin)
                item(Icons.admin_panel_settings_rounded, 'لوحة المدير',
                    () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => const AdminScreen()))),
            ] else ...[
              item(Icons.favorite_rounded, 'طلب كابلز', () async {
                try {
                  await supa.rpc('couple_request', params: {'p_peer': p['id']});
                  if (mounted) toast(context, 'تم إرسال الطلب');
                } catch (e) {
                  final m = e.toString();
                  if (!mounted) return;
                  toast(
                      context,
                      m.contains('you already have a couple')
                          ? 'أنت مرتبط بالفعل'
                          : m.contains('peer already has a couple')
                              ? 'هذا الشخص مرتبط بالفعل'
                              : m.contains('request exists')
                                  ? 'يوجد طلب سابق بينكما'
                                  : friendlyError(e));
                }
              }),
              item(Icons.sports_esports_rounded, 'تحدّي / مشاهدة فيلم',
                  () => showFriendActions(context, peerId: p['id'] as String, peerName: p['name'] as String)),
            ],
            item(Icons.ios_share_rounded, 'مشاركة الملف', () => _share(p)),
            if (_viewerAdmin && !_isMe) ...[
              item(Icons.verified_rounded,
                  p['verified'] == true ? 'إلغاء التوثيق' : 'توثيق الحساب', _toggleVerified),
              item(Icons.diamond_rounded, 'منح VIP (اختيار المستوى)', _giveVip),
              item(Icons.block_rounded, 'إنهاء VIP', () => _vip(0)),
              item(Icons.trending_up_rounded, 'تعيين المستوى', _setLevel),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _bbItem(IconData icon, List<Color> colors, String label, VoidCallback onTap, {bool big = false}) {
    final s = big ? 52.0 : 40.0;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: s,
            height: s,
            decoration: BoxDecoration(
              shape: big ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: big ? null : BorderRadius.circular(12),
              gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: Icon(icon, color: Colors.white, size: big ? 30 : 24),
          ),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(fontSize: 13, color: _ink2, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  Widget _bottomBar(Map<String, dynamic> p) {
    final f = p['is_following'] == true;
    Widget small(IconData i, String t, VoidCallback onTap) => GestureDetector(
          onTap: onTap,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: _soft,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _line),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(i, size: 20, color: _ink),
              const SizedBox(width: 6),
              Text(t, style: const TextStyle(fontSize: 14, color: _ink, fontWeight: FontWeight.w700)),
            ]),
          ),
        );
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _line)),
      ),
      child: Row(children: [
        Expanded(
          child: GestureDetector(
            onTap: _toggleFollow,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: f ? null : brandGradient,
                color: f ? _soft : null,
                borderRadius: BorderRadius.circular(24),
                border: f ? Border.all(color: _line) : null,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(f ? Icons.check_rounded : Icons.add_rounded, size: 20, color: f ? _ink : Colors.white),
                const SizedBox(width: 6),
                Text(f ? 'تتابعه' : 'متابعة',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: f ? _ink : Colors.white)),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 10),
        small(Icons.chat_bubble_outline_rounded, 'دردشة',
            () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      peerId: p['id'] as String,
                      peerName: p['name'] as String,
                      peerAvatar: p['avatar_url'] as String?,
                    ),
                  ),
                )),
        const SizedBox(width: 10),
        small(Icons.sports_esports_outlined, 'تحدّي',
            () => showFriendActions(context, peerId: p['id'] as String, peerName: p['name'] as String)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.white,
        bottomNavigationBar: (!_loading && p != null && !_isMe) ? _bottomBar(p) : null,
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: C.pink))
            : p == null
                ? const Center(child: Text('المستخدم غير موجود', style: TextStyle(color: _ink)))
                : RefreshIndicator(
                    onRefresh: () async {
                      await _load();
                      await _loadExtra();
                    },
                    child: ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        _header(p),
                        Container(
                          color: Colors.white,
                          padding: EdgeInsets.fromLTRB(16, 0, 16, widget.embedded ? 120 : 30),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            _statsRow(p),
                            if (_isMe) ...[
                              const SizedBox(height: 10),
                              _summaryCards(p),
                              const SizedBox(height: 12),
                              _inviteCard(),
                            ],
                            const SizedBox(height: 14),
                            if (_isMe) ...[
                              _featureGrid(p),
                              const SizedBox(height: 14),
                              _walletCard(),
                              _giftsCard(),
                              const SizedBox(height: 10),
                            ],
                            _infoSection(p),
                          ]),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }
}
