import '../widgets/net_image.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../ads.dart';
import '../main.dart';
import 'rewards_screen.dart';
import '../shop_screen.dart';
import '../theme.dart';
import 'vip_tools.dart' show kStdAvatar;
import '../play_gate.dart';
import 'farm_screen.dart';
import 'guess_lobby_screen.dart';
import 'tutorial_screen.dart';
import 'guess_match_screen.dart';

class _GameDef {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;
  final List<String> tags;
  final bool ready;
  final String? cover;
  final String? music;
  const _GameDef(this.id, this.title, this.subtitle, this.icon, this.colors, this.tags,
      {this.ready = false, this.cover, this.music});
}

const _games = [
  _GameDef(
    'guess',
    'خمّن الشخصية',
    'اعرف شخصيتك بأسئلة نعم/لا',
    Icons.face_retouching_natural_rounded,
    [Color(0xFFE8326F), Color(0xFFFF4D8D)],
    ['لاعبان', 'صوت'],
    ready: true,
  ),
  _GameDef(
    'farm',
    'المزرعة',
    'عجلة الأكل: راهن بجواهرك واربح',
    Icons.agriculture_rounded,
    [Color(0xFF16A34A), Color(0xFFFACC15)],
    ['جماعية', 'جواهر'],
    ready: true,
  ),
  _GameDef(
    'xo',
    'إكس أو',
    'تحدَّ صديقك',
    Icons.grid_3x3_rounded,
    [Color(0xFF2563EB), Color(0xFF3B82F6)],
    ['لاعبان'],
  ),
  _GameDef(
    'rps',
    'حجرة ورقة مقص',
    'من الأسرع بديهة؟',
    Icons.back_hand_rounded,
    [Color(0xFFF97316), Color(0xFFFACC15)],
    ['لاعبان'],
  ),
];

class GamesTab extends StatefulWidget {
  final bool active;
  const GamesTab({super.key, required this.active});

  @override
  State<GamesTab> createState() => _GamesTabState();
}

