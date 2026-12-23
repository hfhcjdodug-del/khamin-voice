import 'dart:async';

import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';
import 'chat_screen.dart';
import 'friends_tab.dart';
import 'group_chat_screen.dart';
import 'vip_support.dart';
import 'family_affairs.dart';

class MessagesTab extends StatefulWidget {
  final bool active;
  final bool embedded;
  const MessagesTab({super.key, required this.active, this.embedded = false});

  @override
  State<MessagesTab> createState() => _MessagesTabState();
}

class _MessagesTabState extends State<MessagesTab> {
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _groups = [];
  Map<String, dynamic>? _sup; // ملخص محادثة الإدارة (لأصحاب VIP فقط)
  Map<String, dynamic>? _fsup; // إدارة شؤون العوائل
  Map<String, dynamic>? _fnews; // أخبار العائلة
  bool _loading = true;
  int _seg = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (widget.active) _load();
    });
  }

  @override
  void didUpdateWidget(covariant MessagesTab old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      try {
        final sm = await supa.rpc('vip_support_summary');
        _sup = sm is Map ? Map<String, dynamic>.from(sm) : null;
      } catch (_) {
        _sup = null;
      }
      try {
        final fs = await supa.rpc('fam_support_summary');
        _fsup = fs is Map ? Map<String, dynamic>.from(fs) : null;
      } catch (_) {
        _fsup = null;
      }
      try {
        final fn = await supa.rpc('family_news_summary');
        _fnews = fn is Map ? Map<String, dynamic>.from(fn) : null;
      } catch (_) {
        _fnews = null;
      }
      try {
        final g = await supa.rpc('my_groups');
        _groups = List<Map<String, dynamic>>.from(g as List);
      } catch (_) {}
      final r = await supa.rpc('my_conversations');
      if (!mounted) return;
      setState(() {
        _items = List<Map<String, dynamic>>.from(r as List);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _newGroupButton() {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateGroupScreen()));
          _load();
        },
        icon: const Icon(Icons.group_add_rounded, color: C.pink),
        label: const Text('مجموعة جديدة',
            style: TextStyle(fontWeight: FontWeight.w800, color: C.pink)),
      ),
    );
  }

  Widget _groupTile(Map<String, dynamic> g) {
    final un = (g['unread'] as num?)?.toInt() ?? 0;
    final last = g['last_body'] as String?;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => GroupChatScreen(groupId: g['id'] as String, name: g['name'] as String)),
          );
          _load();
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(gradient: brandGradient, shape: BoxShape.circle),
              child: const Icon(Icons.groups_rounded, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${g['name']} · ${g['members']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF111827))),
                Text(last ?? 'مجموعة جديدة',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF6B7280))),
              ]),
            ),
            if (un > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: C.rose, borderRadius: BorderRadius.circular(12)),
                child: Text('$un', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _pinTile(IconData ic, String title, String sub, int un, Future<Object?> Function() go) {
    return Container(
      decoration: BoxDecoration(color: const Color(0xFFF1EEFF), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFD9D2FF))),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () async {
          await go();
          _load();
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(width: 46, height: 46, decoration: const BoxDecoration(gradient: brandGradient, shape: BoxShape.circle), child: Icon(ic, color: Colors.white)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF111827))),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF6B7280))),
              ]),
            ),
            if (un > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: C.rose, borderRadius: BorderRadius.circular(12)),
                child: Text('$un', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _supportTile() {
    final un = (_sup?['unread'] as num?)?.toInt() ?? 0;
    final last = _sup?['last_body'] as String?;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C.pink.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const VipSupportChatScreen()));
          _load();
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(gradient: brandGradient, shape: BoxShape.circle),
              child: const Icon(Icons.support_agent_rounded, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('الإدارة', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF111827))),
                Text(last ?? 'تواصل مع الإدارة وفك الحظر بنقاط VIP',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF6B7280))),
              ]),
            ),
            if (un > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: C.rose, borderRadius: BorderRadius.circular(12)),
                child: Text('$un', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: widget.embedded
          ? null
          : AppBar(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF111827),
              title: const Text('الرسائل', style: TextStyle(fontWeight: FontWeight.w800))),
      body: Column(children: [
        if (widget.embedded)
          const SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 10, 20, 8),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text('رسالة',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF111827))),
              ),
            ),
          ),
        if (widget.embedded)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(children: [
              for (final e in [(0, 'المحادثات'), (1, 'الأصدقاء والطلبات')])
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _seg = e.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                          color: _seg == e.$1 ? const Color(0xFF1F2937) : const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(16)),
                      child: Text(e.$2,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _seg == e.$1 ? Colors.white : const Color(0xFF6B7280))),
                    ),
                  ),
                ),
            ]),
          ),
        if (widget.embedded && _seg == 1)
          Expanded(child: FriendsTab(active: widget.active, embedded: true))
        else
        Expanded(child: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: C.pink))
            : (_items.isEmpty && _sup == null && _fsup == null && _fnews == null && _groups.isEmpty)
                ? ListView(children: const [
                    SizedBox(height: 160),
                    Icon(Icons.chat_bubble_outline_rounded, size: 64, color: Color(0xFFD1D5DB)),
                    SizedBox(height: 12),
                    Center(
                      child: Text('لا توجد محادثات بعد\nابحث عن شخص وأرسل له رسالة',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF6B7280), fontSize: 16)),
                    ),
                  ])
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: 1 + _groups.length + _items.length + (_sup != null ? 1 : 0) + (_fsup != null ? 1 : 0) + (_fnews != null ? 1 : 0),
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      if (idx == 0) return _newGroupButton();
                      idx -= 1;
                      if (_sup != null) {
                        if (idx == 0) return _supportTile();
                        idx -= 1;
                      }
                      if (_fsup != null) {
                        if (idx == 0) {
                          return _pinTile(Icons.family_restroom_rounded, 'إدارة شؤون العوائل', _fsup!['last_body'] as String? ?? '', (_fsup!['unread'] as num?)?.toInt() ?? 0,
                              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilySupportChatScreen())));
                        }
                        idx -= 1;
                      }
                      if (_fnews != null) {
                        if (idx == 0) {
                          final k = _fnews!['kind'];
                          return _pinTile(Icons.shield_rounded, 'العائلة', k == 'frame' ? 'حصلت عائلتك على إطار جديد 🎉' : k == 'room_call' ? 'غرفة العائلة مفتوحة، تعالوا!' : k == 'created' ? 'تم إنشاء عائلتكم 🎉' : 'هنا تصلك أخبار عائلتك',
                              (_fnews!['unread'] as num?)?.toInt() ?? 0, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilyNewsScreen())));
                        }
                        idx -= 1;
                      }
                      if (idx < _groups.length) return _groupTile(_groups[idx]);
                      final i = idx - _groups.length;
                      final c = _items[i];
                      final unread = (c['unread'] ?? 0) as int;
                      return Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))],
                        ),
                        child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChatScreen(
                                peerId: c['peer_id'] as String,
                                peerName: c['peer_name'] as String,
                                peerAvatar: c['peer_avatar'] as String?,
                              ),
                            ),
                          );
                          _load();
                        },
                        child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          Avatar(
                              name: c['peer_name'] as String,
                              url: c['peer_avatar'] as String?,
                              size: 46),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(c['peer_name'] as String,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF111827))),
                              Text(c['last_body'] as String,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: unread > 0 ? const Color(0xFF111827) : const Color(0xFF6B7280))),
                            ]),
                          ),
                          if (unread > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [C.rose, Color(0xFFFF6B9D)]),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text('$unread',
                                  style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
                            ),
                        ]),
                        ),
                        ),
                      );
                    },
                  ),
      )),
      ]),
    );
  }
}
