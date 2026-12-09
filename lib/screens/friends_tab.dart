import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';
import 'chat_screen.dart';
import 'profile_screen.dart';

const _ink = Color(0xFF1F2937);
const _sub = Color(0xFF6B7280);

/// الأصدقاء المؤكدون فقط + طلبات الصداقة الواردة. البحث العام من أيقونة العدسة في الغرف.
class FriendsTab extends StatefulWidget {
  final bool active;
  final bool embedded;
  const FriendsTab({super.key, required this.active, this.embedded = false});

  @override
  State<FriendsTab> createState() => _FriendsTabState();
}

class _FriendsTabState extends State<FriendsTab> {
  List<Map<String, dynamic>> _friends = [];
  List<Map<String, dynamic>> _reqs = [];
  bool _loading = true;
  String? _error;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant FriendsTab old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load(silent: true);
  }

  Future<void> _load({bool silent = false}) async {
    try {
      final f = await supa.rpc('my_friends');
      final r = await supa.rpc('my_friend_requests');
      if (!mounted) return;
      setState(() {
        _friends = List<Map<String, dynamic>>.from(f as List);
        _reqs = List<Map<String, dynamic>>.from(r as List);
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!silent) _error = friendlyError(e);
      });
    }
  }

  Future<void> _respond(Map<String, dynamic> u, bool accept) async {
    final id = u['id'] as String;
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await supa.rpc('friend_respond', params: {'p_from': id, 'p_accept': accept});
      await _load(silent: true);
      if (mounted) toast(context, accept ? 'أصبحتما صديقين' : 'تم رفض الطلب');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
      await _load(silent: true);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  bool _online(Map<String, dynamic> u) {
    final t = DateTime.tryParse('${u['last_seen']}');
    return t != null && DateTime.now().difference(t.toLocal()).inSeconds < 60;
  }

  Widget _empty(IconData i, String t) => ListView(children: [
        const SizedBox(height: 120),
        Icon(i, size: 64, color: const Color(0xFFD4D4E0)),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(t, textAlign: TextAlign.center, style: const TextStyle(color: _sub, height: 1.7, fontSize: 15)),
        ),
      ]);

  void _open(Map<String, dynamic> u) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: u['id'] as String)));

  Widget _friendList() {
    if (_friends.isEmpty) return _empty(Icons.people_outline_rounded, 'لا يوجد أصدقاء بعد.\nافتح ملف أي شخص واضغط «طلب الصداقة».');
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _friends.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final u = _friends[i];
        final on = _online(u);
        return GlassCard(
          onTap: () => _open(u),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            Stack(clipBehavior: Clip.none, children: [
              Avatar(name: u['name'] as String, url: u['avatar_url'] as String?, size: 46),
              if (on)
                PositionedDirectional(
                    end: -1,
                    bottom: -1,
                    child: Container(
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(color: const Color(0xFF22C55E), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)))),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                Text(on ? 'في غرفة الآن' : '@${u['username']}', style: TextStyle(color: on ? const Color(0xFF16A34A) : _sub, fontSize: 12)),
              ]),
            ),
            IconButton(
              tooltip: 'دردشة',
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ChatScreen(peerId: u['id'] as String, peerName: u['name'] as String, peerAvatar: u['avatar_url'] as String?))),
              icon: const Icon(Icons.chat_bubble_rounded, color: Color(0xFFFF4FA3)),
            ),
          ]),
        );
      },
    );
  }

  Widget _reqList() {
    if (_reqs.isEmpty) return _empty(Icons.mark_email_unread_outlined, 'لا توجد طلبات صداقة جديدة');
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _reqs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final u = _reqs[i];
        final busy = _busy.contains(u['id']);
        return GlassCard(
          onTap: () => _open(u),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            Avatar(name: u['name'] as String, url: u['avatar_url'] as String?, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                Text('@${u['username']}', style: const TextStyle(color: _sub, fontSize: 12)),
              ]),
            ),
            if (busy)
              const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
            else ...[
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A), visualDensity: VisualDensity.compact),
                onPressed: () => _respond(u, true),
                child: const Text('قبول'),
              ),
              const SizedBox(width: 6),
              OutlinedButton(
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, foregroundColor: const Color(0xFFEF4444)),
                onPressed: () => _respond(u, false),
                child: const Text('رفض'),
              ),
            ],
          ]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: widget.embedded ? 0 : null,
          automaticallyImplyLeading: false,
          backgroundColor: widget.embedded ? Colors.white : null,
          title: widget.embedded ? null : const Text('الأصدقاء', style: TextStyle(fontWeight: FontWeight.w900)),
          bottom: TabBar(
            indicatorColor: C.pink,
            tabs: [
              const Tab(text: 'أصدقائي'),
              Tab(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Text('طلبات الصداقة'),
                  if (_reqs.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                      decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(10)),
                      child: Text('${_reqs.length}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ]),
              ),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: C.pink))
            : _error != null
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_error!, style: const TextStyle(color: _sub)),
                      const SizedBox(height: 10),
                      OutlinedButton(
                          onPressed: () {
                            setState(() => _loading = true);
                            _load();
                          },
                          child: const Text('إعادة المحاولة')),
                    ]),
                  )
                : TabBarView(children: [
                    RefreshIndicator(onRefresh: _load, child: _friendList()),
                    RefreshIndicator(onRefresh: _load, child: _reqList()),
                  ]),
      ),
    );
  }
}
