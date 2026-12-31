import '../flavor.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../main.dart';
import '../media.dart';
import '../theme.dart';
import '../widgets/net_image.dart';
import 'chat_screen.dart';
import 'rooms_tab.dart';

String _mimeOf(String e) => e == 'gif' ? 'image/gif' : (e == 'webp' ? 'image/webp' : (e == 'jpg' || e == 'jpeg' ? 'image/jpeg' : 'image/png'));

/// ================= ID مميز: بطاقتان، يختار المستخدم واحدة =================

Future<void> maybeShowVipIdOffer(BuildContext context, {bool manual = false}) async {
  try {
    final r = Map<String, dynamic>.from(await supa.rpc('vip_id_offer') as Map);
    if (r['state'] == 'offer') {
      if (!context.mounted) return;
      await showDialog<void>(context: context, barrierDismissible: true, builder: (_) => _VipIdOfferDialog(nums: [for (final n in (r['nums'] as List)) (n as num).toInt()]));
    } else if (manual && context.mounted) {
      toast(context, r['state'] == 'chosen' ? 'اخترت رقمك المميز: ${r['num']}' : 'الأرقام المميزة تبدأ من VIP 4');
    }
  } catch (_) {}
}

class _VipIdOfferDialog extends StatefulWidget {
  final List<int> nums;
  const _VipIdOfferDialog({required this.nums});
  @override
  State<_VipIdOfferDialog> createState() => _VipIdOfferDialogState();
}

class _VipIdOfferDialogState extends State<_VipIdOfferDialog> {
  int? _sel;
  bool _agree = false, _busy = false;

  Future<void> _ok() async {
    setState(() => _busy = true);
    try {
      await supa.rpc('vip_id_choose', params: {'p_num': _sel});
      if (mounted) {
        Navigator.pop(context);
        toast(context, 'تم اعتماد الـ ID $_sel ✨');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, e.toString().contains('id taken') ? 'عذراً، أُخذ هذا الرقم للتو. افتح الصفحة لعرض بطاقتين جديدتين' : friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const cols = [
      [Color(0xFF7B4DFF), Color(0xFF4B22C9)],
      [Color(0xFFFF7A9C), Color(0xFFC21E5B)],
    ];
    return Dialog(
      insetPadding: const EdgeInsets.all(18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('مبروك! حصلت على VIP 🎉', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          const Text('اختر بطاقة واحدة فقط، وسيصبح رقمها هو ID حسابك.', textAlign: TextAlign.center, style: TextStyle(color: C.inkSoft, fontSize: 13)),
          const SizedBox(height: 16),
          Row(children: [
            for (var i = 0; i < widget.nums.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _sel = widget.nums[i]),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: cols[i % 2]),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _sel == widget.nums[i] ? const Color(0xFFFFD36B) : Colors.transparent, width: 3),
                      boxShadow: [BoxShadow(color: cols[i % 2][1].withValues(alpha: 0.4), blurRadius: 14, offset: const Offset(0, 6))],
                    ),
                    child: Column(children: [
                      const Text('ID مميز', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800, fontSize: 11)),
                      const SizedBox(height: 6),
                      Text('${widget.nums[i]}', textDirection: TextDirection.ltr, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 2)),
                      const SizedBox(height: 8),
                      Icon(_sel == widget.nums[i] ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: Colors.white),
                    ]),
                  ),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 14),
          InkWell(
            onTap: () => setState(() => _agree = !_agree),
            child: Row(children: [
              Checkbox(value: _agree, onChanged: (v) => setState(() => _agree = v ?? false)),
              const Expanded(child: Text('أوافق: الاختيار نهائي ولا يمكن تغييره، ويزول الرقم المميز عند انتهاء VIP ويعود رقمك الأصلي.', style: TextStyle(fontSize: 12, height: 1.5))),
            ]),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: (_sel == null || !_agree || _busy) ? null : _ok, child: const Text('تأكيد الاختيار', style: TextStyle(fontWeight: FontWeight.w900))),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('لاحقاً')),
        ]),
      ),
    );
  }
}

/// ================= إدارة شؤون العوائل (محادثة + طلب إطار) =================

class FamilySupportChatScreen extends StatefulWidget {
  final String? asAdminForUser;
  final String title;
  const FamilySupportChatScreen({super.key, this.asAdminForUser, this.title = 'إدارة شؤون العوائل'});
  @override
  State<FamilySupportChatScreen> createState() => _FamilySupportChatScreenState();
}

