import 'safety.dart';
import '../flavor.dart';
import '../widgets/net_image.dart';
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
import 'leaderboard_screen.dart';
import 'badges_screen.dart';
import 'family_screen.dart';
import 'invite_reward_screen.dart';
import '../widgets/levels_card.dart';
import 'vip_unban_screen.dart';
import '../vip.dart';
import '../audio.dart';
import 'vip_tools.dart';
import 'family_affairs.dart';
import '../widgets/family_badges.dart';
import '../widgets/vip_name_badge.dart';
import 'store_screen.dart';
import '../honor.dart';
import '../widgets/gem_art.dart';
import '../widgets/coin_icon.dart';
import 'forum_tab.dart' show showForumCompose;
import 'friends_tab.dart';
import 'rooms_tab.dart' show openRoom;
import '../super_admin.dart';
import '../gift_stage.dart';
import 'package:audioplayers/audioplayers.dart';
import '../widgets/gem_icon.dart';

part 'profile_ui.dart';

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
  ({int gems, bool adsFree, int rubyPts, int gold})? _wallet;
  bool _converting = false;
  List<Map<String, dynamic>> _gifts = [];
  int _vipLevel = 0;
  String? _animUrl, _musicUrl, _musicTitle, _frameUrl, _selFrame;
  List<String> _titles = [];
  int _honor = 0;
  int _tab2 = 1; // 0 منشورات، 1 الملف، 2 الشرف، 3 العلاقة، 4 أدواتي (لي فقط)
  String _friend = 'none';
  Map<String, dynamic>? _liveRoom;
  bool _relBusy = false;
  List<Map<String, dynamic>> _userPosts = [];
  List<Map<String, dynamic>> _myFriends = [];

  void _r(VoidCallback f) {
    if (mounted) setState(f);
  }
  AudioPlayer? _mp;
  bool _musicOn = true, _musicStarted = false;

  Future<void> _maybePlayMusic(int lvl) async {
    if (_musicStarted || widget.embedded || _musicUrl == null || lvl < 2) return;
    _musicStarted = true;
    try {
      await Music.stop();
      final pl = _mp ??= AudioPlayer();
      await pl.setReleaseMode(ReleaseMode.loop);
      await pl.setVolume(0.7);
      await pl.play(UrlSource(_musicUrl!));
    } catch (_) {}
  }

  Future<void> _toggleMusic() async {
    setState(() => _musicOn = !_musicOn);
    try {
      if (_musicOn) {
        await _mp?.resume();
      } else {
        await _mp?.pause();
      }
    } catch (_) {}
  }
  Map<String, dynamic>? _couple;

  Future<void> _loadGifts() async {
    try {
      final r = await supa.rpc('user_gifts', params: {'p_id': widget.userId}) as List;
      if (mounted) setState(() => _gifts = List<Map<String, dynamic>>.from(r));
    } catch (_) {}
  }

  Widget _giftsCard() {
    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 26, 12, 14),
      decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF1E6F9F), Color(0xFF22B3C9)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(16)),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          top: -38,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
              decoration: BoxDecoration(color: const Color(0xFFA78BFA), borderRadius: BorderRadius.circular(12)),
              child: const Text('جدار الهدايا', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ),
        ),
        if (_gifts.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('لا توجد هدايا مستلمة بعد', style: TextStyle(color: Colors.white70, fontSize: 13))),
          )
        else
          Wrap(spacing: 14, runSpacing: 10, children: [
            for (final g in _gifts)
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text((g['emoji'] as String?) ?? '🎁', style: const TextStyle(fontSize: 28)),
                Text('${g['name']} ×${g['qty']}', style: const TextStyle(fontSize: 11, color: Colors.white)),
              ]),
          ]),
      ]),
    );
  }
  int _tab = 1; // 0 المنشورات، 1 الملف الشخصي، 2 الشرف، 3 العلاقة
  Map<String, dynamic> _extra = {}; // photos / tags / birthday (من v12)
  DateTime? _created;

  bool get _isMe => widget.userId == myId;
  bool _isAgent = false;
  bool _idOfferChecked = false;

  Future<void> _loadWallet() async {
    if (!_isMe) return;
    try {
      final w = await fetchWallet();
      if (mounted) setState(() => _wallet = w);
      _walletTick.value++;
    } catch (_) {}
  }

  Future<void> _convert(int n) async {
    if (_converting) return;
    setState(() => _converting = true);
    _walletTick.value++;
    try {
      final g = await supa.rpc('convert_rubies', params: {'p_count': n}) as int;
      if (mounted) toast(context, 'تم تحويل الياقوت إلى $g 💎');
      await _loadWallet();
    } catch (e) {
      if (mounted) toast(context, e.toString().contains('no rubies') ? 'لا توجد ياقوتات كافية' : friendlyError(e));
    } finally {
      if (mounted) setState(() => _converting = false);
      _walletTick.value++;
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
              onTap: kPlay ? null : () async {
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
  void dispose() {
    _mp?.dispose();
    _walletTick.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    Blocks.ensure();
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
    _loadRel();
    fetchHonor(widget.userId).then((v) {
      if (mounted) setState(() => _honor = v);
    });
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
      try {
        final v = await supa.from('profiles').select('vip_level').eq('id', widget.userId).single();
        _vipLevel = (v['vip_level'] as num?)?.toInt() ?? 0;
      } catch (_) {}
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

  Future<void> _ban(String kind) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(kind == 'global' ? 'باند عام' : 'حظر عادي'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'السبب (اختياري)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('حظر')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('admin_ban', params: {'p_id': _p!['id'], 'p_kind': kind, 'p_reason': c.text.trim()});
      if (mounted) toast(context, 'تم الحظر');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _unban() async {
    try {
      await supa.rpc('admin_unban', params: {'p_id': _p!['id']});
      if (mounted) toast(context, 'تم فك الحظر');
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

  Future<void> _loadExtra() async {
    if (_isMe) {
      try {
        final ag = await supa.rpc('is_agent') == true;
        if (mounted && ag != _isAgent) setState(() => _isAgent = ag);
      } catch (_) {}
      if (mounted && !_idOfferChecked) {
        _idOfferChecked = true;
        maybeShowVipIdOffer(context);
      }
    }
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
      final v = await supa
          .from('profiles')
          .select('vip_level, anim_url, music_url, music_title, frame_url, sel_frame')
          .eq('id', widget.userId)
          .single();
      _vipLevel = (v['vip_level'] as num?)?.toInt() ?? 0;
      _animUrl = v['anim_url'] as String?;
      _musicUrl = v['music_url'] as String?;
      _musicTitle = v['music_title'] as String?;
      _frameUrl = v['frame_url'] as String?;
      _selFrame = v['sel_frame'] as String?;
    } catch (_) {} // قبل تشغيل v23
    try {
      final t = await supa.from('user_titles').select('code').eq('user_id', widget.userId);
      _titles = List<Map<String, dynamic>>.from(t).map((e) => '${e['code']}').toList();
    } catch (_) {}
    _couple = await fetchActiveCouple(widget.userId);
    if (_isMe) await _syncRegion();
    if (mounted) setState(() {});
  }

  // المنطقة تُقرأ تلقائياً من إعدادات الهاتف ولا يعدّلها المستخدم
  Future<void> _syncRegion() async {
    try {
      const names = {
        'IQ': 'العراق', 'SA': 'السعودية', 'KW': 'الكويت', 'AE': 'الإمارات', 'QA': 'قطر', 'BH': 'البحرين',
        'OM': 'عُمان', 'JO': 'الأردن', 'SY': 'سوريا', 'LB': 'لبنان', 'PS': 'فلسطين', 'EG': 'مصر',
        'LY': 'ليبيا', 'TN': 'تونس', 'DZ': 'الجزائر', 'MA': 'المغرب', 'SD': 'السودان', 'YE': 'اليمن',
        'TR': 'تركيا', 'IR': 'إيران', 'US': 'أمريكا', 'GB': 'بريطانيا', 'DE': 'ألمانيا', 'SE': 'السويد',
      };
      final cc = (WidgetsBinding.instance.platformDispatcher.locale.countryCode ?? '').toUpperCase();
      if (cc.length != 2) return;
      final flag = String.fromCharCodes(cc.codeUnits.map((c) => 0x1F1E6 + c - 65));
      final txt = '$flag ${names[cc] ?? cc}';
      if ((_p?['region'] ?? '') == txt) return;
      await supa.from('profiles').update({'region': txt}).eq('id', widget.userId);
      _p?['region'] = txt;
    } catch (_) {}
  }


  Widget _defaultCover() => Image.asset('assets/theme/banner_winter_profile.jpg', fit: BoxFit.cover);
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

  List<String> _plist(String k) => ((_extra[k] ?? const []) as List).map((e) => '$e').toList();

  Widget _topBtn(IconData i, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.black26,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white30),
          ),
          child: Icon(i, size: 20, color: Colors.white),
        ),
      );

  Widget _bannerStat(String label, Object v, {VoidCallback? onTap}) => Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$v',
                style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 4, color: Colors.black54)])),
            Text(label,
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    shadows: [Shadow(blurRadius: 4, color: Colors.black54)])),
          ]),
        ),
      );

  bool _hasFrame(int lvl) =>
      (_frameUrl ?? '').isNotEmpty || (_selFrame != 'none' && (_selFrame != null || lvl > 0 || honorOf(_honor).ranked));

  Widget _adminChip(int lvl) {
    final fancy = lvl >= 5;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: fancy
                ? const [Color(0xFFFFE082), Color(0xFFF5B82E), Color(0xFFFFD54F)]
                : const [Color(0xFF7DD3FC), Color(0xFF38BDF8)]),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white, width: 1),
        boxShadow: fancy ? const [BoxShadow(color: Color(0x88F5B82E), blurRadius: 6)] : null,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(fancy ? Icons.stars_rounded : Icons.shield_rounded, size: 12, color: Colors.white),
        const SizedBox(width: 3),
        const Text('إداري', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11)),
      ]),
    );
  }

  Widget _header(Map<String, dynamic> p) {
    final top = MediaQuery.paddingOf(context).top;
    final cover = (p['cover_url'] ?? '') as String;
    final av = (p['avatar_url'] ?? '') as String;
    final img = cover.isNotEmpty ? cover : av;
    final g = (p['gender'] ?? '').toString();
    final female = g.contains('أنثى') || g.toLowerCase().contains('female');
    final male = g.contains('ذكر') || g.toLowerCase() == 'male';
    final age = p['age'];
    final lvl = activeVipLevel(p, _vipLevel);
    _maybePlayMusic(lvl);
    final name = p['name'] as String;
    return SizedBox(
      height: top + 268 + ((_titles.isNotEmpty || SuperAdmins.has(widget.userId)) ? 46 : 0) + (_hasFrame(lvl) ? 16 : 0),
      child: Stack(fit: StackFit.expand, children: [
        if (img.isNotEmpty)
          NetImage(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _defaultCover())
        else
          _defaultCover(),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x59000000), Color(0x00000000), Color(0x40000000), Color(0xB3000000)],
              stops: [0, 0.3, 0.55, 1],
            ),
          ),
        ),
        // كل العناصر في عمود واحد فلا يتداخل شيء مع سهم الرجوع
        Padding(
          padding: EdgeInsets.fromLTRB(16, top + 8, 16, 30),
          child: Column(children: [
            Row(children: [
              if (!widget.embedded) _topBtn(Icons.chevron_right_rounded, () => Navigator.pop(context)),
              const Spacer(),
              if (_musicStarted && !widget.embedded) ...[
                _topBtn(_musicOn ? Icons.music_note_rounded : Icons.music_off_rounded, _toggleMusic),
                const SizedBox(width: 8),
              ],
              if (_isMe) ...[
                _topBtn(Icons.edit_rounded, _edit),
                const SizedBox(width: 8),
              ],
              _topBtn(Icons.more_horiz_rounded, _menu),
            ]),
            const Spacer(),
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              SizedBox(
                width: 132,
                height: 122,
                child: Center(
                  // صورة دائرية نظيفة لكل المستخدمين — الـ VIP يظهر كشارة بجانب الاسم
                  child: FramedAvatar(
                    size: 98,
                    userId: widget.userId,
                    frameUrl: _frameUrl,
                    selFrame: _selFrame,
                    vipLevel: lvl,
                    honorPts: _honor,
                    child: Container(
                    width: 98,
                    height: 98,
                    decoration: const BoxDecoration(shape: BoxShape.circle),
                    child: ClipOval(
                      child: (lvl > 0 && (_animUrl ?? '').isNotEmpty)
                          ? NetImage(_animUrl!,
                              fit: BoxFit.cover,
                              width: 98,
                              height: 98,
                              errorBuilder: (_, __, ___) => _avatarFallback(name))
                          : av.isEmpty
                          ? _avatarFallback(name)
                          : NetImage(av,
                              fit: BoxFit.cover,
                              width: 98,
                              height: 98,
                              errorBuilder: (_, __, ___) => _avatarFallback(name)),
                    ),
                  ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: VipName(name,
                            level: lvl,
                            maxLines: 1,
                            softWrap: false,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                shadows: [Shadow(blurRadius: 6, color: Colors.black54)])),
                      ),
                    ),
                    if (lvl > 0) ...[
                      const SizedBox(width: 6),
                      VipBadge(level: lvl, height: 26, tappable: true),
                    ],
                    if (lvl >= 2) ...[
                      const SizedBox(width: 5),
                      _adminChip(lvl),
                    ],
                    if (p['verified'] == true) ...[
                      const SizedBox(width: 5),
                      const Icon(Icons.verified_rounded, color: Color(0xFF4DA3FF), size: 20),
                    ],
                    if (age != null || male || female) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                        decoration: BoxDecoration(
                            color: const Color(0xFFE3F1FF), borderRadius: BorderRadius.circular(12)),
                        child: Text('${age ?? ''} ${female ? '♀' : (male ? '♂' : '')}'.trim(),
                            style: TextStyle(
                                color: female ? const Color(0xFFE0407F) : const Color(0xFF3B9BFF),
                                fontWeight: FontWeight.w800,
                                fontSize: 12)),
                      ),
                    ],
                  ]),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: '${p['num']}'));
                      toast(context, 'تم نسخ الرقم');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('ID: ${p['num']}',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                        const SizedBox(width: 6),
                        const Icon(Icons.copy_rounded, size: 13, color: Colors.white70),
                      ]),
                    ),
                  ),
                ]),
              ),
            ]),
            const SizedBox(height: 4),
            GestureDetector(
              onTap: () => showHonorSheet(context, _honor),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('مستوى الشرف: ${honorOf(_honor).name}',
                    style: const TextStyle(
                        color: Color(0xFFFDE68A), fontSize: 12, fontWeight: FontWeight.w800, shadows: [Shadow(blurRadius: 5, color: Colors.black87)])),
              ),
            ),
            if (_titles.isNotEmpty || SuperAdmins.has(widget.userId)) ...[
              const SizedBox(height: 6),
              Align(alignment: AlignmentDirectional.centerStart, child: TitlesRow(codes: _titles, height: 36, superAdmin: SuperAdmins.has(widget.userId))),
            ],
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.only(top: 8),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: Colors.white24))),
              child: Row(children: [
                _bannerStat('الزوار', p['visits'] ?? 0,
                    onTap: _isMe
                        ? () => Navigator.push(
                            context, MaterialPageRoute(builder: (_) => const VisitorsScreen()))
                        : null),
                _bannerStat('المتابعون', p['followers'] ?? 0, onTap: () => _openFollows(true)),
                _bannerStat('يتابع', p['following'] ?? 0, onTap: () => _openFollows(false)),
              ]),
            ),
          ]),
        ),
        // حافة بيضاء مدورة تتداخل مع الغلاف
        Positioned(
          left: 0,
          right: 0,
          bottom: -1,
          child: Container(
            height: 22,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _coupleCard() {
    final c = _couple;
    if (c == null) return const SizedBox.shrink();
    final d = (c['days'] as int?) ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: c['partner_id'] as String))),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFFFF1F5), Color(0xFFFFFBEB)]),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFF5D0D8)),
          ),
          child: Row(children: [
            const Icon(Icons.favorite_rounded, size: 16, color: Color(0xFFFF5C8A)),
            const SizedBox(width: 8),
            Expanded(
              child: Text('مرتبط مع ${c['partner_name']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _ink)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: const Color(0xFFFFE4EC), borderRadius: BorderRadius.circular(14)),
              child: Text(d == 0 ? 'اليوم' : '$d يوم',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFFDB3E73))),
            ),
          ]),
        ),
      ),
    );
  }

  final _walletTick = ValueNotifier<int>(0);

  void _chargeSheet() {
    _loadWallet();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sc) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: ValueListenableBuilder<int>(
              valueListenable: _walletTick,
              builder: (_, __, ___) => Column(mainAxisSize: MainAxisSize.min, children: [
                if (!kPlay) SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: C.pink, padding: const EdgeInsets.symmetric(vertical: 12)),
                    icon: const Icon(Icons.add_circle_rounded, size: 20),
                    label: const Text('شحن الجواهر', style: TextStyle(fontWeight: FontWeight.w800)),
                    onPressed: () async {
                      Navigator.pop(sc);
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopScreen()));
                      _loadWallet();
                    },
                  ),
                ),
                const SizedBox(height: 12),
                _walletCard(),
              ]),
            ),
          ),
        ),
      ),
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
            child: InteractiveViewer(child: Center(child: NetImage(url))),
          ),
        ),
      );

  Widget _infoSection(Map<String, dynamic> p, {bool showPhotos = true, bool showAbout = true}) {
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
      if (_created != null) ('العمر في Hi Arabs', _since(_created!)),
      if (((p['bio'] ?? '') as String).isNotEmpty) ('السيرة الذاتية', p['bio'] as String),
      if (((p['interests'] ?? '') as String).isNotEmpty) ('الاهتمامات', p['interests'] as String),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (photos.isNotEmpty && showPhotos) ...[
        if (showAbout) _sec('المنشورات'),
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
                  child: NetImage(u, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: _line)),
                ),
              ),
          ],
        ),
      ],
      if (showAbout) ...[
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

  Widget _skeleton() {
    Widget b(double w, double h, {double r = 12}) => Container(width: w, height: h, decoration: BoxDecoration(color: const Color(0xFFE9ECF5), borderRadius: BorderRadius.circular(r)));
    return Column(children: [
      Container(height: 220, color: const Color(0xFFE2E6F3)),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [b(120, 18), const SizedBox(width: 10), b(60, 18)]),
      const SizedBox(height: 14),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [b(70, 28, r: 14), const SizedBox(width: 8), b(70, 28, r: 14), const SizedBox(width: 8), b(70, 28, r: 14)]),
      const SizedBox(height: 22),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: b(double.infinity, 90, r: 18)),
      const SizedBox(height: 12),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: b(double.infinity, 90, r: 18)),
    ]);
  }

  Widget _summaryCard(String asset, String label, Widget icon, Widget value, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: AspectRatio(
            aspectRatio: 481 / 112,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset(asset, fit: BoxFit.fill),
              Positioned(
                right: 16,
                top: 0,
                bottom: 0,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: _ink)),
                  const SizedBox(height: 2),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    icon,
                    const SizedBox(width: 4),
                    value,
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      );

  Widget _summaryCards(Map<String, dynamic> p) {
    final w = _wallet;
    final rubies = (w?.rubyPts ?? 0) ~/ rubyPtsPer;
    return Row(children: [
      _summaryCard(
        'assets/icons/card_acc.png',
        'الحساب',
        Image.asset('assets/icons/gem_p.png', width: 20, height: 20),
        Text('${w?.gems ?? 0}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: _ink)),
        _chargeSheet,
      ),
      const SizedBox(width: 10),
      _summaryCard(
        'assets/icons/card_ach.png',
        'الياقوت',
        Image.asset('assets/icons/ruby.png', width: 20, height: 20),
        Text('$rubies', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: _ink)),
        () => showModalBottomSheet(
          context: context,
          backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          builder: (_) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ValueListenableBuilder<int>(
                valueListenable: _walletTick,
                builder: (_, __, ___) => Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('تحويل الياقوت إلى جواهر', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: _ink)),
                  const SizedBox(height: 12),
                  _walletCard(),
                ]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _inviteCard() => _lcard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          const Icon(Icons.card_giftcard_rounded, color: C.pink, size: 22),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('ادعُ أصدقاءك إلى Hi Arabs', style: TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 13)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: C.pink,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 12)),
            onPressed: () => _share(_p!),
            child: const Text('+ دعوة صديق'),
          ),
        ]),
      );

  static const _tileMap = <String, List<Color>>{
    'VIP': [Color(0xFFFFE07A), Color(0xFFF59E0B)],
    'الإطارات': [Color(0xFF58E6B8), Color(0xFF0E9F76)],
    'التصنيف': [Color(0xFFA78BFF), Color(0xFF5B30D6)],
    'متجر': [Color(0xFFFFAA66), Color(0xFFEE5A12)],
    'متجر الشحن': [Color(0xFFFF92BE), Color(0xFFDE2F85)],
    'كابلز': [Color(0xFFFF8AA3), Color(0xFFD91E55)],
    'مركز الشارات': [Color(0xFFFFB866), Color(0xFFE8590C)],
    'مستوى الشرف': [Color(0xFF7E8CFF), Color(0xFF3340C4)],
    'ID مميز': [Color(0xFF62C8FF), Color(0xFF1673DC)],
    'ملفي المميز': [Color(0xFFFFDB70), Color(0xFFF0A020)],
    'فك الحظر': [Color(0xFFA9B2D4), Color(0xFF5A6590)],
    'مظهري': [Color(0xFFD08FFF), Color(0xFF8A33D6)],
    'الغرفة المتقدمة': [Color(0xFFB58CFF), Color(0xFF6D35D0)],
    'مكافأة الدعوة': [Color(0xFFFF9ACB), Color(0xFFE0409A)],
    'العائلة': [Color(0xFF4FE0C0), Color(0xFF0E9A86)],
  };

  Widget _gridTile(String label, IconData icon, Color bg, VoidCallback onTap, {String? asset, bool soon = false}) {
    final g = _tileMap[label] ?? const [Color(0xFF9AA3C7), Color(0xFF5E678F)];
    return GestureDetector(
      key: soon ? const ValueKey('soon') : null,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Opacity(
        opacity: soon ? 0.5 : 1,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: g, begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(17),
              boxShadow: [BoxShadow(color: g.last.withValues(alpha: 0.55), blurRadius: 14, offset: const Offset(0, 8), spreadRadius: -4)],
            ),
            child: Stack(alignment: Alignment.center, children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 22,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: 0.38), Colors.white.withValues(alpha: 0)]),
                  ),
                ),
              ),
              Icon(icon, size: 24, color: Colors.white, shadows: const [Shadow(color: Color(0x40000000), blurRadius: 2, offset: Offset(0, 1))]),
            ]),
          ),
          const SizedBox(height: 6),
          Text(label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF33406E))),
        ]),
      ),
    );
  }

  Widget _featureGrid(Map<String, dynamic> p) {
    const soon = 'قريباً';
    void later() => toast(context, soon);
    final tiles = <Widget>[
      _gridTile('VIP', Icons.diamond_rounded, const Color(0xFFFEF3C7), () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const VipScreen()));
        await _load();
        await _loadExtra();
      }, asset: 'assets/icons/me_vip.png'),
      if (activeVipLevel(p, _vipLevel) > 0)
        _gridTile('فك الحظر', Icons.lock_open_rounded, const Color(0xFFE0F2FE),
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VipUnbanScreen()))),
      _gridTile('النبيل', Icons.workspace_premium_rounded, const Color(0xFFFFEDD5), later, asset: 'assets/icons/me_noble.png', soon: true),
      _gridTile('التصنيف', Icons.leaderboard_rounded, const Color(0xFFFEF3C7), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaderboardScreen()))),
      _gridTile('مركز الشارات', Icons.military_tech_rounded, const Color(0xFFFFEDD5), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BadgesScreen()))),
      _gridTile('مستوى الشرف', Icons.military_tech_rounded, const Color(0xFFEDE9FE), () => showHonorSheet(context, _honor), asset: 'assets/icons/me_honor.png'),
      _gridTile('متجر', Icons.storefront_rounded, const Color(0xFFE0F2FE), () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen()));
        await _loadExtra();
      }, asset: 'assets/icons/me_shop.png'),
      if (!kPlay) _gridTile('متجر الشحن', Icons.add_card_rounded, const Color(0xFFDCFCE7),
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChargeStoreScreen()))),
      if (_isMe)
        _gridTile('مظهري', Icons.palette_rounded, const Color(0xFFEDE9FE), () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const LookScreen()));
          await _loadExtra();
        }, asset: 'assets/icons/me_look.png'),
      _gridTile('كابلز', Icons.favorite_rounded, const Color(0xFFFCE7F3), () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const CoupleScreen()));
        await _loadExtra();
      }, asset: 'assets/icons/me_couple.png'),
      if (!kPlay && _isMe && _isAgent)
        _gridTile('لوحة الوكيل', Icons.bolt_rounded, const Color(0xFFDCFCE7), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AgentPanelScreen()))),
      _gridTile('مكافأة الدعوة', Icons.card_giftcard_rounded, const Color(0xFFFCE7F3), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InviteRewardScreen())), asset: 'assets/icons/me_invite.png'),
      _gridTile('المسلم', Icons.mosque_rounded, const Color(0xFFCCFBF1), later, asset: 'assets/icons/me_muslim.png', soon: true),
      _gridTile('مهمة الصداقة', Icons.people_rounded, const Color(0xFFEDE9FE), later, asset: 'assets/icons/me_friend.png', soon: true),
      _gridTile('هديتي', Icons.redeem_rounded, const Color(0xFFEDE9FE), later, asset: 'assets/icons/me_gift.png', soon: true),
      _gridTile('جوائز المهمة', Icons.task_alt_rounded, const Color(0xFFEDE9FE), later, asset: 'assets/icons/me_tasks.png', soon: true),
      _gridTile('العائلة', Icons.shield_rounded, const Color(0xFFCCFBF1), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilyScreen())), asset: 'assets/icons/me_family.png'),
    ];
    Widget grid(List<Widget> c) => GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4, mainAxisSpacing: 12, crossAxisSpacing: 6, mainAxisExtent: 82),
          children: c,
        );
    final soonT = tiles.where((w) => w.key == const ValueKey('soon')).toList();
    final nowT = tiles.where((w) => w.key != const ValueKey('soon')).toList();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      grid(nowT),
      if (soonT.isNotEmpty) ...[
        const Divider(height: 18, indent: 12, endIndent: 12),
        const Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(padding: EdgeInsets.fromLTRB(14, 0, 14, 8), child: Text('قريباً', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF7A82A6)))),
        ),
        grid(soonT),
      ],
    ]);  }

  void _openFollows(bool followers) => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => FollowsScreen(userId: widget.userId, followers: followers)));

  Future<void> _share(Map<String, dynamic> p) => Share.share(
      'تعال تابعني على «Hi Arabs» 🎮\n${p['name']} — @${p['username']} (ID ${p['num']})');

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
            if (!_isMe) ...[
              item(Icons.flag_rounded, 'إبلاغ', () => showReportDialog(context, widget.userId, '${p['name']}', where: 'الملف الشخصي')),
              item(Icons.do_not_disturb_on_rounded, Blocks.has(widget.userId) ? 'إلغاء الحظر' : 'حظر', () async {
                final on = !Blocks.has(widget.userId);
                try {
                  await Blocks.set(widget.userId, on);
                  if (mounted) toast(context, on ? 'تم الحظر' : 'أُلغي الحظر');
                } catch (e) {
                  if (mounted) toast(context, friendlyError(e));
                }
              }),
            ],
            if (_viewerAdmin && !_isMe) ...[
              item(Icons.verified_rounded,
                  p['verified'] == true ? 'إلغاء التوثيق' : 'توثيق الحساب', _toggleVerified),
              item(Icons.diamond_rounded, 'منح VIP (اختيار المستوى)', _giveVip),
              item(Icons.block_rounded, 'إنهاء VIP', () => _vip(0)),
              item(Icons.trending_up_rounded, 'تعيين المستوى', _setLevel),
              item(Icons.gpp_bad_rounded, 'حظر الحساب (عادي)', () => _ban('normal')),
              item(Icons.gavel_rounded, 'باند عام', () => _ban('global')),
              item(Icons.lock_open_rounded, 'فك الحظر', _unban),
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
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        bottomNavigationBar: (!_loading && p != null && !_isMe) ? _bar2(p) : null,
        body: _loading
            ? _skeleton()
            : p == null
                ? const Center(child: Text('المستخدم غير موجود', style: TextStyle(color: _ink)))
                : RefreshIndicator(
                    onRefresh: () async {
                      await _load();
                      await _loadExtra();
                    },
                    child: (widget.embedded && _isMe)
                        ? LayoutBuilder(builder: (_, c) => SingleChildScrollView(physics: const AlwaysScrollableScrollPhysics(), child: SizedBox(height: c.maxHeight, child: _meView(p))))
                        : ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        _head2(p),
                        _tabsBar(),
                        Container(
                          color: Colors.white,
                          padding: EdgeInsets.fromLTRB(16, 4, 16, widget.embedded ? 120 : 30),
                          child: _tabBody(p),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }
}
