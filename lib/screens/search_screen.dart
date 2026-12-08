import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import '../theme.dart';
import 'profile_screen.dart';
import 'rooms_tab.dart' show openRoom;

const _ink = Color(0xFF1F2937);
const _sub = Color(0xFF6B7280);

/// شاشة البحث العام: أشخاص (بالاسم/اليوزر/ID) وغرف، مع سجل بحث وموضوعات شائعة وغرف مقترحة.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _q = TextEditingController();
  final _focus = FocusNode();
  int _mode = 0; // 0 أشخاص، 1 غرف
  List<String> _history = [];
  List<Map<String, dynamic>> _rooms = []; // الغرف المباشرة (للاقتراح والبحث)
  List<Map<String, dynamic>> _people = [];
  bool _loading = false;
  bool _searched = false;
  String? _error;
  Timer? _deb;
  int _seq = 0;

  String get _key => 'search_history_$myId';

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _loadRooms();
  }

  @override
  void dispose() {
    _deb?.cancel();
    _q.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final sp = await SharedPreferences.getInstance();
      if (mounted) setState(() => _history = sp.getStringList(_key) ?? []);
    } catch (_) {}
  }

  Future<void> _saveHistory(String q) async {
    final t = q.trim();
    if (t.isEmpty) return;
    _history.remove(t);
    _history.insert(0, t);
    if (_history.length > 12) _history = _history.sublist(0, 12);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setStringList(_key, _history);
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _clearHistory() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('مسح سجل البحث؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('مسح')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.remove(_key);
    } catch (_) {}
    if (mounted) setState(() => _history = []);
  }

  Future<void> _loadRooms() async {
    try {
      final r = await supa.rpc('list_rooms_v2');
      var rows = List<Map<String, dynamic>>.from(r as List);
      try {
        final t = await supa.from('rooms').select('id, tag').eq('is_live', true);
        final tm = {for (final m in t as List) m['id']: m['tag']};
        for (final x in rows) {
          x['tag'] = tm[x['id']];
        }
      } catch (_) {}
      if (mounted) setState(() => _rooms = rows);
    } catch (_) {}
  }

  void _onChanged(String v) {
    _deb?.cancel();
    if (v.trim().isEmpty) {
      setState(() {
        _searched = false;
        _people = [];
        _error = null;
        _loading = false;
      });
      return;
    }
    _deb = Timer(const Duration(milliseconds: 350), () => _run(v));
  }

  Future<void> _run(String v, {bool save = false}) async {
    final q = v.trim();
    if (q.isEmpty) return;
    final my = ++_seq;
    setState(() {
      _loading = true;
      _searched = true;
      _error = null;
    });
    try {
      if (_mode == 0) {
        final r = await supa.rpc('search_profiles', params: {'q': q});
        if (!mounted || my != _seq) return;
        _people = List<Map<String, dynamic>>.from(r as List);
      } else {
        await _loadRooms();
      }
      if (!mounted || my != _seq) return;
      setState(() => _loading = false);
      if (save) _saveHistory(q);
    } catch (e) {
      if (!mounted || my != _seq) return;
      setState(() {
        _loading = false;
        _error = friendlyError(e);
      });
    }
  }

  void _pick(String t) {
    _q.text = t;
    _q.selection = TextSelection.collapsed(offset: t.length);
    _run(t, save: true);
  }

  List<Map<String, dynamic>> get _roomHits {
    final q = _q.text.trim().toLowerCase();
    return _rooms.where((r) {
      final t = '${r['title'] ?? ''} ${r['topic'] ?? ''} ${r['tag'] ?? ''}'.toLowerCase();
      return t.contains(q);
    }).toList();
  }

  List<(String, int)> get _topics {
    final m = <String, int>{};
    for (final r in _rooms) {
      final t = (r['tag'] ?? '') as String;
      if (t.isNotEmpty) m[t] = (m[t] ?? 0) + 1;
    }
    final l = m.entries.map((e) => (e.key, e.value)).toList()..sort((a, b) => b.$2.compareTo(a.$2));
    return l.take(10).toList();
  }

  Widget _chip(String t, {VoidCallback? onTap}) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: const Color(0xFFF1F2F6), borderRadius: BorderRadius.circular(20)),
          child: Text(t, style: const TextStyle(color: _ink, fontSize: 14, fontWeight: FontWeight.w600)),
        ),
      );

  Widget _head(String t, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
        child: Row(children: [
          Text(t, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: _ink)),
          const Spacer(),
          if (trailing != null) trailing,
        ]),
      );

  Widget _home() {
    final topics = _topics;
    final sugg = (List<Map<String, dynamic>>.of(_rooms)..sort((a, b) => ((b['listeners'] as num?) ?? 0).compareTo((a['listeners'] as num?) ?? 0)))
        .take(5)
        .toList();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 30), children: [
      if (_history.isNotEmpty) ...[
        _head('سجل البحث',
            trailing: IconButton(onPressed: _clearHistory, icon: const Icon(Icons.delete_outline_rounded, color: _sub))),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final h in _history) _chip(h, onTap: () => _pick(h))]),
      ],
      if (topics.isNotEmpty) ...[
        _head('الموضوعات الشائعة'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in topics)
            _chip('${t.$1} · ${t.$2}', onTap: () {
              setState(() => _mode = 1);
              _pick(t.$1);
            }),
        ]),
      ],
      if (sugg.isNotEmpty) ...[
        _head('غرف مقترحة'),
        for (final r in sugg) _roomTile(r),
      ],
      if (_history.isEmpty && topics.isEmpty && sugg.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 60),
          child: Center(child: Text('اكتب اسماً أو ID للبحث', style: TextStyle(color: _sub, fontSize: 15))),
        ),
    ]);
  }

  Widget _roomTile(Map<String, dynamic> r) {
    final n = ((r['listeners'] as num?) ?? 0).toInt();
    final av = r['host_avatar'] as String?;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        tileColor: const Color(0xFFF7F7FA),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Avatar(name: (r['title'] ?? '?') as String, url: av, size: 46),
        title: Text('${r['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
        subtitle: Text('${r['topic'] ?? ''}'.isEmpty ? '$n مستمع' : '${r['topic']} · $n مستمع', maxLines: 1, style: const TextStyle(color: _sub, fontSize: 12)),
        trailing: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF7C3AED), visualDensity: VisualDensity.compact),
          onPressed: () => openRoom(context, r),
          child: const Text('دخول'),
        ),
      ),
    );
  }

  Widget _personTile(Map<String, dynamic> u) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          tileColor: const Color(0xFFF7F7FA),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          leading: Avatar(name: u['name'] as String, url: u['avatar_url'] as String?, size: 46),
          title: Text(u['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
          subtitle: Text('@${u['username']} · ID ${u['num']}', style: const TextStyle(color: _sub, fontSize: 12)),
          onTap: () {
            _saveHistory(_q.text);
            Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: u['id'] as String)));
          },
        ),
      );

  Widget _results() {
    if (_loading) return const Center(child: CircularProgressIndicator(color: C.pink));
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, style: const TextStyle(color: _sub)),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () => _run(_q.text), child: const Text('إعادة المحاولة')),
        ]),
      );
    }
    final list = _mode == 0 ? _people : _roomHits;
    if (list.isEmpty) return const Center(child: Text('لا توجد نتائج', style: TextStyle(color: _sub, fontSize: 15)));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [for (final x in list) _mode == 0 ? _personTile(x) : _roomTile(x)],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: _ink),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
              child: Row(children: [
                Expanded(
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: const Color(0xFFF1F2F6), borderRadius: BorderRadius.circular(24)),
                    child: Row(children: [
                      const Icon(Icons.search_rounded, color: _sub),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _q,
                          focusNode: _focus,
                          autofocus: true,
                          onChanged: _onChanged,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (v) => _run(v, save: true),
                          style: const TextStyle(color: _ink, fontSize: 16),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            isCollapsed: true,
                            hintText: _mode == 0 ? 'ابحث عن شخص بالاسم أو ID' : 'ابحث عن غرفة',
                            hintStyle: const TextStyle(color: Color(0xFF9AA0AE)),
                          ),
                        ),
                      ),
                      if (_q.text.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            _q.clear();
                            _onChanged('');
                          },
                          child: const Icon(Icons.cancel_rounded, size: 20, color: Color(0xFFB0B7C3)),
                        ),
                    ]),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('إلغاء', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _ink)),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(children: [
                for (final m in const [(0, 'أشخاص'), (1, 'غرف')]) ...[
                  GestureDetector(
                    onTap: () {
                      setState(() => _mode = m.$1);
                      if (_q.text.trim().isNotEmpty) _run(_q.text);
                    },
                    child: Container(
                      margin: const EdgeInsetsDirectional.only(end: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                      decoration: BoxDecoration(
                          color: _mode == m.$1 ? const Color(0xFF7C3AED) : const Color(0xFFF1F2F6), borderRadius: BorderRadius.circular(18)),
                      child: Text(m.$2, style: TextStyle(fontWeight: FontWeight.w800, color: _mode == m.$1 ? Colors.white : _sub)),
                    ),
                  ),
                ],
              ]),
            ),
            Expanded(child: _searched && _q.text.trim().isNotEmpty ? _results() : _home()),
          ]),
        ),
      ),
    );
  }
}