class _FamilySupportChatScreenState extends State<FamilySupportChatScreen> {
  final _input = TextEditingController();
  List<Map<String, dynamic>> _msgs = [];
  Timer? _timer;
  bool _sending = false;

  bool get _admin => widget.asAdminForUser != null;
  String get _uid => widget.asAdminForUser ?? myId;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await supa.from('fam_support').select().eq('user_id', _uid).order('id', ascending: false).limit(200);
      if (!mounted) return;
      setState(() => _msgs = List<Map<String, dynamic>>.from(r));
      if (_admin) {
        if (_msgs.any((m) => m['from_admin'] == false && m['read_by_admin'] == false)) await supa.rpc('admin_fam_support_mark_read', params: {'p_user': _uid});
      } else if (_msgs.any((m) => m['from_admin'] == true && m['read_by_user'] == false)) {
        await supa.rpc('fam_support_mark_read');
      }
    } catch (_) {}
  }

  Future<void> _send() async {
    final t = _input.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      if (_admin) {
        await supa.rpc('admin_fam_support_reply', params: {'p_user': _uid, 'p_body': t});
      } else {
        await supa.rpc('fam_support_send', params: {'p_body': t});
      }
      _input.clear();
      await _load();
    } catch (e) {
      if (mounted) toast(context, e.toString().contains('no family') ? 'يجب أن تكون في عائلة' : 'تعذّر الإرسال: ${friendlyError(e)}');
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F4FF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
        actions: [
          if (!_admin)
            TextButton.icon(
              onPressed: () async {
                final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => const _FrameRequestSheet());
                if (ok == true) _load();
              },
              icon: const Icon(Icons.filter_frames_rounded, size: 18),
              label: const Text('طلب إطار', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: _msgs.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Text('تواصل مع إدارة شؤون العوائل هنا. اضغط «طلب إطار» لطلب إطار خاص بأفراد عائلتك.',
                        textAlign: TextAlign.center, style: TextStyle(color: C.inkSoft, height: 1.7)),
                  ),
                )
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: _msgs.length,
                  itemBuilder: (_, i) {
                    final m = _msgs[i];
                    final fromAdmin = m['from_admin'] == true;
                    final mine = _admin ? fromAdmin : !fromAdmin;
                    final img = m['img_url'] as String?;
                    return Align(
                      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                        decoration: BoxDecoration(
                          gradient: mine ? brandGradient : null,
                          color: mine ? null : Colors.white,
                          border: mine ? null : Border.all(color: C.line),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (img != null && img.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: ClipRRect(borderRadius: BorderRadius.circular(12), child: NetImage(img, width: 180, height: 140, fit: BoxFit.cover)),
                            ),
                          Text('${m['body']}', style: TextStyle(fontSize: 14.5, height: 1.5, color: mine ? Colors.white : C.ink)),
                        ]),
                      ),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(children: [
              Expanded(child: TextField(controller: _input, maxLength: 1000, onSubmitted: (_) => _send(), decoration: const InputDecoration(hintText: 'اكتب رسالة...', counterText: ''))),
              const SizedBox(width: 8),
              Container(
                decoration: const BoxDecoration(gradient: brandGradient, shape: BoxShape.circle),
                child: IconButton(onPressed: _sending ? null : _send, icon: const Icon(Icons.send_rounded, color: Colors.white)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _FrameRequestSheet extends StatefulWidget {
  const _FrameRequestSheet();
  @override
  State<_FrameRequestSheet> createState() => _FrameRequestSheetState();
}

class _FrameRequestSheetState extends State<_FrameRequestSheet> {
  String _type = 'anim';
  final _desc = TextEditingController();
  Map<String, int> _prices = {'static': 1500, 'glow': 3000, 'anim': 5000};
  Map<String, dynamic>? _fam;
  Uint8List? _bytes;
  String _ext = 'png';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final p = await supa.from('family_frame_prices').select();
      final f = await supa.from('families').select('id, name').eq('owner_id', myId).maybeSingle();
      if (!mounted) return;
      setState(() {
        for (final r in p) {
          _prices[r['ftype'] as String] = (r['price'] as num).toInt();
        }
        _fam = f == null ? null : Map<String, dynamic>.from(f);
      });
    } catch (_) {}
  }

  Future<void> _pick() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'gif'], withData: true);
    if (r == null || r.files.isEmpty || r.files.first.bytes == null) return;
    final f = r.files.first;
    if (f.bytes!.length > 3 * 1024 * 1024) {
      if (mounted) toast(context, 'الحد الأقصى 3 ميغا');
      return;
    }
    setState(() {
      _bytes = f.bytes;
      _ext = extOf(f.name, ['png', 'jpg', 'jpeg', 'webp', 'gif'], 'png');
    });
  }

  Future<void> _send() async {
    if (_fam == null) return toast(context, 'طلب الإطار لصاحب العائلة فقط');
    if (_desc.text.trim().isEmpty) return toast(context, 'اكتب وصف الإطار');
    setState(() => _busy = true);
    try {
      String? url;
      if (_bytes != null) url = await uploadMedia(bucket: 'avatars', folder: '$myId/famreq', bytes: _bytes!, ext: _ext, contentType: _mimeOf(_ext));
      await supa.rpc('fam_frame_request', params: {'p_type': _type, 'p_desc': _desc.text.trim(), 'p_img': url});
      if (mounted) {
        toast(context, 'تم إرسال الطلب، بانتظار رد الإدارة');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        final s = e.toString();
        toast(context, s.contains('not enough gems') ? 'رصيدك من الماسات لا يكفي' : s.contains('not family owner') ? 'طلب الإطار لصاحب العائلة فقط' : friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const names = {'static': 'ثابت', 'glow': 'لامع', 'anim': 'متحرك'};
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('طلب إطار للعائلة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(_fam == null ? 'هذه الخدمة لصاحب العائلة فقط' : 'العائلة: ${_fam!['name']}', style: const TextStyle(color: C.inkSoft, fontSize: 12.5)),
          const SizedBox(height: 12),
          const Text('نوع الإطار', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 6),
          Row(children: [
            for (final e in names.entries) ...[
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _type = e.key),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: _type == e.key ? C.pink : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _type == e.key ? C.pink : C.line),
                    ),
                    child: Column(children: [
                      Text(e.value, style: TextStyle(fontWeight: FontWeight.w900, color: _type == e.key ? Colors.white : C.ink)),
                      Text('${_prices[e.key]} 💎', style: TextStyle(fontSize: 11.5, color: _type == e.key ? Colors.white : C.inkSoft)),
                    ]),
                  ),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 12),
          TextField(controller: _desc, maxLines: 3, maxLength: 600, decoration: const InputDecoration(labelText: 'وصف الإطار', floatingLabelBehavior: FloatingLabelBehavior.always, hintText: 'اكتب الشكل الذي تريده…')),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.image_outlined),
            label: Text(_bytes == null ? 'إرفاق صورة توضّح الشكل' : 'تم اختيار صورة ✓'),
          ),
          const SizedBox(height: 10),
          Text('يُخصم السعر من رصيدك عند الإرسال، ويُرجَع كاملاً إذا لم يُنفَّذ الطلب.', style: const TextStyle(color: C.inkSoft, fontSize: 12)),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : _send, child: const Text('إرسال الطلب', style: TextStyle(fontWeight: FontWeight.w900)))),
        ]),
      ),
    );
  }
}

