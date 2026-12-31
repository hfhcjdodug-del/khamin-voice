import 'safety.dart';
import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';
import '../push.dart';
import 'profile_actions.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Widget _row(BuildContext c, IconData i, String t, {String? sub, VoidCallback? onTap, Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Icon(i, color: color ?? C.violet),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
              if (sub != null)
                Text(sub, style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12)),
            ]),
          ),
          if (onTap != null) const Icon(Icons.chevron_left_rounded, color: Color(0xFFB0B7C3)),
        ]),
      ),
    );
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
      );

  Future<void> _signOut(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تسجيل الخروج؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('خروج')),
        ],
      ),
    );
    if (ok == true) {
      if (context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
      await supa.auth.signOut();
    }
  }

  /// Removes the user's uploaded files (avatars, chat images, songs) best-effort.
  Future<void> _removeMyFiles(String uid) async {
    for (final bucket in const ['avatars', 'game-media', 'songs']) {
      try {
        final st = supa.storage.from(bucket);
        final top = await st.list(path: uid);
        final paths = <String>[];
        for (final f in top) {
          if (f.id == null) {
            // sub-folder
            final sub = await st.list(path: '$uid/${f.name}');
            for (final g in sub) {
              if (g.id != null) paths.add('$uid/${f.name}/${g.name}');
            }
          } else {
            paths.add('$uid/${f.name}');
          }
        }
        if (paths.isNotEmpty) await st.remove(paths);
      } catch (_) {}
    }
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف الحساب نهائياً؟'),
        content: const Text(
            'سيتم حذف حسابك وملفك الشخصي ورسائلك وصورك وأغراضك ورصيدك والغرف التي تملكها، ولا يمكن التراجع عن ذلك.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD32F2F)),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final uid = supa.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await _removeMyFiles(uid);
      await supa.rpc('delete_my_account');
    } catch (e) {
      if (!context.mounted) return;
      final msg = e.toString().contains('admin_cannot_delete')
          ? 'لا يمكن حذف حساب مدير التطبيق من هنا'
          : 'تعذر حذف الحساب الآن، حاول لاحقاً';
      toast(context, msg);
      return;
    }
    if (context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
    try {
      await supa.auth.signOut();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final user = supa.auth.currentUser;
    final provider = (user?.appMetadata['provider'] ?? 'غير معروف').toString();
    final isGuest = user?.isAnonymous == true;
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات', style: TextStyle(fontWeight: FontWeight.w800))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
        _title('الحساب'),
        _row(context, Icons.photo_camera_rounded, 'تغيير الصورة الشخصية',
            onTap: () => changeAvatar(context)),
        _row(context, Icons.image_rounded, 'تغيير صورة الغلاف',
            onTap: () => changeCover(context)),
        _row(context, Icons.security_rounded, 'الحساب والأمان',
            sub: isGuest ? 'دخول كضيف' : 'مسجّل عبر $provider',
            onTap: () => showDialog<void>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('الحساب والأمان'),
                    content: Text(isGuest
                        ? 'أنت داخل كضيف. إذا سجّلت خروجك قد تفقد حسابك. سجّل بحساب Google أو Facebook للاحتفاظ به.'
                        : 'تسجيل الدخول عبر $provider.\nلا نخزّن كلمة سر لحسابك في التطبيق.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c), child: const Text('حسناً'))
                    ],
                  ),
                )),
        _title('التطبيق'),
        _row(context, Icons.notifications_rounded, 'إشعارات التطبيق',
            sub: 'إعلانات وتحديثات من الإدارة',
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const NoticesScreen()))),
        _row(context, Icons.lock_rounded, 'سياسة الخصوصية', onTap: () => openDoc(kPrivacyUrl)),
        _row(context, Icons.child_care_rounded, 'سلامة الأطفال', onTap: () => openDoc(kChildSafetyUrl)),
        _row(context, Icons.do_not_disturb_on_rounded, 'المحظورون',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BlockedScreen()))),
        _row(context, Icons.language_rounded, 'اللغة', sub: 'العربية'),
        _row(context, Icons.headset_mic_rounded, 'المساعدة', sub: 'قريباً'),
        _row(context, Icons.info_rounded, 'حول التطبيق',
            onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'Hi Arabs',
                  applicationVersion: '1.0.0',
                  children: const [
                    Text(
                        'دردشة صوتية وألعاب ومشاهدة أفلام مع الأصدقاء.\n\nThis product uses the TMDB API but is not endorsed or certified by TMDB.'),
                  ],
                )),
        const SizedBox(height: 16),
        _row(context, Icons.logout_rounded, 'تسجيل الخروج',
            color: const Color(0xFFFF6B6B), onTap: () => _signOut(context)),
        _row(context, Icons.delete_forever_rounded, 'حذف حسابي',
            sub: 'حذف نهائي للحساب وكل بياناتك',
            color: const Color(0xFFD32F2F), onTap: () => _deleteAccount(context)),
      ]),
    );
  }
}
