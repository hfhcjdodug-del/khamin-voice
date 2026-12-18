import 'package:flutter/material.dart';

import '../honor.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/family_badges.dart';

/// «قواعد ونظام العائلات»: أقسام قابلة للفتح، وجداولها تُقرأ مباشرة من إعدادات النظام الفعلية.
class FamilyRulesScreen extends StatefulWidget {
  const FamilyRulesScreen({super.key});
  @override
  State<FamilyRulesScreen> createState() => _FamilyRulesScreenState();
}

class _FamilyRulesScreenState extends State<FamilyRulesScreen> {
  List<Map<String, dynamic>>? _levels;
  int _create = 500, _topup = 25, _cool = 24;
  bool _err = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = Map<String, dynamic>.from(await supa.rpc('family_rules') as Map);
      if (!mounted) return;
      setState(() {
        _levels = (r['levels'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _create = (r['create_cost'] as num).toInt();
        _topup = (r['topup_pct'] as num).toInt();
        _cool = (r['cooldown_hours'] as num).toInt();
        _err = false;
      });
    } catch (_) {
      if (mounted) setState(() => _err = true);
    }
  }

  String _n(num v) => fmtNum(v);

  Widget _p(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t, style: const TextStyle(fontSize: 13.5, height: 1.65, color: Color(0xFF374151))),
      );

  Widget _bullets(List<String> items) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final t in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(padding: EdgeInsets.only(top: 7, left: 8), child: Icon(Icons.circle, size: 6, color: C.pink)),
                  Expanded(child: Text(t, style: const TextStyle(fontSize: 13.5, height: 1.6, color: Color(0xFF374151)))),
                ]),
              ),
          ],
        ),
      );

  Widget _table(List<String> heads, List<List<Widget>> rows, {List<int>? flex}) {
    final fl = flex ?? List.filled(heads.length, 1);
    Widget cell(Widget w, int i) => Expanded(flex: fl[i], child: Center(child: w));
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE5E7EB)), borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: const BoxDecoration(color: Color(0xFFF3F4F6), borderRadius: BorderRadius.vertical(top: Radius.circular(11))),
          child: Row(children: [
            for (var i = 0; i < heads.length; i++)
              cell(Text(heads[i], textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5, color: Color(0xFF111827))), i),
          ]),
        ),
        for (var r = 0; r < rows.length; r++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
            decoration: BoxDecoration(
              color: r.isOdd ? const Color(0xFFFAFAFB) : Colors.white,
              border: const Border(top: BorderSide(color: Color(0xFFF0F0F2))),
            ),
            child: Row(children: [for (var i = 0; i < rows[r].length; i++) cell(rows[r][i], i)]),
          ),
      ]),
    );
  }

  Widget _t(String s, {bool bold = false}) =>
      Text(s, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: bold ? FontWeight.w900 : FontWeight.w600, color: const Color(0xFF111827)));

  Widget _lvCell(Map<String, dynamic> l) => Row(mainAxisSize: MainAxisSize.min, children: [
        FamilyLevelBadge(tier: l['tier'] as String, sub: l['sub'] as String, size: 34, animate: false),
        const SizedBox(width: 4),
        Flexible(child: _t('${l['name_ar']}', bold: true)),
      ]);

  Widget _section(int no, String title, List<Widget> children, {bool open = false}) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))],
        ),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: open,
            tilePadding: const EdgeInsets.symmetric(horizontal: 14),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            leading: Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: const BoxDecoration(gradient: brandGradient, shape: BoxShape.circle),
              child: Text('$no', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
            ),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: Color(0xFF111827))),
            children: children,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final lv = _levels;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F7F9),
        appBar: AppBar(title: const Text('قواعد ونظام العائلات', style: TextStyle(fontWeight: FontWeight.w900))),
        body: lv == null
            ? Center(child: _err ? TextButton(onPressed: _load, child: const Text('تعذّر التحميل، أعد المحاولة')) : const CircularProgressIndicator(color: C.pink))
            : ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 30), children: [
                // شريط المستويات السبعة
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final t in famTierNames.keys)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Column(children: [
                          FamilyLevelBadge(tier: t, sub: '1', size: 70, animate: false),
                          Text(famTierNames[t]!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        ]),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                _section(1, 'ما هو مستوى العائلة؟ وكيف تتم ترقيتها؟', [
                  _p('مستوى العائلة يعكس نشاطها وتقدّمها ومساهمات أعضائها. تبدأ كل عائلة من «البرونز I» وتترقّى تلقائياً كلما جمعت نقاطاً كافية للمستوى التالي.'),
                  _p('المستويات بالترتيب: البرونز ← الفضة ← الذهب ← البلاتينيوم ← الماس ← الملك ← الأسطورة. لكل مستوى رتب فرعية I وII وIII، وللأسطورة رتبة رابعة هي X.'),
                  _table(['المستوى', 'النقاط المطلوبة'], [
                    for (final l in lv) [_lvCell(l), _t(_n(l['points_required'] as num), bold: true)],
                  ], flex: const [3, 2]),
                  _p('تظهر نقاط عائلتك وشريط تقدّمها نحو المستوى التالي والنقاط المتبقية في صفحة العائلة. الترقية تحدث فور بلوغ النقاط المطلوبة، وقد تتخطى أكثر من رتبة إن كانت النقاط كبيرة.'),
                ], open: true),
                _section(2, 'قواعد نقاط العائلة', [
                  _p('تُحتسب النقاط تلقائياً من الخادم، ولا يمكن إضافتها يدوياً من التطبيق. مصادر النقاط:'),
                  _bullets([
                    'الهدايا: كل جوهرة يصرفها عضو في إهداء (في الغرف أو في المباريات) = نقطة واحدة للعائلة.',
                    'الشحن: عند اعتماد طلب شحن جواهر لعضو، تُضاف نقاط تعادل $_topup% من جواهر الباقة.',
                  ]),
                  _p('ما لا يُحتسب:'),
                  _bullets([
                    'الطلبات المرفوضة أو الملغاة، ولا أي عملية لم تكتمل.',
                    'أي عملية تتكرر: كل عملية تُسجَّل مرة واحدة فقط مهما تكرر الطلب.',
                    'عند استرداد عملية شحن معتمدة تُخصم نقاطها من العائلة.',
                    'نقاط لا تُمنح لعائلة موقوفة من الإدارة.',
                  ]),
                  _p('مساهمات العضو تبقى مسجّلة في سجل العائلة حتى إن غادرها، ولا تنتقل معه إلى عائلة أخرى. نقاط الأعضاء تُحتسب للعائلة التي كان فيها وقت العملية.'),
                ]),
                _section(3, 'امتيازات كل مستوى', [
                  _p('كلما ارتفع المستوى زادت السعة والصلاحيات:'),
                  _table(['المستوى', 'الأعضاء', 'النواب', 'التميّز'], [
                    for (final l in lv)
                      [
                        _lvCell(l),
                        _t('${l['max_members']}'),
                        _t('${l['max_deputies']}'),
                        _t(l['glow'] == true ? 'توهّج خاص' : 'شارة'),
                      ],
                  ], flex: const [4, 2, 2, 3]),
                  _bullets([
                    'شارة مستوى العائلة (الدرع) تظهر في صفحة العائلة وقوائم العائلات.',
                    'شارة العضو (الشريط) تظهر في الملف الشخصي لكل عضو، وفيها اسم العائلة ورتبتها.',
                    'من مستوى الماس I فما فوق: توهّج متحرك للشارات يميّز العائلات العليا.',
                    'غرفة العائلة الصوتية متاحة لكل المستويات، ويفتحها الرئيس أو نوابه.',
                  ]),
                ]),
                _section(4, 'عدد أفراد العائلة في كل مستوى', [
                  _table(['المستوى', 'الأعضاء (حد أقصى)', 'الرئيس', 'النواب'], [
                    for (final l in lv) [_lvCell(l), _t('${l['max_members']}', bold: true), _t('1'), _t('${l['max_deputies']}')],
                  ], flex: const [4, 3, 2, 2]),
                  _p('إن امتلأت العائلة لا تُقبل طلبات جديدة حتى ترتفع أو يغادر أحد. هذه الأعداد تعدّلها الإدارة وتنعكس هنا فوراً.'),
                ]),
                _section(5, 'ترقية العائلة وتخفيض مستواها', [
                  _p('الترقية: تتم تلقائياً عند بلوغ النقاط المطلوبة للرتبة التالية (انظر القسم 1).'),
                  _p('المحافظة على المستوى: من الفضة I فما فوق، على العائلة أن تجمع حداً أدنى من النقاط كل أسبوع. يبدأ الأسبوع كل اثنين 12:00 صباحاً بتوقيت بغداد.'),
                  _table(['المستوى', 'الحد الأدنى الأسبوعي'], [
                    for (final l in lv) [_lvCell(l), _t((l['weekly_keep'] as num) == 0 ? 'لا يوجد' : _n(l['weekly_keep'] as num), bold: true)],
                  ], flex: const [3, 2]),
                  _bullets([
                    'إن لم تبلغ العائلة الحد الأدنى في أسبوع كامل، تنخفض رتبة واحدة فقط (لا تخفيض عشوائي ولا قفزات).',
                    'بعد التخفيض تبدأ العائلة من منتصف الرتبة الأدنى، فيسهل عليها الصعود مجدداً إن نشطت.',
                    'أسبوع سماح: العائلة التي ارتقت أو انخفضت خلال أسبوع لا تُخفَّض في ذلك الأسبوع.',
                    'مساهمات أي عدد من الأعضاء تُجمع معاً لتحقيق الحد الأسبوعي.',
                    'مستويات البرونز لا تُخفَّض أبداً.',
                    'ما يُحتسب هو نقاط المعاملات الصحيحة فقط (القسم 2)، فلا تلاعب ولا تكرار.',
                  ]),
                ]),
                _section(6, 'شارات ومناصب أعضاء العائلة', [
                  _table(['المنصب / الشارة', 'الشرط', 'الصلاحيات'], [
                    [_t('رئيس العائلة', bold: true), _t('منشئ العائلة أو من نُقلت إليه الرئاسة'), _t('كل الصلاحيات، تعيين النواب، نقل الرئاسة')],
                    [_t('نائب الرئيس', bold: true), _t('يعيّنه الرئيس ضمن حد مستوى العائلة'), _t('قبول الطلبات، الدعوة، طرد الأعضاء العاديين، فتح الغرفة')],
                    [_t('عضو مميز', bold: true), _t('أعلى 3 أعضاء مساهمة في نقاط العائلة'), _t('شارة تمييز في قائمة الأعضاء')],
                    [_t('عضو نشط', bold: true), _t('ساهم بنقاط هذا الأسبوع'), _t('شارة نشاط')],
                    [_t('عضو جديد', bold: true), _t('انضم خلال آخر 7 أيام'), _t('شارة ترحيب')],
                  ], flex: const [2, 3, 3]),
                  _p('شارة العضو في الملف الشخصي مرتبطة بعائلتك الحالية: تتغيّر تلقائياً عند ترقية أو تخفيض عائلتك، وتختفي فور مغادرتك أو إخراجك منها.'),
                ]),
                _section(7, 'مغادرة العائلة وفترة التهدئة', [
                  _bullets([
                    'عند المغادرة تُسحب منك شارة العائلة فوراً ولا تحتفظ بها.',
                    'سجل مساهماتك يبقى ضمن سجل العائلة ولا ينتقل معك.',
                    'بعد المغادرة أو الإخراج تنتظر $_cool ساعة قبل الانضمام لعائلة أخرى أو إنشاء عائلة.',
                    'رئيس العائلة لا يغادر إلا بعد نقل الرئاسة إلى عضو آخر. إن كان وحده تُحذف العائلة عند مغادرته.',
                    'إن حذف رئيس العائلة حسابه وفيها أعضاء، تُنقل الرئاسة تلقائياً لأقدم نائب أو عضو.',
                    'إنشاء عائلة جديدة يكلّف ${_n(_create)} جوهرة.',
                    'للإدارة حق إيقاف العائلات المخالفة، وعندها لا تُقبل طلبات ولا تُحتسب نقاط حتى رفع الإيقاف.',
                  ]),
                ]),
              ]),
      ),
    );
  }
}