/// ================= أخبار العائلة =================

class FamilyNewsScreen extends StatefulWidget {
  const FamilyNewsScreen({super.key});
  @override
  State<FamilyNewsScreen> createState() => _FamilyNewsScreenState();
}

class _FamilyNewsScreenState extends State<FamilyNewsScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('family_news') as List;
      if (mounted) setState(() => _rows = [for (final e in r) Map<String, dynamic>.from(e as Map)]);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F4FF),
      appBar: AppBar(title: const Text('العائلة', style: TextStyle(fontWeight: FontWeight.w900))),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : _rows.isEmpty
              ? const Center(child: Text('هنا تظهر أخبار عائلتك: الإطارات ودعوات الغرفة', style: TextStyle(color: C.inkSoft)))
              : ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: _rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final e = _rows[i];
                    final d = Map<String, dynamic>.from((e['detail'] as Map?) ?? {});
                    final isFrame = e['kind'] == 'frame';
                    if (e['kind'] == 'created') {
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line)),
                        child: const Row(children: [
                          Icon(Icons.shield_rounded, color: Color(0xFF6D4AE0)),
                          SizedBox(width: 8),
                          Expanded(child: Text('تم إنشاء العائلة، أهلاً بكم 🎉', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5))),
                        ]),
                      );
                    }
                    final rid = d['room_id'] as String?;
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(isFrame ? Icons.filter_frames_rounded : Icons.campaign_rounded, color: isFrame ? const Color(0xFF12A57F) : C.pink),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(isFrame ? 'حصلت عائلتك على إطار جديد 🎉' : '${e['actor_name'] ?? 'الإدارة'} يدعوكم لغرفة العائلة',
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
                          ),
                        ]),
                        const SizedBox(height: 6),
                        Text(isFrame ? 'إطار «${d['name'] ?? ''}» وصلك، تجده في «مظهري» وتقدر تفعّله الآن.' : 'الغرفة مفتوحة الآن، تعالوا!',
                            style: const TextStyle(color: C.inkMid, height: 1.5, fontSize: 13)),
                        if (!isFrame && rid != null)
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(onPressed: () async {
                              final row = await supa.from('rooms').select().eq('id', rid).maybeSingle();
                              if (row == null) {
                                if (context.mounted) toast(context, 'الغرفة مغلقة الآن');
                                return;
                              }
                              if (context.mounted) openRoom(context, Map<String, dynamic>.from(row));
                            }, child: const Text('دخول الغرفة', style: TextStyle(fontWeight: FontWeight.w900))),
                          ),
                      ]),
                    );
                  },
                ),
    );
  }
}

