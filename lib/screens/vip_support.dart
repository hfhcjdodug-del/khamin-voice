import 'dart:async';

import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';
import 'vip_unban_screen.dart';

/// محادثة بين صاحب VIP والإدارة (للمستخدم: عنوانها «الإدارة»؛ للأدمن: باسم المستخدم)
class VipSupportChatScreen extends StatefulWidget {
  final String? asAdminForUser; // للأدمن: معرّف المستخدم
  final String title;
  final String? subtitle;
  const VipSupportChatScreen({super.key, this.asAdminForUser, this.title = 'الإدارة', this.subtitle});

  @override
  State<VipSupportChatScreen> createState() => _VipSupportChatScreenState();
}

class _VipSupportChatScreenState extends State<VipSupportChatScreen> {
  final _input = TextEditingController();
  List<Map<String, dynamic>> _msgs = [];
  Timer? _timer;
  bool _sending = false;
  Map<String, dynamic>? _pts;

  bool get _admin => widget.asAdminForUser != null;
  String get _uid => widget.asAdminForUser ?? myId;

  @override
  void initState() {
    super.initState();
    _load();
    if (!_admin) _loadPoints();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _loadPoints() async {
    try {
      final r = await supa.rpc('vip_points_status');
      if (mounted) setState(() => _pts = Map<String, dynamic>.from(r as Map));
    } catch (_) {}
  }

  Future<void> _load() async {
    try {
      final r = await supa.from('vip_support').select().eq('user_id', _uid).order('id', ascending: false).limit(200);
      if (!mounted) return;
      setState(() => _msgs = List<Map<String, dynamic>>.from(r));
      if (_admin) {
        if (_msgs.any((m) => m['from_admin'] == false && m['read_by_admin'] == false)) {
          await supa.rpc('admin_support_mark_read', params: {'p_user': _uid});
        }
      } else if (_msgs.any((m) => m['from_admin'] == true && m['read_by_user'] == false)) {
        await supa.rpc('vip_support_mark_read');
      }
    } catch (_) {}
  }

  Future<void> _send() async {
    final t = _input.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      if (_admin) {
        await supa.rpc('admin_support_reply', params: {'p_user': _uid, 'p_body': t});
      } else {
        await supa.rpc('vip_support_send', params: {'p_body': t});
      }
      _input.clear();
      await _load();
    } catch (e) {
      if (mounted) toast(context, 'تعذّر الإرسال: ${friendlyError(e)}');
    }
    if (mounted) setState(() => _sending = false);
  }

  String _pointsText() {
    final p = _pts;
    if (p == null) return '';
    if (p['unlimited'] == true) return 'نقاطك: مفتوحة';
    return 'نقاطك المتبقية: ${p['left'] ?? 0}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF7FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          if (_admin && widget.subtitle != null)
            Text(widget.subtitle!, style: const TextStyle(fontSize: 11.5, color: C.inkSoft, fontWeight: FontWeight.w600))
          else if (!_admin && _pts != null)
            Text(_pointsText(), style: const TextStyle(fontSize: 11.5, color: C.inkSoft, fontWeight: FontWeight.w600)),
        ]),
        actions: [
          if (!_admin)
            TextButton.icon(
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const VipUnbanScreen()));
                _loadPoints();
              },
              icon: const Icon(Icons.lock_open_rounded, size: 18, color: C.rose),
              label: const Text('فك الحظر', style: TextStyle(color: C.rose, fontWeight: FontWeight.w800)),
            ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: _msgs.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text(
                        _admin
                            ? 'لا توجد رسائل'
                            : 'تواصل مع الإدارة هنا. استخدم زر «فك الحظر» لفك حظر الحسابات بنقاط VIP الخاصة بك.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: C.inkSoft, height: 1.7)),
                  ),
                )
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: _msgs.length,
                  itemBuilder: (_, i) {
                    final m = _msgs[i];
                    final fromAdmin = m['from_admin'] == true;
                    final mine = _admin ? fromAdmin : !fromAdmin;
                    return Align(
                      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                        decoration: BoxDecoration(
                          gradient: mine ? brandGradient : null,
                          color: mine ? null : Colors.white,
                          border: mine ? null : Border.all(color: C.line),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text('${m['body']}', style: TextStyle(fontSize: 15, color: mine ? Colors.white : C.ink)),
                      ),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  maxLength: 1000,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(hintText: 'اكتب رسالة...', counterText: ''),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: const BoxDecoration(gradient: brandGradient, shape: BoxShape.circle),
                child: IconButton(onPressed: _sending ? null : _send, icon: const Icon(Icons.send_rounded, color: Colors.white)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// تبويب لوحة التحكم: محادثات VIP مع الإدارة
class SupportAdminTab extends StatefulWidget {
  const SupportAdminTab({super.key});

  @override
  State<SupportAdminTab> createState() => _SupportAdminTabState();
}

class _SupportAdminTabState extends State<SupportAdminTab> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('admin_support_threads') as List;
      if (mounted) setState(() => _rows = r.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  String _pts(dynamic p) {
    if (p is! Map) return '';
    if (p['unlimited'] == true) return 'نقاط مفتوحة';
    return 'نقاط متبقية: ${p['left'] ?? 0} من ${p['allowance'] ?? 0}';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: C.pink));
    return RefreshIndicator(
      onRefresh: _load,
      child: _rows.isEmpty
          ? ListView(children: const [SizedBox(height: 120), Center(child: Text('لا توجد محادثات من أصحاب VIP', style: TextStyle(color: C.inkSoft)))])
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: _rows.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final r = _rows[i];
                final un = (r['unread'] as num?)?.toInt() ?? 0;
                final lvl = (r['level'] as num?)?.toInt() ?? 0;
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => VipSupportChatScreen(
                                asAdminForUser: '${r['user_id']}',
                                title: '${r['name']}',
                                subtitle: 'ID ${r['num']} · ${lvl > 0 ? 'VIP $lvl' : 'VIP منتهٍ'} · ${_pts(r['points'])}')));
                    _load();
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: C.glass, borderRadius: BorderRadius.circular(14)),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${r['name']}  ·  ID ${r['num']}', style: const TextStyle(fontWeight: FontWeight.w900)),
                          Text('${lvl > 0 ? 'VIP $lvl' : 'VIP منتهٍ'} · ${_pts(r['points'])}', style: const TextStyle(fontSize: 12, color: C.inkMid)),
                          const SizedBox(height: 2),
                          Text('${r['last_body']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.inkSoft)),
                        ]),
                      ),
                      if (un > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(color: C.rose, borderRadius: BorderRadius.circular(12)),
                          child: Text('$un', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                        ),
                    ]),
                  ),
                );
              },
            ),
    );
  }
}
