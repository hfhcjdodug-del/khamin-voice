import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../main.dart';
import '../theme.dart';

/// يتحقق من حظر الحساب عند الفتح وكل دقيقة تقريباً وعند العودة للتطبيق،
/// ويعرض شاشة «حسابك محظور» بدل التطبيق.
class BanGate extends StatefulWidget {
  final Widget child;
  const BanGate({super.key, required this.child});

  @override
  State<BanGate> createState() => _BanGateState();
}

class _BanGateState extends State<BanGate> with WidgetsBindingObserver {
  Map<String, dynamic>? _ban;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
    _t = Timer.periodic(const Duration(seconds: 45), (_) => _check());
  }

  @override
  void dispose() {
    _t?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    try {
      final r = await supa.rpc('my_ban');
      final m = r == null ? null : Map<String, dynamic>.from(r as Map);
      if (!mounted) return;
      final changed = (m == null) != (_ban == null) || m?['kind'] != _ban?['kind'];
      if (!changed) return;
      setState(() => _ban = m);
      if (m != null) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (_) {
      // بلا اتصال: لا نغيّر الحالة
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _ban;
    if (b == null) return widget.child;
    return BannedScreen(ban: b, onRecheck: _check);
  }
}

class BannedScreen extends StatelessWidget {
  final Map<String, dynamic> ban;
  final Future<void> Function() onRecheck;
  const BannedScreen({super.key, required this.ban, required this.onRecheck});

  @override
  Widget build(BuildContext context) {
    final global = ban['kind'] == 'global';
    final reason = (ban['reason'] ?? '').toString();
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFF3E0)),
                  child: const Icon(Icons.gpp_bad_rounded, size: 52, color: Color(0xFFFB923C)),
                ),
                const SizedBox(height: 18),
                Text(global ? 'باند عام على حسابك' : 'تم حظر حسابك',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: C.ink)),
                const SizedBox(height: 8),
                Text(
                  global
                      ? 'لا يستطيع فك الباند العام إلا صاحب VIP 6 أو الإدارة.'
                      : 'يمكن لأي صاحب VIP أو للإدارة فك الحظر عن حسابك.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: C.inkSoft, fontSize: 14, height: 1.6),
                ),
                if (reason.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('السبب: $reason',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: C.inkMid, fontSize: 13, fontWeight: FontWeight.w700)),
                ],
                const SizedBox(height: 22),
                const Text('أعطِ رقم الـ ID هذا للشخص الذي سيفك الحظر',
                    style: TextStyle(color: C.inkSoft, fontSize: 12.5)),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: '${ban['num']}'));
                    toast(context, 'تم نسخ الرقم');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    decoration: BoxDecoration(
                      color: C.glass,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: C.line),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('ID: ${ban['num']}',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: C.ink)),
                      const SizedBox(width: 10),
                      const Icon(Icons.copy_rounded, size: 20, color: C.inkSoft),
                    ]),
                  ),
                ),
                const SizedBox(height: 26),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: C.pink, padding: const EdgeInsets.symmetric(vertical: 13)),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('تحقق مرة أخرى', style: TextStyle(fontWeight: FontWeight.w800)),
                    onPressed: () async {
                      await onRecheck();
                      if (context.mounted) toast(context, 'الحساب لا يزال محظوراً');
                    },
                  ),
                ),
                TextButton(
                  onPressed: () => supa.auth.signOut(),
                  child: const Text('تسجيل الخروج', style: TextStyle(color: C.inkSoft)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
