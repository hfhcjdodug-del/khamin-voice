import 'widgets/net_image.dart';
import 'package:flutter/material.dart';

class C {
  static const bg1 = Color(0xFFFFFFFF);
  static const bg2 = Color(0xFFF6F7F9);
  static const violet = Color(0xFFFF3B7F);
  static const pink = Color(0xFFFF6B9D);
  static const cyan = Color(0xFF3B82F6);
  static const green = Color(0xFF34D399);
  static const orange = Color(0xFFFB923C);
  static const glass = Color(0xFFF3F4F6);
  static const glassBorder = Color(0xFFE5E7EB);
  // ألوان التصميم الجديد (من ملف جيمناي)
  static const royalGold = Color(0xFFF5D076);
  static const rose = Color(0xFFFF3B7F);
  static const navCreamTop = Color(0xFFFFFDF7);
  static const navCreamBottom = Color(0xFFFFF7E2);
  static const inkSoft = Color(0xFF6B7280);
  static const ink = Color(0xFF1F2937);
  static const inkMid = Color(0xFF4B5563);
  static const line = Color(0xFFE5E7EB);
  static const iconSoft = Color(0xFFB0B7C3);
}

const brandGradient = LinearGradient(
  colors: [C.violet, C.pink],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// خلفية متدرجة مع توهّج ملوّن
class GradientBg extends StatelessWidget {
  final Widget child;
  const GradientBg({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [C.bg1, C.bg2],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: child,
    );
  }
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: C.glass,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: const BorderSide(color: C.glassBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class GradButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool outlined;
  final bool dense;
  const GradButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.outlined = false,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final h = dense ? 40.0 : 54.0;
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Container(
        height: h,
        decoration: BoxDecoration(
          gradient: outlined ? null : brandGradient,
          borderRadius: BorderRadius.circular(h / 2),
          border: outlined ? Border.all(color: C.line) : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(h / 2),
            onTap: onPressed,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: dense ? 18 : 24),
              child: Row(
                mainAxisSize: dense ? MainAxisSize.min : MainAxisSize.max,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: outlined ? C.ink : Colors.white, size: dense ? 18 : 22),
                    const SizedBox(width: 8),
                  ],
                  Text(label,
                      style: TextStyle(
                          color: outlined ? C.ink : Colors.white,
                          fontSize: dense ? 14 : 16,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  final String name;
  final String? url;
  final double size;
  final bool speaking;
  const Avatar({
    super.key,
    required this.name,
    this.url,
    this.size = 52,
    this.speaking = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = name.trim();
    final initial = t.isEmpty ? '?' : t.characters.first;
    final hue = (t.runes.fold<int>(0, (a, b) => a + b) * 37) % 360;
    final c1 = HSLColor.fromAHSL(1, hue.toDouble(), 0.7, 0.55).toColor();
    final c2 = HSLColor.fromAHSL(1, ((hue + 50) % 360).toDouble(), 0.7, 0.45).toColor();
    final fallback = Container(
      decoration: BoxDecoration(gradient: LinearGradient(colors: [c1, c2])),
      alignment: Alignment.center,
      child: Text(initial,
          style: TextStyle(
              fontSize: size * 0.42, fontWeight: FontWeight.w800, color: Colors.white)),
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: size + 8,
      height: size + 8,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: speaking ? C.green : C.line,
          width: speaking ? 3 : 1.5,
        ),
        boxShadow: speaking
            ? [BoxShadow(color: C.green.withValues(alpha: 0.6), blurRadius: 14)]
            : null,
      ),
      child: ClipOval(
        child: (url == null || url!.isEmpty)
            ? fallback
            : NetImage(url!,
                fit: BoxFit.cover, cacheWidth: (size * 3).round().clamp(64, 512), errorBuilder: (_, __, ___) => fallback),
      ),
    );
  }
}

void toast(BuildContext context, String msg) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF374151),
    ));
}

String friendlyError(Object e) {
  final s = e.toString();
  if (s.contains('seat taken')) return 'المقعد محجوز';
  if (s.contains('host only')) return 'هذا المقعد للمضيف فقط';
  if (s.contains('room locked')) return 'الروم مقفلة 🔒';
  if (s.contains('background locked')) return 'هذه الخلفية مدفوعة، اشترها أولاً';
  if (s.contains('not enough gems') && !s.contains('الجواهر')) return 'جواهرك لا تكفي';
  if (s.contains('bad password')) return 'كلمة السر من 4 إلى 16 حرفاً';
  if (s.contains('update the app')) return 'حدّث التطبيق';
  if (s.contains('sign in to earn gems')) return 'سجّل الدخول بحساب Google أو Facebook لتربح الجواهر';
  if (s.contains('no ad reward')) return 'لم يصل إثبات مشاهدة الإعلان، حاول مرة أخرى';
  if (s.contains('too fast')) return 'انتظر قليلاً قبل الإعلان التالي';
  if (s.contains('ad gems limit')) return 'وصلت الحد اليومي لجواهر الإعلانات';
  if (s.contains('kicked')) return 'تم طردك من هذه الغرفة';
  if (s.contains('not vip')) return 'هذه الميزة لأصحاب VIP فقط';
  final vl = RegExp(r'vip level (\d)').firstMatch(s);
  if (vl != null) return 'تحتاج VIP ${vl.group(1)} أو أعلى';
  if (s.contains('id taken')) return 'هذا الـ ID محجوز، اختر رقماً آخر';
  if (s.contains('already owned')) return 'تملك هذا الإطار بالفعل';
  if (s.contains('not owned')) return 'لا تملك هذا الإطار';
  if (s.contains('too many pending')) return 'لديك 5 إطارات قيد المراجعة، انتظر الرد عليها';
  if (s.contains('bad url') || s.contains('bad type')) return 'ملف غير مقبول';
  if (s.contains('user not found')) return 'لا يوجد مستخدم بهذا الـ ID';
  if (s.contains('not banned')) return 'هذا الحساب غير محظور';
  if (s.contains('global ban')) return 'هذا باند عام ولا يفكه إلا VIP 6';
  if (s.contains('not enough points')) return 'نقاطك لا تكفي (30 نقطة لكل حساب)';
  if (s.contains('cannot ban admin')) return 'لا يمكن حظر مدير';
  if (s.contains('cannot ban self')) return 'لا يمكنك حظر نفسك';
  if (s.contains('owner only')) return 'هذا الإجراء لصاحب الغرفة فقط';
  if (s.contains('not allowed')) return 'لا تملك صلاحية على هذا المستخدم';
  if (s.contains('duplicate key') || s.contains('username_key')) return 'اليوزر مستخدم، جرّب غيره';
  if (s.contains('username_fmt')) return 'اليوزر: 3-20 حرفاً إنكليزياً أو أرقاماً أو _';
  if (s.contains('TimeoutException') || s.contains('Future not completed')) return 'انتهت مهلة الاتصال، حاول مرة أخرى';
  if (s.contains('SocketException') || s.contains('ClientException')) return 'تحقق من اتصال الإنترنت';
  return s.length > 120 ? s.substring(0, 120) : s;
}
