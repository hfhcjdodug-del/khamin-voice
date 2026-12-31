import 'package:cached_network_image/cached_network_image.dart';
import 'safety.dart';
import '../widgets/net_image.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';

import '../ads.dart';
import '../dlog.dart';
import '../main.dart';
import '../audio.dart';
import '../theme.dart';
import '../gifts.dart';
import 'vip_tools.dart';
import '../honor.dart';
import '../vip.dart';
import '../widgets/family_badges.dart';

class GuessMatchScreen extends StatefulWidget {
  final String matchId;
  const GuessMatchScreen({super.key, required this.matchId});

  @override
  State<GuessMatchScreen> createState() => _GuessMatchScreenState();
}

class _GuessMatchScreenState extends State<GuessMatchScreen> {
  // كائن الصوت (WebRTC) لا يُنشأ مع الشاشة بل بعد ظهورها وبعد إذن المايك، لأنه قد ينهار على بعض الهواتف
  Room? _roomObj;
  Room get _room => _roomObj ??= Room();
  EventsListener<RoomEvent>? _events;
  Timer? _poll;
  final _input = TextEditingController();
  Map<String, dynamic>? _v;
  List<Map<String, dynamic>> _msgs = [];
  final Map<String, Map<String, dynamic>> _profs = {};
  Future<void> _loadProfs() async {
    final ids = _msgs.map((e) => '${e['user_id']}').toSet()..removeWhere((i) => _profs.containsKey(i));
    if (ids.isEmpty) return;
    try {
      final rows = await supa.from('profiles').select(kVipCols).inFilter('id', ids.toList());
      for (final r in rows) { _profs[r['id'] as String] = r; }
      if (mounted) setState(() {});
    } catch (_) {}
  }
  bool _micOn = false;
  bool _speakerOn = true;
  bool _connected = false;
  bool _ended = false;
  Map<String, dynamic> _oppVip = {'level': 0, 'frame': null};
  bool _entranceDone = false;
  List<String> _oppTitles = [];
  bool _following = false;
  final _giftKey = GlobalKey<GiftOverlayState>();
  int _lastGift = -1; // -1 = لم نحدد خط الأساس بعد
  String _voiceNote = 'جاري ربط الصوت...';
  bool _voiceBusy = false;
  int _endHits = 0;
  bool _dup = false;
  static final Set<String> _open = {}; // المباريات المفتوحة حالياً (لمنع فتح نفس المباراة مرتين)

  @override
  void initState() {
    super.initState();
    Blocks.ensure();
    Crumbs.add('match.initState ${widget.matchId}');
    if (_open.contains(widget.matchId)) {
      // شاشة مكررة لنفس المباراة: نغلقها بصمت دون إنهاء المباراة
      _dup = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
      return;
    }
    _open.add(widget.matchId);
    dlog('match_init', widget.matchId);
    Music.stop();
    Crumbs.add('match.music_stopped');
    Future(() async {
      try {
        await supa.rpc('add_xp', params: {'p_kind': 'game'});
      } catch (_) {}
    });
    Crumbs.add('match.refresh_call');
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
    Crumbs.add('match.voice_call');
    _startVoice();
    Crumbs.add('match.initState_done');
  }

  String? _startMsg;

  /// يجلب VIP اللاعبين ويعرض دخولية كل واحد منهما مرة واحدة عند بدء المنافسة
  Future<void> _loadVipAndEnter(String oppId) async {
    if (oppId.isEmpty || _entranceDone) return;
    _entranceDone = true;
    final opp = await vipInfo(oppId);
    final me = await vipInfo(myId);
    if (!mounted) return;
    try {
      final t = await supa.from('user_titles').select('code').eq('user_id', oppId);
      _oppTitles = List<Map<String, dynamic>>.from(t).map((e) => '${e['code']}').toList();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _oppVip = opp);
    for (final u in [opp, me]) {
      if (!mounted) return;
      await showVipEntrance(context,
          level: (u['level'] as int?) ?? 0,
          name: '${u['name']}',
          avatarUrl: u['avatar'] as String?,
          entryCode: u['selEntry'] as String?);
    }
  }


