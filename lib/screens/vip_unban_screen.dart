import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../main.dart';
import '../theme.dart';

/// فك الحظر عن مستخدم برقم الـ ID (لأصحاب VIP): 30 نقطة لكل حساب.
class VipUnbanScreen extends StatefulWidget {
  const VipUnbanScreen({super.key});

  @override
  State<VipUnbanScreen> createState() => _VipUnbanScreenState();
}

class _VipUnbanScreenState extends State<VipUnbanScreen> {
  final _c = TextEditingController();
  Map<String, dynamic>? _pts;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('vip_points_status');
      if (mounted) setState(() => _pts = Map<String, dynamic>.from(r as Map));
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _go() async {
    final n = int.tryParse(_c.text.trim());
    if (n == null) {
      toast(context, 'اكتب رقم الـ ID');
      return;
    }
    final unl = _pts?['unlimited'] == true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('فك الحظر', style: TextStyle(fontWeight: FontWeight.w800)),
        content: Text(unl
            ? 'هل تريد فك الحظر عن الحساب صاحب الـ ID $n؟'
            : 'سيُخصم 30 نقطة من رصيدك لفك الحظر عن الحساب صاحب الـ ID $n. هل تريد المتابعة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('فك الحظر')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final r = Map<String, dynamic>.from(await supa.rpc('vip_unban', params: {'p_num': n}) as Map);
      if (mounted) {
        toast(context, 'تم فك الحظر عن ${r['name']} ✅');
        _c.clear();
      }
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = _pts;
    final lvl = (p?['level'] as num?)?.toInt() ?? 0;
    final unl = p?['unlimited'] == true;
    final left = (p?['left'] as num?)?.toInt() ?? 0;
    final allow = (p?['allowance'] as num?)?.toInt() ?? 0;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('فك الحظر', style: TextStyle(fontWeight: FontWeight.w800))),
      body: p == null
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFFFFBEA), Color(0xFFFFEFC4)]),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFF1D58A)),
                ),
                child: Row(children: [
                  const Icon(Icons.stars_rounded, size: 34, color: Color(0xFFF5B82E)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('نقاطك هذا الشهر',
                          style: TextStyle(fontWeight: FontWeight.w700, color: C.inkMid, fontSize: 13)),
                      Text(lvl < 1 ? '—' : (unl ? 'مفتوحة ♾️' : '$left من $allow'),
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 22, color: C.ink)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              const Text(
                'كل حساب يُفتح بـ 30 نقطة (VIP 5 و6 بلا حدود). الباند العام لا يفكه إلا VIP 6. تتجدد النقاط كل شهر.',
                style: TextStyle(color: C.inkSoft, fontSize: 12.5, height: 1.6),
              ),
              const SizedBox(height: 18),
              if (lvl < 1)
                const Text('هذه الميزة لأصحاب VIP فقط.',
                    style: TextStyle(color: C.inkMid, fontWeight: FontWeight.w800))
              else ...[
                TextField(
                  controller: _c,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'رقم ID المحظور',
                    prefixIcon: Icon(Icons.tag_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: C.pink, padding: const EdgeInsets.symmetric(vertical: 13)),
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.lock_open_rounded),
                    label: const Text('فك الحظر', style: TextStyle(fontWeight: FontWeight.w800)),
                    onPressed: _busy ? null : _go,
                  ),
                ),
              ],
            ]),
    );
  }
}
