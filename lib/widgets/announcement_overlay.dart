import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../active_room.dart';
import '../main.dart';
import '../screens/rooms_tab.dart';

/// إشعار علوي يظهر فوق كل شاشات التطبيق عند هدية كبيرة؛ النقر عليه ينقل إلى الغرفة.
class AnnouncementOverlay extends StatefulWidget {
  const AnnouncementOverlay({super.key});
  @override
  State<AnnouncementOverlay> createState() => _AnnouncementOverlayState();
}

class _AnnouncementOverlayState extends State<AnnouncementOverlay> {
  final Queue<Map<String, dynamic>> _q = Queue();
  Map<String, dynamic>? _cur;
  bool _shown = false;
  RealtimeChannel? _ch;
  StreamSubscription? _auth;

  @override
  void initState() {
    super.initState();
    _auth = supa.auth.onAuthStateChange.listen((s) => _sync());
    _sync();
  }

  void _sync() {
    final logged = supa.auth.currentSession != null;
    if (logged && _ch == null) {
      _ch = supa
          .channel('announcements_feed')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'announcements',
            callback: (p) {
              final r = Map<String, dynamic>.from(p.newRecord);
              final cur = ActiveRoom.current.value;
              if (cur != null && ActiveRoom.expanded.value && cur.roomId == r['room_id']) return;
              _q.add(r);
              _next();
            },
          )
          .subscribe();
    } else if (!logged && _ch != null) {
      supa.removeChannel(_ch!);
      _ch = null;
      _q.clear();
    }
  }

  void _next() {
    if (_cur != null || _q.isEmpty || !mounted) return;
    setState(() {
      _cur = _q.removeFirst();
      _shown = false;
    });
    Future.delayed(const Duration(milliseconds: 30), () {
      if (mounted) setState(() => _shown = true);
    });
    Future.delayed(const Duration(seconds: 5), _hide);
  }

  void _hide() {
    if (!mounted || _cur == null) return;
    setState(() => _shown = false);
    Future.delayed(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() => _cur = null);
      _next();
    });
  }

  Future<void> _go() async {
    final a = _cur;
    if (a == null || a['room_id'] == null) return;
    _hide();
    final ctx = navKey.currentContext;
    if (ctx == null) return;
    try {
      final r = await supa.from('rooms').select().eq('id', a['room_id']).maybeSingle();
      if (r != null && ctx.mounted) await openRoom(ctx, Map<String, dynamic>.from(r));
    } catch (_) {}
  }

  @override
  void dispose() {
    _auth?.cancel();
    if (_ch != null) supa.removeChannel(_ch!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = _cur;
    if (a == null) return const Positioned(top: 0, left: 0, child: SizedBox.shrink());
    final top = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: top + 6,
      left: 10,
      right: 10,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        offset: _shown ? Offset.zero : const Offset(0, -1.6),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 250),
          opacity: _shown ? 1 : 0,
          child: Material(
            color: Colors.transparent,
            child: Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFF7A3D), Color(0xFFFF3D77), Color(0xFFB23DFF)]),
                borderRadius: BorderRadius.circular(27),
                boxShadow: const [BoxShadow(color: Color(0x80FF3C78), blurRadius: 22, offset: Offset(0, 8))],
              ),
              child: Row(children: [
                const CircleAvatar(radius: 19, backgroundColor: Colors.white24, child: Icon(Icons.card_giftcard_rounded, color: Colors.white)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${a['text']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800)),
                    if (a['room_title'] != null)
                      Text('في غرفة ${a['room_title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ]),
                ),
                GestureDetector(
                  onTap: _go,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                    child: const Text('انتقال', style: TextStyle(color: Color(0xFFE02866), fontWeight: FontWeight.w800, fontSize: 12)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
