import 'safety.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';

/// شاشة إنشاء مجموعة: اختيار اسم + أعضاء من الأصدقاء.
class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final _name = TextEditingController();
  List<Map<String, dynamic>> _friends = [];
  final Set<String> _sel = {};
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Blocks.ensure();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('my_friends');
      if (!mounted) return;
      setState(() {
        _friends = List<Map<String, dynamic>>.from(r as List);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    final n = _name.text.trim();
    if (n.isEmpty) {
      toast(context, 'اكتب اسم المجموعة');
      return;
    }
    if (_sel.isEmpty) {
      toast(context, 'اختر صديقاً واحداً على الأقل');
      return;
    }
    setState(() => _busy = true);
    try {
      final gid = await supa.rpc('create_group', params: {
        'p_name': n,
        'p_members': _sel.toList(),
      });
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => GroupChatScreen(groupId: gid as String, name: n)),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, 'تعذّر إنشاء المجموعة: ${friendlyError(e)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('مجموعة جديدة', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _name,
            maxLength: 40,
            decoration: const InputDecoration(hintText: 'اسم المجموعة', counterText: ''),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: C.pink))
              : _friends.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('أضف أصدقاء أولاً لتتمكن من إنشاء مجموعة',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFF6B7280), fontSize: 15)),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _friends.length,
                      itemBuilder: (_, i) {
                        final f = _friends[i];
                        final id = f['id'] as String;
                        return CheckboxListTile(
                          value: _sel.contains(id),
                          activeColor: C.pink,
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              if (_sel.length < 49) _sel.add(id);
                            } else {
                              _sel.remove(id);
                            }
                          }),
                          secondary: Avatar(
                              name: f['name'] as String,
                              url: f['avatar_url'] as String?,
                              size: 40),
                          title: Text(f['name'] as String,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        );
                      },
                    ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _create,
                style: FilledButton.styleFrom(
                    backgroundColor: C.pink, padding: const EdgeInsets.symmetric(vertical: 14)),
                child: Text(_busy ? '...' : 'إنشاء (${_sel.length})',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// محادثة مجموعة (استطلاع كل 3 ثوانٍ مثل المحادثة الفردية).
class GroupChatScreen extends StatefulWidget {
  final String groupId;
  final String name;
  const GroupChatScreen({super.key, required this.groupId, required this.name});

  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  final _input = TextEditingController();
  List<Map<String, dynamic>> _msgs = [];
  final Map<String, Map<String, dynamic>> _members = {};
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadMembers();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    try {
      final r = await supa.rpc('group_member_list', params: {'p_gid': widget.groupId});
      if (!mounted) return;
      setState(() {
        _members
          ..clear()
          ..addEntries((r as List).map((e) {
            final m = Map<String, dynamic>.from(e as Map);
            return MapEntry(m['id'] as String, m);
          }));
      });
    } catch (_) {}
  }

  Future<void> _load() async {
    try {
      final r = await supa
          .from('group_messages')
          .select()
          .eq('group_id', widget.groupId)
          .order('id', ascending: false)
          .limit(100);
      if (!mounted) return;
      final list = List<Map<String, dynamic>>.from(r)..removeWhere((m) => Blocks.has(m['sender_id']));
      final unknown = list.any((m) => !_members.containsKey(m['sender_id']));
      setState(() => _msgs = list);
      if (unknown) _loadMembers();
      await supa.rpc('mark_group_read', params: {'p_gid': widget.groupId});
    } catch (_) {}
  }

  Future<void> _send() async {
    final t = _input.text.trim();
    if (t.isEmpty) return;
    _input.clear();
    try {
      await supa.from('group_messages').insert({
        'group_id': widget.groupId,
        'sender_id': myId,
        'body': t,
      });
      await _load();
    } catch (e) {
      if (mounted) toast(context, 'تعذّر الإرسال: ${friendlyError(e)}');
    }
  }

  void _showMembers() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(12),
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text('الأعضاء (${_members.length})',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
            for (final m in _members.values)
              ListTile(
                leading: Avatar(
                    name: m['name'] as String, url: m['avatar_url'] as String?, size: 38),
                title: Text(m['name'] as String),
              ),
            ListTile(
              leading: const Icon(Icons.exit_to_app_rounded, color: Color(0xFFD32F2F)),
              title: const Text('مغادرة المجموعة',
                  style: TextStyle(color: Color(0xFFD32F2F), fontWeight: FontWeight.w800)),
              onTap: () async {
                Navigator.pop(context);
                await _leave();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _leave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مغادرة المجموعة؟'),
        content: const Text('لن تتمكن من رؤية رسائلها بعد المغادرة.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('مغادرة')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('leave_group', params: {'p_gid': widget.groupId});
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, 'تعذّر المغادرة: ${friendlyError(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: _showMembers,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.groups_rounded, color: C.pink),
            const SizedBox(width: 8),
            Flexible(
              child: Text(widget.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.info_outline_rounded), onPressed: _showMembers),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView.builder(
            reverse: true,
            padding: const EdgeInsets.all(12),
            itemCount: _msgs.length,
            itemBuilder: (_, i) {
              final m = _msgs[i];
              final mine = m['sender_id'] == myId;
              final sender = _members[m['sender_id']];
              return Align(
                alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                  decoration: BoxDecoration(
                    gradient: mine ? brandGradient : null,
                    color: mine ? null : C.glass,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (!mine)
                      Text((sender?['name'] as String?) ?? '...',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w800, color: C.pink)),
                    Text(m['body'] as String,
                        style: TextStyle(fontSize: 15, color: mine ? Colors.white : C.ink)),
                  ]),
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
                child: IconButton(
                    onPressed: _send, icon: const Icon(Icons.send_rounded, color: Colors.white)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
