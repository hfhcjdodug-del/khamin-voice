import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../main.dart';
import '../theme.dart';

String _invErr(Object e) {
  final s = '$e';
  if (s.contains('already redeemed')) return 'سبق أن استخدمت كود دعوة';
  if (s.contains('too late')) return 'كود الدعوة يُستخدم خلال 7 أيام من إنشاء الحساب فقط';
  if (s.contains('invalid code')) return 'الكود غير صحيح';
  if (s.contains('own code')) return 'لا يمكنك استخدام كودك أنت';
  if (s.contains('inviter limit')) return 'وصل صاحب الكود للحد الأقصى من الدعوات';
  return friendlyError(e);
}

/// مكافأة الدعوة: شارك كودك (رقم ID) فيحصل كل منكما على 100 جوهرة عند استخدامه.
class InviteRewardScreen extends StatefulWidget {
  const InviteRewardScreen({super.key});
  @override
  State<InviteRewardScreen> createState() => _InviteRewardScreenState();
}

class _InviteRewardScreenState extends State<InviteRewardScreen> {
  Map<String, dynamic>? _s;
  bool _err = false, _busy = false;
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('invite_reward_status');
      if (mounted) setState(() => _s = Map<String, dynamic>.from(r as Map));
    } catch (_) {
      if (mounted) setState(() => _err = true);
    }
  }

  Future<void> _redeem() async {
    final c = _code.text.trim();
    if (c.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final r = await supa.rpc('redeem_invite', params: {'p_code': c});
      final n = (r as Map)['reward'];
      if (mounted) toast(context, 'تمت الإضافة: حصلت على $n جوهرة 🎁');
      _code.clear();
      await _load();
    } catch (e) {
      if (mounted) toast(context, _invErr(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('مكافأة الدعوة', style: TextStyle(fontWeight: FontWeight.w900))),
      body: s == null
          ? Center(child: _err ? TextButton(onPressed: () { setState(() => _err = false); _load(); }, child: const Text('تعذّر التحميل، أعد المحاولة')) : const CircularProgressIndicator(color: C.pink))
          : ListView(padding: const EdgeInsets.all(16), children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFFCE7F3), Color(0xFFFEF3C7)]),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(children: [
                  const Text('🎁', style: TextStyle(fontSize: 46)),
                  const SizedBox(height: 6),
                  const Text('ادعُ صديقاً واربحا معاً', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                  const SizedBox(height: 6),
                  const Text('يحصل كل منكما على 100 جوهرة عندما يُدخل صديقك كودك خلال 7 أيام من إنشاء حسابه (حد أقصى 50 دعوة).',
                      textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF4B5563), height: 1.5, fontSize: 13)),
                  const SizedBox(height: 14),
                  GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: '${s['code']}'));
                      toast(context, 'تم نسخ الكود');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('${s['code']}', textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 22, letterSpacing: 1.5)),
                        const SizedBox(width: 8),
                        const Icon(Icons.copy_rounded, size: 18, color: Color(0xFF6B7280)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: C.pink),
                    onPressed: () => Share.share('انضم إلي في «Hi Arabs» 🎮 وأدخل كود الدعوة ${s['code']} لنحصل كلانا على 100 جوهرة هدية!'),
                    icon: const Icon(Icons.share_rounded),
                    label: const Text('شارك كودك', style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              Center(child: Text('عدد من دعوتهم: ${s['invited']}', style: const TextStyle(fontWeight: FontWeight.w800))),
              const SizedBox(height: 18),
              if (s['redeemed'] == true)
                const Center(child: Text('✓ استخدمت كود دعوة سابقاً', style: TextStyle(color: C.green, fontWeight: FontWeight.w800)))
              else if (s['eligible'] == true) ...[
                const Text('هل دعاك صديق؟ أدخل كوده', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _code,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(hintText: 'كود الصديق', isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(onPressed: _busy ? null : _redeem, child: const Text('تفعيل')),
                ]),
              ] else
                const Center(child: Text('انتهت مهلة إدخال كود دعوة لحسابك (7 أيام)', style: TextStyle(color: Color(0xFF6B7280)))),
            ]),
    );
  }
}
