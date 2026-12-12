import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../active_room.dart';
import '../play_gate.dart';
import '../push.dart';
import 'tutorial_screen.dart';
import '../theme.dart';
import 'guess_match_screen.dart';
import 'forum_tab.dart';
import 'messages_tab.dart';
import 'profile_screen.dart';
import 'room_screen.dart';
import 'rooms_tab.dart';
import '../main.dart';
import '../honor.dart';

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _i = 1;
  Timer? _timer;
  final _seen = <String>{};
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _checkInvites());
    _checkInvites();
    _unreadTimer = Timer.periodic(const Duration(seconds: 15), (_) => _loadUnread());
    _loadUnread();
    NoticeListener.start();
    HonorTicker.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) maybeShowTutorial(context);
    });
  }

  Timer? _unreadTimer;
  int _unread = 0;

  Future<void> _loadUnread() async {
    try {
      final r = await supa.from('dms').select('id').eq('receiver_id', myId).isFilter('read_at', null).limit(100);
      final n = (r as List).length;
      if (mounted && n != _unread) setState(() => _unread = n);
    } catch (_) {}
  }

  @override
  void dispose() {
    _unreadTimer?.cancel();
    _timer?.cancel();
    NoticeListener.stop();
    HonorTicker.stop();
    super.dispose();
  }

  Future<void> _checkInvites() async {
    if (_dialogOpen || !mounted) return;
    try {
      final games = List<Map<String, dynamic>>.from(await supa.rpc('my_invites') as List);
      Map<String, dynamic>? g;
      for (final x in games) {
        if (!_seen.contains('g${x['id']}')) {
          g = x;
          break;
        }
      }
      if (g != null) {
        _seen.add('g${g['id']}');
        await _ask(
          name: g['from_name'] as String,
          text: 'يتحداك في «خمّن الشخصية» · ${g['category_name']}',
          icon: Icons.sports_esports_rounded,
          onAccept: () async {
            if (!await ensureCanPlay(context)) return;
            final mid = await supa.rpc('accept_invite', params: {'p_id': g!['id']});
            if (!mounted) return;
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => GuessMatchScreen(matchId: mid as String)));
          },
          onDecline: () => supa.rpc('decline_invite', params: {'p_id': g!['id']}),
        );
      }
    } catch (_) {}
  }

  Future<void> _ask({
    required String name,
    required String text,
    required IconData icon,
    required Future<void> Function() onAccept,
    required Future<dynamic> Function() onDecline,
  }) async {
    if (!mounted) return;
    _dialogOpen = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: Icon(icon, color: C.pink, size: 36),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(text, textAlign: TextAlign.center),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('رفض')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('قبول')),
        ],
      ),
    );
    _dialogOpen = false;
    try {
      if (ok == true) {
        await onAccept();
      } else {
        await onDecline();
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Widget _navItem(int idx, IconData icon, IconData sel, String label, {String? asset}) {
    final on = _i == idx;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _i = idx),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (asset != null)
            Opacity(
              opacity: on ? 1 : 0.55,
              child: Image.asset(asset, height: 24, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Icon(on ? sel : icon, color: on ? C.rose : C.inkSoft, size: 22)),
            )
          else
            Icon(on ? sel : icon, color: on ? C.rose : C.inkSoft, size: 22),
          const SizedBox(height: 1),
          Text(label,
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w500,
                  color: on ? const Color(0xFF1F2937) : C.inkSoft)),
        ]),
      ),
    );
  }

  Future<void> _confirmExit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('الخروج', style: TextStyle(fontWeight: FontWeight.w800)),
        content: const Text('هل تريد الخروج من اللعبة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('نعم')),
        ],
      ),
    );
    if (ok == true) SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ActiveRoom.expanded,
      builder: (ctx, exp, _) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (exp) {
            ActiveRoom.minimize();
          } else {
            _confirmExit();
          }
        },
        child: Stack(children: [
          _scaffold(),
          ValueListenableBuilder<ActiveRoomData?>(
            valueListenable: ActiveRoom.current,
            builder: (ctx, d, _) {
              if (d == null) return const SizedBox.shrink();
              return Stack(children: [
                Positioned.fill(
                  child: Offstage(
                    offstage: !exp,
                    child: TickerMode(
                      enabled: exp,
                      child: ScaffoldMessenger(
                        child: RoomScreen(
                          key: ValueKey(d.roomId),
                          roomId: d.roomId,
                          title: d.title,
                          topic: d.topic,
                          isHost: d.isHost,
                        ),
                      ),
                    ),
                  ),
                ),
                if (!exp)
                  PositionedDirectional(
                    end: 12,
                    bottom: 74 + MediaQuery.paddingOf(context).bottom,
                    child: _RoomBubble(data: d),
                  ),
              ]);
            },
          ),
        ]),
      ),
    );
  }

  final Set<int> _visited = {1};

  Widget _scaffold() {
    _visited.add(_i);
    return Scaffold(
      body: IndexedStack(index: _i, children: [
        const SizedBox.shrink(),
        RoomsTab(active: _i == 1),
        // التبويبات الأخرى تُبنى عند أول زيارة فقط ثم تبقى محفوظة (فتح أسرع وأخف)
        if (_visited.contains(2)) MessagesTab(active: _i == 2) else const SizedBox.shrink(),
        if (_visited.contains(3)) ForumTab(active: _i == 3) else const SizedBox.shrink(),
        if (_visited.contains(4)) ProfileScreen(userId: myId, embedded: true) else const SizedBox.shrink(),
      ]),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Colors.white, Color(0xFFFFF7EA)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          border: Border(top: BorderSide(color: Color(0xFFF1E6D4))),
          boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, -2))],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 60,
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              _tab(1, Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
              _tab(3, Icons.forum_outlined, Icons.forum_rounded, 'المنتدى'),
              Expanded(
                child: Transform.translate(
                  offset: const Offset(0, -14),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => createRoomFlow(context),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                              colors: [Color(0xFFFBBF24), Color(0xFFB45309)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                          boxShadow: [BoxShadow(color: Color(0x55B45309), blurRadius: 8, offset: Offset(0, 3))],
                        ),
                        child: const Icon(Icons.mic_rounded, size: 26, color: Colors.white),
                      ),
                      const SizedBox(height: 2),
                      const Text('غرفتي', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF8B7355))),
                    ]),
                  ),
                ),
              ),
              _tab(2, Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'رسالة'),
              _tab(4, Icons.person_outline_rounded, Icons.person_rounded, 'أنا'),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _tab(int idx, IconData icon, IconData sel, String label) {
    final on = _i == idx;
    final c = on ? const Color(0xFFB91C1C) : const Color(0xFF8B7355);
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() => _i = idx);
          if (idx == 2) _loadUnread();
        },
        child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
          Badge(
            isLabelVisible: idx == 2 && _unread > 0,
            label: Text(_unread > 99 ? '99+' : '$_unread'),
            child: Icon(on ? sel : icon, color: c, size: 26),
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 10, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: c)),
        ]),
      ),
    );
  }
}