/// ================= لوحة المدير: شؤون العوائل =================

class FamilyAffairsAdminTab extends StatefulWidget {
  const FamilyAffairsAdminTab({super.key});
  @override
  State<FamilyAffairsAdminTab> createState() => _FamilyAffairsAdminTabState();
}

class _FamilyAffairsAdminTabState extends State<FamilyAffairsAdminTab> {
  List<Map<String, dynamic>> _reqs = [];
  List<Map<String, dynamic>> _chats = [];
  List<Map<String, dynamic>> _prices = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final a = await supa.rpc('admin_frame_requests', params: {'p_status': 'pending'}) as List;
      final b = await supa.rpc('admin_fam_support_list') as List;
      final c = await supa.from('family_frame_prices').select().order('price');
      if (!mounted) return;
      setState(() {
        _reqs = [for (final e in a) Map<String, dynamic>.from(e as Map)];
        _chats = [for (final e in b) Map<String, dynamic>.from(e as Map)];
        _prices = List<Map<String, dynamic>>.from(c);
      });
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _upload(Map<String, dynamic> r) async {
    final name = TextEditingController(text: 'إطار ${r['family_name']}');
    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['png', 'webp', 'gif'], withData: true);
    if (res == null || res.files.isEmpty || res.files.first.bytes == null) {
      name.dispose();
      return;
    }
    final f = res.files.first;
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('رفع الإطار للعائلة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('العائلة: ${r['family_name']} · ${r['members']} فرد'),
          const SizedBox(height: 8),
          TextField(controller: name, maxLength: 30, decoration: const InputDecoration(labelText: 'اسم الإطار')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('رفع')),
        ],
      ),
    );
    final nm = name.text.trim();
    name.dispose();
    if (ok != true) return;
    try {
      final ext = extOf(f.name, ['png', 'webp', 'gif'], 'png');
      final url = await uploadMedia(bucket: 'avatars', folder: '$myId/frames', bytes: f.bytes!, ext: ext, contentType: _mimeOf(ext));
      final n = await supa.rpc('admin_upload_family_frame', params: {'p_request': r['id'], 'p_name': nm, 'p_url': url});
      if (mounted) toast(context, 'وصل الإطار إلى $n من أفراد العائلة');
      _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _reject(Map<String, dynamic> r) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('رفض الطلب وإرجاع الماسات'),
        content: TextField(controller: reason, decoration: const InputDecoration(labelText: 'السبب (اختياري)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('رفض')),
        ],
      ),
    );
    final why = reason.text.trim();
    reason.dispose();
    if (ok != true) return;
    try {
      await supa.rpc('admin_reject_frame_request', params: {'p_request': r['id'], 'p_reason': why});
      _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _editPrice(Map<String, dynamic> p) async {
    final c = TextEditingController(text: '${p['price']}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('سعر الإطار ${_tn(p['ftype'] as String)}'),
        content: TextField(controller: c, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر بالماسات')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('حفظ')),
        ],
      ),
    );
    final v = int.tryParse(c.text.trim());
    c.dispose();
    if (ok != true || v == null || v < 0) return;
    await supa.from('family_frame_prices').update({'price': v}).eq('ftype', p['ftype']);
    _load();
  }

  String _tn(String t) => t == 'static' ? 'ثابت' : (t == 'glow' ? 'لامع' : 'متحرك');

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.all(14), children: [
      const Text('أسعار الإطارات', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
      Wrap(spacing: 8, children: [
        for (final p in _prices) ActionChip(label: Text('${_tn(p['ftype'] as String)}: ${p['price']} 💎'), onPressed: () => _editPrice(p)),
      ]),
      const SizedBox(height: 14),
      Text('طلبات الإطارات المعلّقة (${_reqs.length})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
      if (_reqs.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('لا طلبات', style: TextStyle(color: Colors.black54))),
      for (final r in _reqs)
        Card(
          margin: const EdgeInsets.only(top: 8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${r['family_name']} · ${r['members']} فرد · ${_tn(r['ftype'] as String)} · ${r['price']} 💎', style: const TextStyle(fontWeight: FontWeight.w900)),
              Text('الطالب: ${r['user_name']}', style: const TextStyle(fontSize: 12.5, color: Colors.black54)),
              const SizedBox(height: 6),
              Text('${r['description']}', style: const TextStyle(height: 1.5)),
              if ((r['image_url'] as String?)?.isNotEmpty == true)
                Padding(padding: const EdgeInsets.only(top: 8), child: ClipRRect(borderRadius: BorderRadius.circular(10), child: NetImage(r['image_url'] as String, height: 150, fit: BoxFit.cover))),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: FilledButton.icon(onPressed: () => _upload(r), icon: const Icon(Icons.upload_rounded), label: const Text('رفع إطار للعائلة'))),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: () => _reject(r), child: const Text('رفض')),
                IconButton(
                  tooltip: 'محادثة',
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FamilySupportChatScreen(asAdminForUser: r['user_id'] as String, title: '${r['user_name']}'))),
                  icon: const Icon(Icons.chat_rounded),
                ),
              ]),
            ]),
          ),
        ),
      const SizedBox(height: 16),
      const Text('المحادثات', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
      for (final c in _chats)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text('${c['last_body']}', maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: (c['unread'] as num) > 0 ? CircleAvatar(radius: 11, backgroundColor: Colors.red, child: Text('${c['unread']}', style: const TextStyle(fontSize: 11, color: Colors.white))) : null,
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => FamilySupportChatScreen(asAdminForUser: c['user_id'] as String, title: '${c['name']}')));
            _load();
          },
        ),
    ]);
  }
}

