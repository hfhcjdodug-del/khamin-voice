import 'package:flutter/material.dart';

import '../honor.dart';
import '../main.dart';

/// مستوى الثروة (ما أُهدي) ومستوى الجاذبية (ما استُلم) مع شريط التقدم.
class LevelsCard extends StatefulWidget {
  final String userId;
  const LevelsCard({super.key, required this.userId});
  @override
  State<LevelsCard> createState() => _LevelsCardState();
}

class _LevelsCardState extends State<LevelsCard> {
  Map<String, dynamic>? _d;

  @override
  void initState() {
    super.initState();
    supa.rpc('user_levels', params: {'p_uid': widget.userId}).then((r) {
      if (mounted) setState(() => _d = Map<String, dynamic>.from(r as Map));
    }).catchError((_) {});
  }

  Widget _row(String title, IconData icon, Color c, String k) {
    final d = _d!;
    final lv = (d['${k}_lv'] as num).toInt();
    final total = (d['${k}_total'] as num).toInt();
    final from = (d['${k}_from'] as num).toInt();
    final to = (d['${k}_to'] as num).toInt();
    final prog = lv >= 100 ? 1.0 : ((total - from) / (to - from)).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: c.withValues(alpha: 0.14), shape: BoxShape.circle),
          child: Icon(icon, color: c),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1F2937))),
              const Spacer(),
              Text('المستوى $lv', style: TextStyle(fontWeight: FontWeight.w900, color: c)),
            ]),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: prog, minHeight: 7, backgroundColor: const Color(0xFFE5E7EB), color: c),
            ),
            const SizedBox(height: 3),
            Text(lv >= 100 ? 'وصلت للحد الأعلى' : '${fmtNum(total)} / ${fmtNum(to)} 💎', style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_d == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(0, 0, 0, 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(color: const Color(0xFFF9FAFB), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE5E7EB))),
      child: Column(children: [
        _row('مستوى الثروة', Icons.diamond_rounded, const Color(0xFFF59E0B), 'wealth'),
        _row('مستوى الجاذبية', Icons.favorite_rounded, const Color(0xFFEC4899), 'charm'),
      ]),
    );
  }
}