  /// اختيار عشوائي ثابت للاعب الذي يبدأ: يعطي نفس النتيجة عند اللاعبين لأنه يُحسب من رقم المباراة
  String? _pickStarter(Map<String, dynamic> v) {
    final oppId = '${v['opponent_id'] ?? ''}';
    if (oppId.isEmpty) return null;
    final ids = [myId, oppId]..sort();
    final h = widget.matchId.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) & 0x7fffffff);
    final starter = ids[h % 2];
    return starter == myId
        ? '🎲 أنت تبدأ بأول سؤال'
        : '🎲 ${v['opponent_name']} يبدأ بأول سؤال';
  }

  Future<void> _refresh() async {
    if (_ended) return;
    try {
      final r = await supa.rpc('match_view', params: {'p_id': widget.matchId}) as List;
      final m = await supa
          .from('game_messages')
          .select()
          .eq('match_id', widget.matchId)
          .order('id', ascending: false)
          .limit(60);
      if (!mounted) return;
      if (r.isEmpty || r.first['status'] == 'finished') {
        // لا نعتبرها منتهية إلا بعد قراءتين متتاليتين (تجنباً لقراءة عابرة خاطئة)
        if (++_endHits < 2) return;
        _ended = true;
        _poll?.cancel();
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (c) => AlertDialog(
            title: const Text('انتهت المنافسة'),
            content: const Text('غادر أحد اللاعبين أو انتهت الجولة.'),
            actions: [
              FilledButton(onPressed: () => Navigator.pop(c), child: const Text('حسناً')),
            ],
          ),
        );
        if (mounted) Navigator.of(context).pop();
        showRoundEndAd();
        return;
      }
      _endHits = 0;
      _pollGifts();
      final first = _v == null;
      setState(() {
        _v = Map<String, dynamic>.from(r.first as Map);
        _msgs = List<Map<String, dynamic>>.from(m)..removeWhere((x) => Blocks.has(x['user_id']));
        if (first) _startMsg = _pickStarter(_v!);
        _loadProfs();
        if (first) _loadVipAndEnter('${_v!['opponent_id'] ?? ''}');
      });
      if (first && _startMsg != null) {
        Future.delayed(const Duration(seconds: 8), () {
          if (mounted) setState(() => _startMsg = null);
        });
      }
    } catch (_) {}
  }

  Future<void> _pollGifts() async {
    try {
      final g = await supa
          .from('match_gifts')
          .select()
          .eq('match_id', widget.matchId)
          .gt('id', _lastGift < 0 ? 0 : _lastGift)
          .order('id');
      final list = List<Map<String, dynamic>>.from(g);
      for (final x in list) {
        final id = (x['id'] as num).toInt();
        if (id <= _lastGift) continue;
        _lastGift = id;
        // أول جلب: نتجاهل القديم، نشغّل فقط الهدايا خلال آخر 20 ثانية
        final t = DateTime.tryParse('${x['created_at']}');
        final fresh = t == null || DateTime.now().toUtc().difference(t.toUtc()).inSeconds < 20;
        if (fresh) _giftKey.currentState?.play(x);
      }
      if (_lastGift < 0) _lastGift = 0;
    } catch (_) {}
  }

  Future<void> _startVoice({bool manual = false}) async {
    if (_voiceBusy) return;
    if (Crumbs.voiceCrashed && !manual) {
      if (mounted) setState(() => _voiceNote = 'الصوت متوقف لأن التطبيق انهار عند تشغيله سابقاً، اضغط 🔄 للمحاولة');
      return;
    }
    _voiceBusy = true;
    dlog('voice', 'start');
    if (mounted) setState(() => _voiceNote = 'جاري ربط الصوت...');
    // ننتظر حتى تظهر الشاشة كاملة قبل لمس الصوت
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) {
      _voiceBusy = false;
      return;
    }
    final mic = await Permission.microphone.request();
    Crumbs.add('voice.mic ${mic.name}');
    if (!mic.isGranted) {
      _voiceBusy = false;
      if (mounted) setState(() => _voiceNote = 'اسمح للتطبيق باستخدام الميكروفون ثم اضغط 🔄');
      return;
    }
    Crumbs.add('room.create_start');
    _room;
    Crumbs.add('room.create_done');
    Object? last;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final res = await supa.functions.invoke('livekit-token', body: {'game_id': widget.matchId});
        final data = res.data;
        Crumbs.add('voice.token_ok');
        if (data is! Map || data['token'] == null) {
          throw (data is Map ? data['error'] : null) ?? 'لا يوجد توكن';
        }
        if (_events == null) {
          _events = _room.createListener();
          _events!.listen((e) {
            if (e is RoomDisconnectedEvent && mounted) {
              _connected = false;
              _micOn = false;
              setState(() => _voiceNote = 'انقطع الصوت، اضغط زر التحديث 🔄');
            } else if (mounted) {
              setState(() {});
            }
          });
        }
        Crumbs.add('voice.connecting');
        await _room
            .connect(data['url'] as String, data['token'] as String)
            .timeout(const Duration(seconds: 20));
        _connected = true;
        try {
          await Hardware.instance.setSpeakerphoneOn(_speakerOn);
        } catch (_) {}
        dlog('voice', 'connected');
        if (mounted) setState(() => _voiceNote = 'الصوت متصل');
        _voiceBusy = false;
        await _setMic(true);
        return;
      } catch (e) {
        last = e;
        dlog('voice_fail', '$e');
        try {
          await _roomObj?.disconnect();
        } catch (_) {}
        if (!mounted) break;
        await Future.delayed(const Duration(seconds: 2));
      }
    }
    _voiceBusy = false;
    _connected = false;
    if (mounted) {
      final net = '$last'.contains('Socket') || '$last'.contains('Client');
      setState(() => _voiceNote = net
          ? 'لا يوجد اتصال بالإنترنت، اضغط زر التحديث 🔄'
          : 'تعذّر ربط الصوت، اضغط زر التحديث 🔄');
    }
  }

  /// زر تحديث الصوت: يقطع الاتصال الحالي ويعيد الربط والمايك
  Future<void> _reconnectVoice() async {
    if (_voiceBusy) return;
    try {
      await _roomObj?.disconnect();
    } catch (_) {}
    _connected = false;
    _micOn = false;
    Crumbs.voiceCrashed = false;
    if (mounted) setState(() {});
    await _startVoice(manual: true);
  }

  Future<void> _setMic(bool on) async {
    final lp = _roomObj?.localParticipant;
    if (lp == null) return;
    if (on) {
      Crumbs.add('mic.permission_request');
      final st = await Permission.microphone.request();
      Crumbs.add('mic.permission ${st.name}');
      if (!st.isGranted) {
        if (mounted) toast(context, 'يلزم السماح باستخدام الميكروفون');
        return;
      }
    }
    for (var i = 0; i < 2; i++) {
      try {
        await lp.setMicrophoneEnabled(on);
        if (mounted) setState(() => _micOn = on);
        return;
      } catch (_) {
        await Future.delayed(const Duration(milliseconds: 600));
      }
    }
    if (mounted) toast(context, 'تعذّر تشغيل الميكروفون، اضغط زر التحديث 🔄');
  }

  Future<void> _toggleSpeaker() async {
    final next = !_speakerOn;
    try {
      await Hardware.instance.setSpeakerphoneOn(next);
      if (mounted) setState(() => _speakerOn = next);
    } catch (_) {}
  }

  Future<void> _reveal() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('رؤية شخصيتك؟'),
        content: const Text('عند رؤيتها سيعلم خصمك أنك رأيتها.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('أرني')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('reveal_mine', params: {'p_id': widget.matchId});
      await _refresh();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _sendImage() async {
    final lvl = await myVipLevel();
    if (!mounted) return;
    if (lvl < 3) {
      toast(context, 'إرسال الصور متاح من VIP 3');
      return;
    }
    final url = await pickAndUploadChatImage(context);
    if (url == null) return;
    try {
      await supa.from('game_messages').insert({
        'match_id': widget.matchId,
        'user_id': myId,
        'body': '📷 صورة',
        'image_url': url,
      });
      await _refresh();
    } catch (e) {
      if (mounted) toast(context, 'تعذّر الإرسال: ${friendlyError(e)}');
    }
  }

  Future<void> _send() async {
    final t = _input.text.trim();
    if (t.isEmpty) return;
    _input.clear();
    try {
      await supa.from('game_messages').insert({
        'match_id': widget.matchId,
        'user_id': myId,
        'body': t,
      });
      await _refresh();
    } catch (e) {
      if (mounted) toast(context, 'تعذّر الإرسال: ${friendlyError(e)}');
    }
  }

  Future<void> _leave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('الخروج من التحدي؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('البقاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('خروج')),
        ],
      ),
    );
    if (ok != true) return;
    _ended = true;
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _follow() async {
    final id = _v?['opponent_id'];
    if (id == null) return;
    try {
      await supa.rpc('follow_user', params: {'p_id': id});
      if (mounted) setState(() => _following = true);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  void dispose() {
    if (_dup) {
      super.dispose();
      return;
    }
    _open.remove(widget.matchId);
    _poll?.cancel();
    _events?.dispose();
    _input.dispose();
    () async {
      try {
        await supa.rpc('leave_match', params: {'p_id': widget.matchId});
      } catch (_) {}
      try {
        await _roomObj?.disconnect();
      } catch (_) {}
      try {
        await _roomObj?.dispose();
      } catch (_) {}
    }();
    super.dispose();
  }

  Widget _card(String label, Widget child, {Widget? note}) {
    return Expanded(
      child: Column(children: [
        SizedBox(
          height: 34,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, height: 1.2, color: C.inkSoft, fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(height: 6),
        AspectRatio(
          aspectRatio: 0.78,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: C.glassBorder, width: 1.5),
              boxShadow: [BoxShadow(color: C.violet.withValues(alpha: 0.3), blurRadius: 20)],
            ),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        ),
        SizedBox(height: 22, child: note),
      ]),
    );
  }

  Widget _img(String? url) => url == null ? Container(color: C.glass) : _RetryImage(url: url);

  @override
  Widget build(BuildContext context) {
    if (_dup) return const Scaffold(body: SizedBox());
    Crumbs.add('match.build v=${_v != null}');
    final v = _v;
    final revealedMe = v?['reveal_me'] == true;
    // عند ظهور الكيبورد نخفي البطاقات حتى لا تدفع خانة الكتابة خارج الشاشة في الهواتف الصغيرة
    final kb = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          title: Text(v?['category_name'] != null ? 'خمّن الشخصية · ${v!['category_name']}' : 'خمّن الشخصية',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: _leave),
        ),
        body: Stack(children: [
          Positioned.fill(
            child: v == null
            ? const Center(child: CircularProgressIndicator(color: C.pink))
            : Column(children: [
                if (_startMsg != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                    decoration: BoxDecoration(
                      gradient: brandGradient,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(_startMsg!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(children: [
                    SizedBox(
                      width: 76,
                      height: 76,
                      child: Center(
                        child: VipAvatar(
                            name: v['opponent_name'] as String,
                            url: v['opponent_avatar'] as String?,
                            size: 44,
                            vipLevel: (_oppVip['level'] as int?) ?? 0,
                            frameUrl: _oppVip['frame'] as String?,
                            honorPts: (_oppVip['honor'] as int?) ?? 0,
                            selFrame: _oppVip['selFrame'] as String?),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Row(children: [
                          Flexible(
                            child: Text(v['opponent_name'] as String,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          ),
                          if (((_oppVip['level'] as int?) ?? 0) > 0) ...[
                            const SizedBox(width: 6),
                            VipBadge(level: (_oppVip['level'] as int?) ?? 0, height: 24),
                          ],
                        ]),
                        if (_oppTitles.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          TitlesRow(codes: _oppTitles, height: 28),
                        ],
                      ]),
                    ),
                    const SizedBox(width: 8),
                    GradButton(
                      label: _following ? 'تتابعه' : 'متابعة',
                      dense: true,
                      outlined: _following,
                      onPressed: _following ? null : _follow,
                    ),
                  ]),
                ),
                if (!kb)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _card(
                      'الشخصية التي في يدي',
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 400),
                        child: revealedMe
                            ? SizedBox.expand(key: const ValueKey('r'), child: _img(v['my_image'] as String?))
                            : Container(
                                key: const ValueKey('h'),
                                decoration: const BoxDecoration(gradient: brandGradient),
                                alignment: Alignment.center,
                                child: const Icon(Icons.question_mark_rounded, size: 80, color: Colors.white),
                              ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 80, left: 8, right: 8),
                      child: Text('VS',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w900, color: C.pink.withValues(alpha: 0.9))),
                    ),
                    _card(
                      'الشخصية التي في يد خصمك',
                      SizedBox.expand(child: _img(v['opponent_image'] as String?)),
                      note: v['reveal_opp'] == true
                          ? const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Icon(Icons.visibility_rounded, size: 13, color: C.orange),
                              SizedBox(width: 4),
                              Text('خصمك رأى شخصيته', style: TextStyle(fontSize: 11, color: C.orange)),
                            ])
                          : null,
                    ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Row(children: [
                    if (!revealedMe)
                      Expanded(
                        child: GradButton(
                            label: 'رؤية شخصيتي', icon: Icons.visibility_rounded, dense: true, onPressed: _reveal),
                      )
                    else
                      const Expanded(child: SizedBox()),
                    const SizedBox(width: 10),
                    IconButton.filled(
                      onPressed: () => showGiftSheet(context, widget.matchId),
                      style: IconButton.styleFrom(backgroundColor: C.pink, foregroundColor: Colors.white),
                      icon: const Icon(Icons.card_giftcard_rounded),
                    ),
                    const SizedBox(width: 8),
                    _round(_micOn ? Icons.mic_rounded : Icons.mic_off_rounded, _micOn,
                        _connected ? () => _setMic(!_micOn) : null),
                    const SizedBox(width: 8),
                    _round(_speakerOn ? Icons.volume_up_rounded : Icons.volume_off_rounded, _speakerOn,
                        _connected ? _toggleSpeaker : null),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'تحديث الصوت',
                      visualDensity: VisualDensity.compact,
                      onPressed: _voiceBusy ? null : _reconnectVoice,
                      icon: Icon(Icons.sync_rounded, size: 22, color: _connected ? C.inkSoft : C.pink),
                    ),
                  ]),
                ),
                if (!kb) Text(_voiceNote, style: const TextStyle(fontSize: 11, color: C.inkSoft)),
                const Divider(color: C.line),
                Expanded(
                  child: ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: _msgs.length,
                    itemBuilder: (_, i) {
                      final m = _msgs[i];
                      final mine = m['user_id'] == myId;
                      return Align(
                        alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                        child: Column(
                          crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: [
                        _badgesRow(_profs['${m['user_id']}']),
                        Container(
                          margin: const EdgeInsets.symmetric(vertical: 3),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                          decoration: BoxDecoration(
                            gradient: mine ? brandGradient : null,
                            color: mine ? null : C.glass,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: (m['image_url'] as String?) != null
                              ? ChatImage(m['image_url'] as String)
                              : Text(m['body'] as String, style: TextStyle(color: mine ? Colors.white : C.ink)),
                        ),
                          ]),
                      );
                    },
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                    child: Row(children: [
                      IconButton(
                        tooltip: 'صورة (VIP 3)',
                        onPressed: _sendImage,
                        icon: const Icon(Icons.image_rounded, color: C.pink),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _input,
                          maxLength: 300,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                              hintText: 'اكتب سؤالك أو إجابتك...', counterText: ''),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        decoration: const BoxDecoration(gradient: brandGradient, shape: BoxShape.circle),
                        child: IconButton(onPressed: _send, icon: const Icon(Icons.send_rounded, color: Colors.white)),
                      ),
                    ]),
                  ),
                ),
              ]),
          ),
          Positioned.fill(child: GiftOverlay(key: _giftKey)),
        ]),
      ),
    );
  }

  Widget _badgesRow(Map<String, dynamic>? p) {
    if (p == null) return const SizedBox.shrink();
    final h = honorOf((p['honor_pts'] as num?)?.toInt() ?? 0).idx;
    final vip = vipLevelOfRow(p);
    if (h < 0 && vip <= 0 && p['fam_rank'] == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
        if (h >= 0) HonorBadge(idx: h, size: 20),
        if (vip > 0) VipBadge(level: vip, height: 20, wings: false),
        if (p['fam_rank'] != null) FamilyStripFromRow(row: p, height: 22),
      ]),
    );
  }

  Widget _round(IconData i, bool on, VoidCallback? onTap) => IconButton.filled(
        onPressed: onTap,
        style: IconButton.styleFrom(
          backgroundColor: on ? C.green : C.glass,
          foregroundColor: on ? Colors.white : C.ink,
          disabledBackgroundColor: const Color(0xFFF3F4F6),
        ),
        icon: Icon(i),
      );
}

/// صورة بطاقة مع إعادة محاولة تلقائية عند فشل التحميل
class _RetryImage extends StatefulWidget {
  final String url;
  const _RetryImage({required this.url});

  @override
  State<_RetryImage> createState() => _RetryImageState();
}

class _RetryImageState extends State<_RetryImage> {
  int _try = 0;
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _scheduleRetry() {
    if (_t != null || _try >= 6) return;
    _t = Timer(const Duration(seconds: 2), () {
      _t = null;
      if (mounted) setState(() => _try++);
    });
  }

  @override
  Widget build(BuildContext context) {
    final failed = _try >= 6;
    return Image(image: CachedNetworkImageProvider(widget.url),
      key: ValueKey('${widget.url}#$_try'),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) {
        _scheduleRetry();
        return Center(
          child: failed
              ? IconButton(
                  onPressed: () => setState(() => _try = 0),
                  icon: const Icon(Icons.refresh_rounded, color: C.pink, size: 34))
              : const CircularProgressIndicator(color: C.pink),
        );
      },
      loadingBuilder: (c, w, p) =>
          p == null ? w : const Center(child: CircularProgressIndicator(color: C.pink)),
    );
  }
}