/// ================= وكيل الماسة =================

class AgentsScreen extends StatefulWidget {
  const AgentsScreen({super.key});
  @override
  State<AgentsScreen> createState() => _AgentsScreenState();
}

class _AgentsScreenState extends State<AgentsScreen> {
  List<Map<String, dynamic>> _agents = [];
  bool _loading = true, _isAgent = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('agent_list') as List;
      _isAgent = await supa.rpc('is_agent') == true;
      if (mounted) setState(() => _agents = [for (final e in r) Map<String, dynamic>.from(e as Map)]);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Widget _agentCard(Map<String, dynamic> a) {
    final contact = (a['contact'] as String?)?.trim() ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line)),
      child: Column(children: [
        Row(children: [
          Avatar(name: '${a['name']}', url: a['avatar_url'] as String?, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${a['name']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              Text('ID ${a['num']} · وكيل معتمد', style: const TextStyle(color: C.inkSoft, fontSize: 12)),
            ]),
          ),
          FilledButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(peerId: a['user_id'] as String, peerName: '${a['name']}', peerAvatar: a['avatar_url'] as String?))),
            child: const Text('مراسلة'),
          ),
        ]),
        if (contact.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: const Color(0xFFF2FBF8), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              const Icon(Icons.chat_rounded, size: 16, color: Color(0xFF12A57F)),
              const SizedBox(width: 6),
              Expanded(child: Text(contact, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: contact));
                  toast(context, 'تم النسخ');
                },
                child: const Icon(Icons.copy_rounded, size: 18, color: C.inkSoft),
              ),
            ]),
          ),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kPlay) return Scaffold(appBar: AppBar(), body: const Center(child: Text('غير متاح في هذه النسخة')));
    String? lastCountry;
    final items = <Widget>[];
    for (final a in _agents) {
      final c = ((a['country'] as String?) ?? '').trim();
      if (c != lastCountry) {
        lastCountry = c;
        items.add(Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Text(c.isEmpty ? 'وكلاء' : 'وكلاء $c', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Color(0xFF12A57F))),
        ));
      }
      items.add(_agentCard(a));
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF2FBF8),
      appBar: AppBar(title: const Text('وكيل الماسة', style: TextStyle(fontWeight: FontWeight.w900))),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.pink))
          : ListView(padding: const EdgeInsets.all(16), children: [
              const Text('اشحن ماساتك عبر وكيل معتمد في بلدك: تواصل معه وادفع له بالطريقة المتفق عليها، وسيشحن حسابك مباشرة.', style: TextStyle(color: C.inkMid, height: 1.6)),
              const SizedBox(height: 12),
              if (_isAgent)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF12A57F)),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AgentPanelScreen())),
                    icon: const Icon(Icons.bolt_rounded),
                    label: const Text('لوحة الوكيل: شحن الماسات', style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
              if (_agents.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('لا يوجد وكلاء حالياً', style: TextStyle(color: C.inkSoft)))),
              ...items,
            ]),
    );
  }
}