class _GamesTabState extends State<GamesTab> {
  List<Map<String, dynamic>> _invites = [];
  List<_GameDef> _list = List.of(_games);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadGames();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (widget.active) _loadInvites();
    });
  }

  @override
  void didUpdateWidget(covariant GamesTab old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      _loadInvites();
      _loadGames();
    }
  }

  Future<void> _loadGames() async {
    try {
      final r = await supa.from('games').select().order('sort');
      final rows = List<Map<String, dynamic>>.from(r);
      final out = <_GameDef>[];
      for (final row in rows) {
        final base = _games.firstWhere((g) => g.id == row['id'], orElse: () => _games.first);
        out.add(_GameDef(
          row['id'] as String,
          row['title'] as String,
          row['subtitle'] as String,
          base.icon,
          base.colors,
          base.tags,
          ready: row['ready'] == true,
          cover: row['cover_url'] as String?,
          music: row['music_url'] as String?,
        ));
      }
      if (mounted && out.isNotEmpty) setState(() => _list = out);
    } catch (_) {}
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadInvites() async {
    try {
      final r = await supa.rpc('my_invites');
      if (mounted) setState(() => _invites = List<Map<String, dynamic>>.from(r as List));
    } catch (_) {}
  }

  Future<void> _accept(Map<String, dynamic> inv) async {
    if (!await ensureCanPlay(context)) return;
    try {
      final mid = await supa.rpc('accept_invite', params: {'p_id': inv['id']});
      if (!mounted) return;
      setState(() => _invites.remove(inv));
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => GuessMatchScreen(matchId: mid as String)),
      );
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
        _loadInvites();
      }
    }
  }

  Future<void> _decline(Map<String, dynamic> inv) async {
    setState(() => _invites.remove(inv));
    try {
      await supa.rpc('decline_invite', params: {'p_id': inv['id']});
    } catch (_) {}
  }

  void _open(_GameDef g) {
    if (!g.ready) {
      toast(context, 'قريباً... ${g.title}');
      return;
    }
    if (g.id == 'farm') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: const Text('المزرعة')), body: const FarmScreen())));
      return;
    }
    ensureCanPlay(context).then((ok) {
      if (!ok || !mounted) return;
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => GuessLobbyScreen(music: g.music)));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
        children: [
          // رأس التصميم: بنر الفرسان مع العنوان والأزرار فوقه
          SizedBox(
            height: 190,
            child: Stack(children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(28),
                    bottomRight: Radius.circular(28),
                  ),
                  child: Image.asset('assets/theme/banner_winter_profile.jpg', fit: BoxFit.cover),
                ),
              ),
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                left: 12,
                right: 12,
                child: Row(children: [
                  IconButton(
                    tooltip: 'طريقة اللعب',
                    icon: const Icon(Icons.help_outline_rounded, color: Colors.white),
                    onPressed: () => openTutorial(context),
                  ),
                  const Spacer(),
                  _RoundsChip(active: widget.active),
                ]),
              ),
              const Positioned(
                left: 0,
                right: 0,
                bottom: 18,
                child: Text(
                  'خمّن الشخصية',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    shadows: [Shadow(color: Color(0xCC4A150D), blurRadius: 8)],
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const AdsPromo(),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RewardsScreen())),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFFF4D8D)]),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(children: const [
                  Text('🎁', style: TextStyle(fontSize: 26)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text('مكافآت مجانية: هدية يومية + عجلة الحظ + مهام',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  ),
                  Icon(Icons.chevron_left_rounded, color: Colors.white),
                ]),
              ),
            ),
          ),
          const AdBanner(),
          for (final inv in _invites)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassCard(
                child: Row(children: [
                  Avatar(
                      name: inv['from_name'] as String,
                      url: inv['from_avatar'] as String?,
                      size: 54),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${inv['from_name']} يتحداك!',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text('خمّن الشخصية · ${inv['category_name']}',
                          style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12)),
                    ]),
                  ),
                  IconButton(
                    onPressed: () => _decline(inv),
                    icon: const Icon(Icons.close_rounded, color: Color(0xFFFF6B6B)),
                  ),
                  GradButton(label: 'قبول', dense: true, onPressed: () => _accept(inv)),
                ]),
              ),
            ),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: 0.78,
            children: [for (final g in _list) _GameCard(g: g, onTap: () => _open(g))],
          ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  final _GameDef g;
  final VoidCallback onTap;
  const _GameCard({required this.g, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(fit: StackFit.expand, children: [
          // الغلاف
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: g.colors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          if (g.id == 'guess')
            Image.asset('assets/game_covers/guess_game.jpg',
                fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox())
          else if (g.cover != null && g.cover!.isNotEmpty)
            NetImage(g.cover!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox())
          else ...[
          Positioned(
            top: -30,
            left: -30,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
          ),
          Positioned(
            bottom: 60,
            right: -40,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.10),
              ),
            ),
          ),
          Align(
            alignment: const Alignment(0, -0.35),
            child: Icon(g.icon, size: 86, color: Colors.white.withValues(alpha: 0.95)),
          ),
          ],
          // الشريط السفلي
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 22, 12, 12),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0x00000000), Color(0xCC000000)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(g.title,
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                Text(g.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, children: [
                  for (final t in g.tags)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 10)),
                    ),
                ]),
              ]),
            ),
          ),
          if (!g.ready)
            Container(
              color: Colors.transparent,
              alignment: Alignment.center,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: C.line),
                ),
                child: const Text('قريباً', style: TextStyle(color: C.ink, fontWeight: FontWeight.w800)),
              ),
            ),
        ]),
      ),
    );
  }
}


/// عدّاد الجولات المجانية المتبقية اليوم.
class _RoundsChip extends StatefulWidget {
  final bool active;
  const _RoundsChip({required this.active});

  @override
  State<_RoundsChip> createState() => _RoundsChipState();
}

class _RoundsChipState extends State<_RoundsChip> {
  String? _text;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _RoundsChip old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  Future<void> _load() async {
    try {
      final s = await playStatus();
      final unlimited = s['unlimited'] == true || s['pass_until'] != null;
      final t = unlimited ? 'لعب مفتوح ∞' : 'الجولات: ${s['left']}/${s['free_total']}';
      if (mounted) setState(() => _text = t);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_text == null) return const SizedBox.shrink();
    return Center(
      child: Container(
        margin: const EdgeInsetsDirectional.only(end: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: C.glass, borderRadius: BorderRadius.circular(14)),
        child: Text(_text!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      ),
    );
  }
}
