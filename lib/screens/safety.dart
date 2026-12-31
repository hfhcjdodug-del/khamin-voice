import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart';
import '../theme.dart';
import 'profile_screen.dart';

const _docs = 'https://github.com/hfhcjdodug-del/khamin-voice/blob/main/docs';
const kPrivacyUrl = '$_docs/privacy.md';
const kChildSafetyUrl = '$_docs/child-safety.md';
const kDeleteUrl = '$_docs/delete-account.md';

Future<void> openDoc(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// من حظرتُهم.
class Blocks {
  static final ids = ValueNotifier<Set<String>>({});
  static String? _for;

  static bool has(Object? id) => id != null && ids.value.contains(id);

  static Future<void> load() async {
    try {
      final r = await supa.from('user_blocks').select('blocked').eq('blocker', myId);
      _for = myId;
      ids.value = {for (final x in r) '${x['blocked']}'};
    } catch (_) {}
  }

  static Future<void> ensure() => _for == myId ? Future.value() : load();

  static Future<void> set(String uid, bool on) async {
    if (on) {
      await supa.from('user_blocks').upsert({'blocker': myId, 'blocked': uid}, ignoreDuplicates: true);
      ids.value = {...ids.value, uid};
    } else {
      await supa.from('user_blocks').delete().eq('blocker', myId).eq('blocked', uid);
      ids.value = {...ids.value}..remove(uid);
    }
  }
}

const _reasons = ['إساءة أو شتائم', 'تحرش', 'محتوى جنسي', 'إساءة لطفل', 'احتيال أو انتحال', 'سبب آخر'];

Future<void> showReportDialog(BuildContext context, String uid, String name, {String where = ''}) async {
  final details = TextEditingController();
  var reason = _reasons.first;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: Text('الإبلاغ عن $name'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 6, children: [
              for (final r in _reasons) ChoiceChip(label: Text(r), selected: reason == r, onSelected: (_) => setS(() => reason = r)),
            ]),
            TextField(controller: details, maxLength: 500, maxLines: 3, minLines: 1, decoration: const InputDecoration(hintText: 'تفاصيل (اختياري)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إرسال')),
        ],
      ),
    ),
  );
  if (ok != true) return;
  try {
    await supa.rpc('report_user', params: {'p_target': uid, 'p_reason': reason, 'p_details': details.text.trim(), 'p_context': where});
    if (context.mounted) toast(context, 'وصل بلاغك إلى الإدارة');
  } catch (e) {
    if (context.mounted) toast(context, '$e'.contains('too many') ? 'أرسلت بلاغات كثيرة، حاول لاحقاً' : friendlyError(e));
  }
}

/// زر ⋮ : إبلاغ / حظر.
class SafetyMenu extends StatelessWidget {
  final String uid, name, where;
  final Color color;
  const SafetyMenu({super.key, required this.uid, required this.name, this.where = '', this.color = C.inkSoft});

  @override
  Widget build(BuildContext context) {
    Blocks.ensure();
    return ValueListenableBuilder<Set<String>>(
      valueListenable: Blocks.ids,
      builder: (_, ids, __) {
        final blocked = ids.contains(uid);
        return PopupMenuButton<String>(
          tooltip: 'إبلاغ أو حظر',
          icon: Icon(Icons.more_vert_rounded, color: color),
          onSelected: (v) async {
            if (v == 'report') {
              await showReportDialog(context, uid, name, where: where);
              return;
            }
            try {
              await Blocks.set(uid, !blocked);
              if (context.mounted) toast(context, blocked ? 'أُلغي الحظر' : 'تم الحظر: لن تصلك رسائله ولن ترى منشوراته');
            } catch (e) {
              if (context.mounted) toast(context, friendlyError(e));
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'report', child: Text('إبلاغ')),
            PopupMenuItem(value: 'block', child: Text(blocked ? 'إلغاء الحظر' : 'حظر')),
          ],
        );
      },
    );
  }
}

/// قائمة المحظورين (من الإعدادات).
class BlockedScreen extends StatefulWidget {
  const BlockedScreen({super.key});
  @override
  State<BlockedScreen> createState() => _BlockedScreenState();
}

class _BlockedScreenState extends State<BlockedScreen> {
  List<Map<String, dynamic>>? _rows;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await Blocks.load();
    try {
      final r = Blocks.ids.value.isEmpty ? <Map<String, dynamic>>[] : await supa.from('profiles').select('id, name').inFilter('id', Blocks.ids.value.toList());
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(r));
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('المحظورون')),
        body: _rows == null
            ? const Center(child: CircularProgressIndicator(color: C.pink))
            : _rows!.isEmpty
                ? const Center(child: Text('لم تحظر أحداً'))
                : ListView(children: [
                    for (final p in _rows!)
                      ListTile(
                        title: Text('${p['name']}'),
                        trailing: TextButton(
                          onPressed: () async {
                            await Blocks.set('${p['id']}', false);
                            await _load();
                          },
                          child: const Text('إلغاء الحظر'),
                        ),
                      ),
                  ]),
      );
}

/// تبويب البلاغات في لوحة الإدارة.
class ReportsAdminTab extends StatefulWidget {
  const ReportsAdminTab({super.key});
  @override
  State<ReportsAdminTab> createState() => _ReportsAdminTabState();
}

class _ReportsAdminTabState extends State<ReportsAdminTab> {
  List<Map<String, dynamic>>? _rows;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = List<Map<String, dynamic>>.from(await supa.from('user_reports').select().order('status', ascending: false).order('created_at', ascending: false).limit(200));
      final ids = {for (final x in r) ...[x['target'], x['reporter']]}.whereType<String>().toList();
      final p = ids.isEmpty ? [] : await supa.from('profiles').select('id, name').inFilter('id', ids);
      final names = {for (final x in p) '${x['id']}': '${x['name']}'};
      for (final x in r) {
        x['target_name'] = names['${x['target']}'] ?? '؟';
        x['reporter_name'] = names['${x['reporter']}'] ?? '؟';
      }
      if (mounted) setState(() => _rows = r);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    if (rows == null) return const Center(child: CircularProgressIndicator(color: C.pink));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        if (rows.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Text('لا توجد بلاغات', textAlign: TextAlign.center)),
        for (final r in rows)
          Card(
            child: ListTile(
              title: Text('${r['target_name']} · ${r['reason']}', style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(['من: ${r['reporter_name']}', '${r['details']}', '${r['context']}', '${r['created_at']}'.substring(0, 10)].where((s) => s.isNotEmpty).join('\n')),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: '${r['target']}'))),
              trailing: r['status'] == 'done'
                  ? const Icon(Icons.check_circle_rounded, color: C.green)
                  : TextButton(
                      onPressed: () async {
                        await supa.rpc('report_close', params: {'p_id': r['id']});
                        await _load();
                      },
                      child: const Text('تمت'),
                    ),
            ),
          ),
      ]),
    );
  }
}