class AgentPanelScreen extends StatefulWidget {
  const AgentPanelScreen({super.key});
  @override
  State<AgentPanelScreen> createState() => _AgentPanelScreenState();
}

class _AgentPanelScreenState extends State<AgentPanelScreen> {
  final _id = TextEditingController();
  final _amount = TextEditingController();
  bool _busy = false;
  int _balance = 0, _total = 0;

  @override
  void initState() {
    super.initState();
    _info();
  }

  Future<void> _info() async {
    try {
      final m = Map<String, dynamic>.from(await supa.rpc('agent_my_info') as Map);
      if (mounted) {
        setState(() {
          _balance = (m['balance'] as num?)?.toInt() ?? 0;
          _total = (m['charged_total'] as num?)?.toInt() ?? 0;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _id.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final n = int.tryParse(_id.text.trim());
    final a = int.tryParse(_amount.text.trim());
    if (n == null || a == null || a < 1) return toast(context, 'أدخل ID وعدد ماسات صحيحين');
    if (a > _balance) return toast(context, 'رصيدك غير كافٍ، رصيدك الحالي $_balance');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تأكيد الشحن'),
        content: Text('شحن $a ماسة إلى الحساب ID $n؟ يُخصم من رصيدك.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('شحن')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final name = await supa.rpc('agent_charge', params: {'p_num': n, 'p_amount': a});
      if (mounted) {
        toast(context, 'تم شحن $a ماسة إلى $name ✅');
        _amount.clear();
      }
      await _info();
    } catch (e) {
      final s = e.toString();
      if (mounted) {
        toast(context, s.contains('user not found') ? 'لا يوجد حساب بهذا الـ ID' : s.contains('agent balance low') ? 'رصيدك غير كافٍ' : s.contains('not agent') ? 'لست وكيلاً' : friendlyError(e));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (kPlay) return Scaffold(appBar: AppBar(), body: const Center(child: Text('غير متاح في هذه النسخة')));
    return Scaffold(
      appBar: AppBar(title: const Text('لوحة الوكيل', style: TextStyle(fontWeight: FontWeight.w900))),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF12A57F), Color(0xFF0E7C61)]), borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('رصيدك للشحن', style: TextStyle(color: Colors.white70, fontSize: 12.5)),
                Text('$_balance ماسة', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              const Text('إجمالي ما شحنته', style: TextStyle(color: Colors.white70, fontSize: 11.5)),
              Text('$_total', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        TextField(controller: _id, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ID المستخدم', floatingLabelBehavior: FloatingLabelBehavior.always)),
        const SizedBox(height: 12),
        TextField(controller: _amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عدد الماسات', floatingLabelBehavior: FloatingLabelBehavior.always)),
        const SizedBox(height: 18),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF12A57F), padding: const EdgeInsets.symmetric(vertical: 14)),
          onPressed: _busy ? null : _go,
          child: const Text('شحن الماسات', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ),
        const SizedBox(height: 10),
        const Text('كل شحن يُخصم من رصيدك ويُسجَّل باسمك لدى الإدارة. لزيادة رصيدك تواصل مع الإدارة.', textAlign: TextAlign.center, style: TextStyle(color: C.inkSoft, fontSize: 12)),
      ]),
    );
  }
}

class AgentsAdminTab extends StatefulWidget {
  const AgentsAdminTab({super.key});
  @override
  State<AgentsAdminTab> createState() => _AgentsAdminTabState();
}

class _AgentsAdminTabState extends State<AgentsAdminTab> {
  final _id = TextEditingController();
  final _country = TextEditingController();
  final _contact = TextEditingController();
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _id.dispose();
    _country.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('admin_agent_list') as List;
      if (mounted) setState(() => _rows = [for (final e in r) Map<String, dynamic>.from(e as Map)]);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _set(int num, bool on, {String? country, String? contact}) async {
    try {
      final n = await supa.rpc('admin_set_agent', params: {'p_num': num, 'p_active': on, 'p_country': country, 'p_contact': contact});
      if (mounted) toast(context, on ? 'أصبح $n وكيلاً' : 'أُلغيت وكالة $n');
      _id.clear();
      _country.clear();
      _contact.clear();
      _load();
    } catch (e) {
      if (mounted) toast(context, e.toString().contains('user not found') ? 'لا يوجد حساب بهذا الـ ID' : friendlyError(e));
    }
  }

  Future<void> _credit(Map<String, dynamic> a) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('رصيد ${a['name']}'),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(signed: true), decoration: const InputDecoration(labelText: 'مبلغ الماسات (سالب للسحب)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تنفيذ')),
        ],
      ),
    );
    final v = int.tryParse(c.text.trim());
    if (ok != true || v == null || v == 0) return;
    try {
      final b = await supa.rpc('admin_agent_credit', params: {'p_num': a['num'], 'p_amount': v});
      if (mounted) toast(context, 'رصيد الوكيل الآن $b');
      _load();
    } catch (e) {
      if (mounted) toast(context, e.toString().contains('negative') ? 'الرصيد لا يكفي للسحب' : friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(14), children: [
      const Text('الوكيل يشحن للمستخدمين من رصيده فقط ولا يملك أي صلاحية مدير. أنت تضيف الرصيد للوكيل (بعد أن يدفع لك)، وكل عملية مسجلة.', style: TextStyle(fontSize: 12.5, color: Colors.black54, height: 1.5)),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: TextField(controller: _id, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ID الحساب'))),
        const SizedBox(width: 8),
        Expanded(child: TextField(controller: _country, decoration: const InputDecoration(labelText: 'الدولة'))),
      ]),
      TextField(controller: _contact, decoration: const InputDecoration(labelText: 'وسيلة التواصل (واتساب/تليجرام)')),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: () {
          final n = int.tryParse(_id.text.trim());
          if (n != null) _set(n, true, country: _country.text, contact: _contact.text);
        },
        child: const Text('تعيين / تحديث وكيل'),
      ),
      const SizedBox(height: 14),
      for (final a in _rows)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${a['name']}  ·  ID ${a['num']}', style: const TextStyle(fontWeight: FontWeight.w900))),
                Text(a['active'] == true ? 'فعّال' : 'ملغى', style: TextStyle(color: a['active'] == true ? const Color(0xFF12A57F) : Colors.red, fontWeight: FontWeight.w800, fontSize: 12)),
              ]),
              Text('${a['country'] ?? 'بلا دولة'} · ${a['contact'] ?? 'بلا تواصل'}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
              Text('الرصيد: ${a['balance']}   ·   شحن إجمالاً: ${a['total_charged']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              Row(children: [
                TextButton(onPressed: () => _credit(a), child: const Text('إضافة/سحب رصيد')),
                TextButton(
                  onPressed: () => _set((a['num'] as num).toInt(), a['active'] != true),
                  child: Text(a['active'] == true ? 'إلغاء الوكالة' : 'تفعيل', style: TextStyle(color: a['active'] == true ? Colors.red : const Color(0xFF12A57F))),
                ),
              ]),
            ]),
          ),
        ),
    ]);
  }
}
