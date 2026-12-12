import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';
import '../widgets/net_image.dart';

/// مركز الشارات: شارة لكل هدية بثلاث مراحل (10 / 50 / 200 إهداء).
class BadgesScreen extends StatefulWidget {
  const BadgesScreen({super.key});
  @override
  State<BadgesScreen> createState() => _BadgesScreenState();
}

class _BadgesScreenState extends State<BadgesScreen> {
  static const _need = [10, 50, 200];
  static const _names = ['برونزية', 'فضية', 'ذهبية'];
  static const _cols = [Color(0xFFEA580C), Color(0xFF64748B), Color(0xFFF59E0B)];
  List<Map<String, dynamic>>? _rows;
  bool _err = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('badges_overview') as List;
      if (!mounted) return;
      setState(() {
        _rows = r.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _err = false;
      });
    } catch (_) {
      if (mounted) setState(() => _err = true);
    }
  }

  Future<void> _claim(String gift, int tier) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await supa.rpc('claim_badge', params: {'p_gift': gift, 'p_tier': tier});
      if (mounted) toast(context, 'تم الحصول على الشارة ${_names[tier - 1]} 🏅');
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    var total = 0;
    if (rows != null) {
      for (final r in rows) {
        total += ((r['claimed'] as List?)?.length ?? 0);
      }
    }
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(rows == null ? 'مركز الشارات' : 'مركز الشارات ($total)', style: const TextStyle(fontWeight: FontWeight.w800))),
      body: _err
          ? Center(child: TextButton(onPressed: _load, child: const Text('تعذّر التحميل، أعد المحاولة')))
          : rows == null
              ? const Center(child: CircularProgressIndicator(color: C.pink))
              : rows.isEmpty
                  ? const Center(child: Text('لا توجد هدايا بعد', style: TextStyle(color: Color(0xFF6B7280))))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
                      itemCount: rows.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        if (i == 0) {
                          return const Padding(
                            padding: EdgeInsets.only(bottom: 4),
                            child: Text('أهدِ الهدية نفسها 10 و50 و200 مرة لتحصل على شارة برونزية ثم فضية ثم ذهبية لكل هدية.',
                                style: TextStyle(color: Color(0xFF6B7280), height: 1.6, fontSize: 13)),
                          );
                        }
                        return _card(rows[i - 1]);
                      },
                    ),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final sent = (r['sent'] as num?)?.toInt() ?? 0;
    final claimed = ((r['claimed'] as List?) ?? []).map((e) => (e as num).toInt()).toSet();
    final img = r['image_url'] as String?;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFF9FAFB), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE5E7EB))),
      child: Column(children: [
        Row(children: [
          SizedBox(
            width: 44,
            height: 44,
            child: (img != null && img.isNotEmpty)
                ? NetImage(img, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Center(child: Text('${r['emoji'] ?? '🎁'}', style: const TextStyle(fontSize: 28))))
                : Center(child: Text('${r['emoji'] ?? '🎁'}', style: const TextStyle(fontSize: 28))),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text('${r['name']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Color(0xFF1F2937)))),
          Text('أهديت $sent', style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          for (var t = 1; t <= 3; t++)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  color: claimed.contains(t) ? _cols[t - 1].withValues(alpha: 0.14) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: claimed.contains(t) ? _cols[t - 1] : const Color(0xFFE5E7EB)),
                ),
                child: Column(children: [
                  Icon(Icons.military_tech_rounded, color: claimed.contains(t) ? _cols[t - 1] : const Color(0xFFD1D5DB), size: 26),
                  Text(_names[t - 1], style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _cols[t - 1])),
                  const SizedBox(height: 2),
                  if (claimed.contains(t))
                    const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF22C55E))
                  else if (sent >= _need[t - 1])
                    GestureDetector(
                      onTap: () => _claim('${r['gift_id']}', t),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(color: C.pink, borderRadius: BorderRadius.circular(10)),
                        child: const Text('استلام', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                      ),
                    )
                  else
                    Text('$sent/${_need[t - 1]}', style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
                ]),
              ),
            ),
        ]),
      ]),
    );
  }
}
