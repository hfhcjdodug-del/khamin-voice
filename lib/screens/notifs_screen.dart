import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';
import 'profile_screen.dart';
import 'vip_tools.dart';

/// إشعارات المنتدى: إعجابات وتعليقات على منشوراتي.
class ForumNotifsScreen extends StatefulWidget {
  const ForumNotifsScreen({super.key});
  @override
  State<ForumNotifsScreen> createState() => _ForumNotifsScreenState();
}

class _ForumNotifsScreenState extends State<ForumNotifsScreen> {
  List<Map<String, dynamic>>? _rows;
  bool _err = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('my_notifs') as List;
      if (mounted) setState(() => _rows = r.map((e) => Map<String, dynamic>.from(e as Map)).toList());
      await supa.rpc('notifs_mark_read');
    } catch (_) {
      if (mounted) setState(() => _err = true);
    }
  }

  String _ago(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    final m = DateTime.now().difference(d).inMinutes;
    if (m < 1) return 'الآن';
    if (m < 60) return 'قبل $m د';
    if (m < 1440) return 'قبل ${m ~/ 60} س';
    return 'قبل ${m ~/ 1440} يوم';
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('الإشعارات', style: TextStyle(fontWeight: FontWeight.w900))),
      body: _err
          ? Center(child: TextButton(onPressed: () { setState(() => _err = false); _load(); }, child: const Text('تعذّر التحميل، أعد المحاولة')))
          : rows == null
              ? const Center(child: CircularProgressIndicator(color: C.pink))
              : rows.isEmpty
                  ? const Center(child: Text('لا توجد إشعارات بعد', style: TextStyle(color: Color(0xFF6B7280))))
                  : ListView.separated(
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final n = rows[i];
                        final like = n['kind'] == 'like';
                        return ListTile(
                          tileColor: n['read'] == true ? null : const Color(0xFFFFF1F5),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: n['actor_id'] as String))),
                          leading: rowAvatar(n, '${n['name']}', 44),
                          title: Text(
                            like ? '${n['name']} أعجب بمنشورك' : '${n['name']} علّق على منشورك',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                          subtitle: like || (n['snippet'] as String?) == null ? null : Text('${n['snippet']}', maxLines: 2, overflow: TextOverflow.ellipsis),
                          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(like ? Icons.favorite_rounded : Icons.chat_bubble_rounded, color: like ? Colors.redAccent : C.pink, size: 18),
                            const SizedBox(height: 2),
                            Text(_ago('${n['created_at']}'), style: const TextStyle(fontSize: 10.5, color: Color(0xFF6B7280))),
                          ]),
                        );
                      },
                    ),
    );
  }
}