/// دائرة عائمة بصورة صاحب الغرفة: تظهر وأنا أتصفح التطبيق وما زلت داخل غرفة.
class _RoomBubble extends StatefulWidget {
  final ActiveRoomData data;
  const _RoomBubble({required this.data});

  @override
  State<_RoomBubble> createState() => _RoomBubbleState();
}

class _RoomBubbleState extends State<_RoomBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
  String? _avatar;

  @override
  void initState() {
    super.initState();
    _avatar = widget.data.hostAvatar;
    if ((_avatar == null || _avatar!.isEmpty) && widget.data.hostId != null) _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.from('profiles').select('avatar_url').eq('id', widget.data.hostId!).maybeSingle();
      final u = r?['avatar_url'] as String?;
      if (mounted && u != null && u.isNotEmpty) setState(() => _avatar = u);
    } catch (_) {}
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final has = _avatar != null && _avatar!.isNotEmpty;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => SizedBox(
        width: 66,
        height: 66,
        child: Stack(clipBehavior: Clip.none, children: [
          GestureDetector(
            onTap: () => ActiveRoom.expanded.value = true,
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFA855F7), width: 3),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFFA855F7).withValues(alpha: 0.35 + 0.4 * _c.value),
                      blurRadius: 8 + 10 * _c.value),
                ],
                color: const Color(0xFF312E81),
                image: has ? DecorationImage(image: NetworkImage(_avatar!), fit: BoxFit.cover) : null,
              ),
              child: has ? null : const Icon(Icons.graphic_eq_rounded, color: Colors.white),
            ),
          ),
          PositionedDirectional(
            start: -4,
            top: -4,
            child: GestureDetector(
              onTap: ActiveRoom.leave,
              child: const CircleAvatar(
                radius: 11,
                backgroundColor: Color(0xFFEF4444),
                child: Icon(Icons.close_rounded, size: 14, color: Colors.white),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
