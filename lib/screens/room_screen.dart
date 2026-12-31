import 'package:cached_network_image/cached_network_image.dart';
import 'safety.dart';
import '../flavor.dart';
import '../rocket.dart';
import '../widgets/net_image.dart';
import 'ludo_screen.dart';
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'farm_screen.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';

import '../audio.dart';
import '../gift_image.dart';
import '../gift_stage.dart';
import '../emoji_stage.dart';
import '../gift_sound.dart';
import '../celebrate.dart';
import '../level.dart';
import '../main.dart';
import '../media.dart';
import '../room_look.dart';
import '../shop_screen.dart';
import '../songs.dart';
import '../theme.dart';
import '../widgets/trend_frame.dart';
import 'chat_screen.dart';
import '../active_room.dart';
import '../honor.dart';
import '../widgets/family_badges.dart';
import '../widgets/vip_name_badge.dart';
import '../widgets/activity_badge.dart';
import 'family_room_sheet.dart';
import 'profile_screen.dart';
import '../store_meta.dart';
import 'store_screen.dart';
import 'vip_tools.dart';
import '../vip.dart';
import '../widgets/gem_icon.dart';
import '../widgets/coin_icon.dart';
import 'daily_reward.dart';
import 'lucky.dart';
import '../super_admin.dart';
import '../svga.dart';

part 'room_ui.dart';

class RoomScreen extends StatefulWidget {
  final String roomId;
  final String title;
  final String topic;
  final bool isHost;
  const RoomScreen({
    super.key,
    required this.roomId,
    required this.title,
    required this.topic,
    required this.isHost,
  });

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  final Room _room = Room();
  EventsListener<RoomEvent>? _events;
  Timer? _beat;
  Timer? _xpTimer;
  StreamSubscription<List<Map<String, dynamic>>>? _msgSub;
  StreamSubscription<List<Map<String, dynamic>>>? _seatSub;
  StreamSubscription<List<Map<String, dynamic>>>? _flagSub;
  StreamSubscription<List<Map<String, dynamic>>>? _lookSub;
  final _input = TextEditingController();
  Map<int, Map<String, dynamic>> _seatState = {};
  final Map<String, _Fx> _magicFx = {};
  int _lastEvId = -1;
  int _lastFxId = -1;
  Timer? _saTimer;
  StreamSubscription<List<Map<String, dynamic>>>? _fxSub;

  /// تأثيرات Super Admin (قصف/طيور) تظهر لكل من في الغرفة.
  /// القصف: نُغلق المقاعد فوراً على الشاشة بلا انتظار البث، ثم نُزامن من الخادم.
  void _applyBomb() {
    if (!mounted) return;
    setState(() {
      _seats = Map.of(_seats)..removeWhere((n, u) => n >= 1 && !SuperAdmins.has(u));
      _seatState = {
        ..._seatState,
        for (var n = 1; n <= _micCount; n++) n: {'room_id': widget.roomId, 'seat_no': n, 'closed': true, 'muted': false},
      };
    });
    if (_mySeat == null && _micOn) _setMic(false);
    Future<void> sync() async {
      try {
        final st = await supa.from('room_seat_state').select().eq('room_id', widget.roomId);
        final se = await supa.from('room_seats').select().eq('room_id', widget.roomId);
        if (!mounted) return;
        setState(() {
          _seatState = {for (final r in st) (r['seat_no'] as num).toInt(): Map<String, dynamic>.from(r)};
          _seats = {for (final r in se) (r['seat_no'] as num).toInt(): r['user_id'] as String};
        });
      } catch (_) {}
    }

    sync();
    Future<void>.delayed(const Duration(milliseconds: 1200), sync);
  }

  void _listenFx() {
    _fxSub = supa
        .from('room_fx')
        .stream(primaryKey: ['id'])
        .eq('room_id', widget.roomId)
        .order('id', ascending: false)
        .limit(1)
        .listen((rows) async {
      if (!mounted) return;
      if (_lastFxId == -1) {
        // أول بيانات: ما قبلها قديم. إن لم توجد تأثيرات سابقة نبدأ من 0 كي لا يضيع أول قصف.
        _lastFxId = rows.isEmpty ? 0 : (rows.first['id'] as num).toInt();
        return;
      }
      if (rows.isEmpty) return;
      final id = (rows.first['id'] as num).toInt();
      if (id <= _lastFxId) return;
      _lastFxId = id;
      final uid = '${rows.first['user_id']}';
      if (rows.first['kind'] == 'bomb') _applyBomb();
      final i = await vipInfo(uid);
      if (!mounted || !ActiveRoom.expanded.value) return;
      showSuperBomb(context, name: '${i['name']}');
    });
  }
  StreamSubscription<List<Map<String, dynamic>>>? _seatStSub;

  void _r(VoidCallback f) {
    if (mounted) setState(f);
  }

  void _listenSeatState() {
    _seatStSub = supa
        .from('room_seat_state')
        .stream(primaryKey: ['room_id', 'seat_no'])
        .eq('room_id', widget.roomId)
        .listen((rows) {
      if (!mounted) return;
      setState(() => _seatState = {for (final r in rows) (r['seat_no'] as num).toInt(): Map<String, dynamic>.from(r)});
    });
  }

  final Map<String, Map<String, dynamic>> _profiles = {};
  final Map<String, Map<String, dynamic>> _flags = {};
  Map<String, dynamic> _look = {};
  int _famActLvl = 0;
  String? _famActFor;
  List<Map<String, dynamic>> _messages = [];
  Map<int, String> _seats = {};
  bool _connecting = true;
  bool _connected = false;
  bool _micOn = false;
  bool _roomMuted = false; // كتم صوت الغرفة عندي أنا فقط
  bool _closed = false;
  String? _error;
  int _lastGiftId = -1;
  int _lastBcastId = -1;
  Map<String, dynamic>? _bcast;
  Timer? _bcastTimer;
  StreamSubscription<List<Map<String, dynamic>>>? _bcastSub;
  // هدايا طائرة (قد تكون عدة هدايا معاً عند الإرسال السريع)
  final List<Map<String, dynamic>> _fx = [];
  final _fxKey = GlobalKey();
  final _stageKey = GlobalKey<GiftStagePlayerState>();
  final Map<int, GlobalKey> _seatKeys = {};
  final DateTime _joinedAt = DateTime.now().toUtc();
  Timer? _imgTimer;
  GlobalKey seatKey(int n) => _seatKeys.putIfAbsent(n, () => GlobalKey());

  /// لا نعرض إلا رسائل ما بعد دخولي، وصور الغرفة تختفي بعد 10 ثوانٍ.
  List<Map<String, dynamic>> _fresh(List<Map<String, dynamic>> rows) {
    final now = DateTime.now().toUtc();
    final from = _joinedAt.subtract(const Duration(seconds: 3));
    return rows.where((r) {
      final t = DateTime.tryParse('${r['created_at']}')?.toUtc();
      if (r['kind'] == 'emoji') return false; // حركة فقط، لا تظهر في الدردشة
      if (Blocks.has(r['user_id'])) return false;
      if (t == null) return true;
      if (t.isBefore(from)) return false;
      if (r['image_url'] != null && now.difference(t).inSeconds >= 10) return false;
      return true;
    }).toList();
  }

  // موسيقى الروم: كل مستمع يشغّلها محلياً بالتزامن مع وقت السيرفر
  AudioPlayer? _mp;
  String? _musicKey; // url|started لتمييز الأغنية الحالية
  bool _songDone = false;
  bool _doneHooked = false;
  int _srvOffsetMs = 0;
  bool _musicMuted = false;
  double _duck = 1.0;
  DateTime _lastSpeech = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _duckTimer;

  int? get _mySeat {
    for (final e in _seats.entries) {
      if (e.value == myId) return e.key;
    }
    return null;
  }

  List<Participant> get _participants => [
        if (_room.localParticipant != null) _room.localParticipant!,
        ..._room.remoteParticipants.values,
      ];

  Participant? _participantOf(String uid) {
    for (final p in _participants) {
      if (p.identity == uid) return p;
    }
    return null;
  }

  // ---------- الصلاحيات ----------

  String? get _hostId => (_look['host_id'] as String?) ?? (widget.isHost ? myId : null);

  String _roleOf(String uid) {
    if (uid == _hostId) return 'owner';
    if (_flags[uid]?['is_mod'] == true || SuperAdmins.has(uid)) return 'mod';
    return 'user';
  }

  int _rank(String role) => role == 'owner' ? 3 : (role == 'mod' ? 2 : 1);

  String get _myRole => _roleOf(myId);
  bool get _iAmOwner => _myRole == 'owner';
  bool get _trending {
    final t = _look['trend_until'];
    return t != null && DateTime.tryParse(t.toString())?.isAfter(DateTime.now().toUtc()) == true;
  }

  bool get _iAmMuted => _flags[myId]?['muted'] == true;
  bool get _iAmChatBanned => _flags[myId]?['chat_banned'] == true;

  /// المشرف يعاقب (حظر كتابة/طرد) من هو أقل رتبة منه فقط؛ المالك يعاقب الجميع.
  bool _canPunish(String uid) {
    if (uid == myId || SuperAdmins.has(uid)) return false; // Super Admin محمي
    if (SuperAdmins.me) return uid != _hostId;
    return _rank(_myRole) >= 2 && _rank(_myRole) > _rank(_roleOf(uid));
  }

  Future<void> _gainXp() async {
    try {
      await supa.rpc('add_xp', params: {'p_kind': 'room'});
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    Music.stop();
    _start();
  }

  Future<void> _confirmLeave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('الخروج من الغرفة؟'),
        content: const Text('سينقطع صوتك عن الغرفة. للبقاء فيها وتصفح التطبيق اضغط السهم للأسفل لتصغيرها.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('خروج')),
        ],
      ),
    );
    if (ok == true) ActiveRoom.leave();
  }

  final Set<String> _entered = {};

  /// دخولية VIP/المتجر عند دخول شخص للغرفة (مرة لكل شخص في الجلسة).
  Future<void> _entranceFor(String uid) async {
    if (uid.isEmpty || !_entered.add(uid)) return;
    final i = await vipInfo(uid);
    // قد تُفتح الغرفة قبل اكتمال توسيعها: ننتظر قليلاً بدل إلغاء الدخولية بصمت
    for (var k = 0; k < 20 && mounted && !ActiveRoom.expanded.value; k++) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    if (!mounted || !ActiveRoom.expanded.value) return;
    if (SuperAdmins.has(uid)) {
      await showSuperEntrance(context, name: '${i['name']}');
      return;
    }
    final code = i['selEntry'] as String?;
    final lvl = i['level'] as int;
    if (lvl < 1 && (code == null || code == 'none')) return;
    await showVipEntrance(context,
        level: lvl, name: '${i['name']}', avatarUrl: i['avatar'] as String?, entryCode: code);
  }

  Future<void> _start() async {
    try {
      // نطلب توكن الصوت بالتوازي مع فحص الغرفة بدل الانتظار المتسلسل (دخول أسرع)
      final tokenF = supa.functions.invoke('livekit-token', body: {'room_id': widget.roomId});
      tokenF.then((_) {}, onError: (_) {});
      final ok = await supa.rpc('room_heartbeat', params: {'p_room': widget.roomId});
      if (ok != true) throw 'الغرفة منتهية';
      supa.rpc('room_visited', params: {'p_room': widget.roomId}).catchError((_) => null);
      _initMusic();
      _beat = Timer.periodic(const Duration(seconds: 15), (_) => _heartbeat());
      _gainXp();
      _xpTimer = Timer.periodic(const Duration(minutes: 10), (_) => _gainXp());
      _imgTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        if (mounted && _messages.any((m) => m['image_url'] != null)) setState(() => _messages = _fresh(_messages));
      });
      _listenMessages();
      FarmFeed.wins.addListener(_onFarmWin);
      _listenSeats();
      _listenFlags();
      _listenLook();
      _listenSeatState();
      _listenBroadcasts();
      GiftCatalog.load(force: true);
      GiftTune.load();
      Blocks.load();
      _listenFx();
      _saTimer = Timer.periodic(const Duration(minutes: 2), (_) => SuperAdmins.load());

      final res = await tokenF;
      final data = res.data;
      if (data is! Map || data['token'] == null) {
        throw (data is Map ? data['error'] : null) ?? 'لا يوجد توكن';
      }

      _events = _room.createListener();
      _events!.listen((ev) {
        if (ev is ParticipantConnectedEvent) _entranceFor(ev.participant.identity);
        if (mounted) {
          setState(() {});
          _loadProfiles();
          if (_roomMuted) _applySpeaker();
        }
      });
      await _room.connect(data['url'] as String, data['token'] as String);
      _connected = true;
      _entranceFor(myId);
      try {
        await Hardware.instance.setSpeakerphoneOn(true);
      } catch (_) {}
      if (mounted) setState(() => _connecting = false);

      if (widget.isHost) await _takeSeat(0, silent: true);
    } catch (e) {
      if (!mounted) return;
      if (e.toString().contains('kicked')) {
        _handleKicked();
        return;
      }
      if (e.toString().contains('room locked')) {
        _closed = true;
        toast(context, 'الروم مقفلة 🔒');
        ActiveRoom.leave();
        return;
      }
      setState(() {
        _connecting = false;
        _error = friendlyError(e);
      });
    }
  }

  void _handleKicked() {
    if (_closed || !mounted) return;
    _closed = true;
    toast(context, 'تم طردك من هذه الغرفة');
    ActiveRoom.leave();
  }

  Future<void> _heartbeat() async {
    try {
      final ok = await supa.rpc('room_heartbeat', params: {'p_room': widget.roomId});
      if (ok != true && mounted && !_closed) {
        _closed = true;
        toast(context, 'أنهى المضيف الغرفة');
        ActiveRoom.leave();
      }
    } catch (e) {
      if (e.toString().contains('kicked')) _handleKicked();
      if (e.toString().contains('room locked') && mounted && !_closed) {
        _closed = true;
        toast(context, 'الروم مقفلة 🔒 ادخل بكلمة السر');
        ActiveRoom.leave();
      }
    }
  }

  void _listenMessages() {
    _msgSub = supa
        .from('room_messages')
        .stream(primaryKey: ['id'])
        .eq('room_id', widget.roomId)
        .order('id', ascending: false)
        .limit(60)
        .listen((rows) {
      if (!mounted) return;
      setState(() => _messages = _fresh(rows));
      _detectGifts(rows);
      _detectEvents(rows);
      _loadProfiles();
    });
  }

  /// بعد إرسال هدية: نجلب الرسائل فوراً حتى يرى المُرسِل هديته دون انتظار أي مستخدم آخر.
  Future<void> _refreshMessages() async {
    try {
      final rows = List<Map<String, dynamic>>.from(await supa
          .from('room_messages')
          .select()
          .eq('room_id', widget.roomId)
          .order('id', ascending: false)
          .limit(60));
      if (!mounted) return;
      setState(() => _messages = _fresh(rows));
      _detectGifts(rows);
      _detectEvents(rows);
      _loadProfiles();
    } catch (_) {}
  }

  /// أول تحميل لا يعيد عرض الهدايا القديمة، وبعدها تظهر أي هدية جديدة كتأثير على الشاشة.
  void _detectGifts(List<Map<String, dynamic>> rows) {
    final gifts = rows.where((r) => r['kind'] == 'gift').toList()
      ..sort((a, b) => (a['id'] as num).compareTo(b['id'] as num));
    final maxId = gifts.isEmpty ? 0 : (gifts.last['id'] as num).toInt();
    if (_lastGiftId == -1) {
      _lastGiftId = maxId;
      return;
    }
    final fresh = gifts.where((r) => (r['id'] as num).toInt() > _lastGiftId).toList();
    if (fresh.isEmpty) return;
    _lastGiftId = maxId;
    GiftCatalog.load(force: true); // ليلتقط أي هدية نُشرت أثناء الجلسة
    final all = fresh.length > 6 ? fresh.sublist(fresh.length - 6) : fresh;
    // الهدية المتحركة (SVGA) تُعرض بغلافها ملء الشاشة بالدور (الأغلى أولاً)، وغيرها تطير كأيقونة
    final batch = <Map<String, dynamic>>[];
    for (final m in all) {
      final meta = Map<String, dynamic>.from((m['meta'] as Map?) ?? const {});
      final row = GiftCatalog.of('${meta['gift_id']}');
      final staged = row != null && '${row['svga_url'] ?? ''}'.isNotEmpty && row['show_room'] != false;
      if (!staged) {
        batch.add(m);
        continue;
      }
      final fid = m['user_id'] as String?;
      final tid = meta['to_id'] as String?;
      final total = ((meta['gems'] as num?)?.toInt() ?? 0) + ((meta['coins'] as num?)?.toInt() ?? 0);
      _stageKey.currentState?.enqueue(GiftPlay(
        row,
        (_profiles[fid]?['name'] ?? '') as String,
        (_profiles[tid]?['name'] ?? meta['to_name'] ?? '') as String,
        _profiles[fid]?['avatar_url'] as String?,
        _profiles[tid]?['avatar_url'] as String?,
        total,
      ));
    }
    if (batch.isEmpty) return;
    setState(() => _fx.addAll(batch));
    // صوت الهدية الطائرة (مرة واحدة للدفعة)
    for (final m in batch) {
      final u = '${GiftCatalog.of('${(m['meta'] as Map?)?['gift_id']}')?['sound_url'] ?? ''}';
      if (u.isNotEmpty) {
        GiftSound.once(u);
        break;
      }
    }
    // نحسب موضع المرسل والمستلم بعد رسم الإطار الحالي
    for (final g in batch) {
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) setState(() => _fx.removeWhere((e) => e['id'] == g['id']));
      });
    }
  }

  void _listenSeats() {
    _seatSub = supa
        .from('room_seats')
        .stream(primaryKey: ['room_id', 'seat_no'])
        .eq('room_id', widget.roomId)
        .listen((rows) {
      if (!mounted) return;
      final hadSeat = _mySeat != null;
      final m = <int, String>{
        for (final r in rows) (r['seat_no'] as num).toInt(): r['user_id'] as String,
      };
      setState(() => _seats = m);
      if (hadSeat && _mySeat == null && _micOn) _setMic(false);
      _loadProfiles();
    });
  }

  void _listenFlags() {
    _flagSub = supa
        .from('room_flags')
        .stream(primaryKey: ['room_id', 'user_id'])
        .eq('room_id', widget.roomId)
        .listen((rows) {
      if (!mounted) return;
      setState(() {
        _flags
          ..clear()
          ..addEntries(rows.map((r) => MapEntry(r['user_id'] as String, r)));
      });
      final k = _flags[myId]?['kicked_until'];
      if (k != null && DateTime.tryParse(k.toString())?.isAfter(DateTime.now().toUtc()) == true) {
        _handleKicked();
        return;
      }
      if (_iAmMuted && _micOn) _setMic(false);
    });
  }

  /// إعلان عام: دعم كبير (500+ جوهرة) يظهر في كل الغرف، ويطول ويكبر كلما زاد المبلغ.
  void _listenBroadcasts() {
    _bcastSub = supa
        .from('gift_broadcasts')
        .stream(primaryKey: ['id'])
        .order('id', ascending: false)
        .limit(1)
        .listen((rows) {
      if (!mounted || rows.isEmpty) return;
      final r = rows.first;
      final id = (r['id'] as num).toInt();
      if (_lastBcastId == -1) {
        _lastBcastId = id;
        return;
      }
      if (id <= _lastBcastId) return;
      _lastBcastId = id;
      final tier = (r['tier'] as num?)?.toInt() ?? 1;
      if (tier <= 0) return; // إعلان ترند الواجهة فقط
      setState(() => _bcast = r);
      _bcastTimer?.cancel();
      _bcastTimer = Timer(Duration(seconds: tier == 3 ? 15 : (tier == 2 ? 10 : 6)), () {
        if (mounted) setState(() => _bcast = null);
      });
    });
  }

  Widget _bcastBanner() {
    final r = _bcast;
    if (r == null) return const SizedBox.shrink();
    final tier = (r['tier'] as num?)?.toInt() ?? 1;
    final colors = tier == 3
        ? const [Color(0xFFFDE047), Color(0xFFF97316), Color(0xFFDC2626)]
        : tier == 2
            ? const [Color(0xFFA855F7), Color(0xFFA855F7)]
            : const [Color(0xFF0EA5E9), Color(0xFF6366F1)];
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Container(
          key: ValueKey(r['id']),
          margin: EdgeInsets.fromLTRB(10, 6, 10, 0),
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: tier == 3 ? 16 : (tier == 2 ? 12 : 9)),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [BoxShadow(color: colors.first.withValues(alpha: 0.6), blurRadius: tier == 3 ? 26 : 14)],
          ),
          child: Row(children: [
            Text(tier == 3 ? '👑' : (tier == 2 ? '🔥' : '💎'), style: TextStyle(fontSize: tier == 3 ? 30 : 22)),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'قام  '),
                  TextSpan(text: '${r['from_name']}', style: const TextStyle(fontWeight: FontWeight.w900)),
                  TextSpan(text: '  بإرسال ${r['gems']} ماسة إلى  '),
                  TextSpan(text: '${r['to_name']}', style: const TextStyle(fontWeight: FontWeight.w900)),
                ]),
                style: TextStyle(fontSize: tier == 3 ? 17 : (tier == 2 ? 15 : 13.5), color: tier == 3 ? Colors.black : Colors.white),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ---------- الموسيقى ----------

  bool get _canDj => _rank(_myRole) >= 2;
  String? get _songUrl => _look['song_url'] as String?;
  bool get _songPaused => _look['song_paused_ms'] != null;
  bool get _songPlaying => _songUrl != null && !_songPaused && !_songDone;

  Future<void> _initMusic() async {
    try {
      final r = await supa.rpc('server_time') as String;
      _srvOffsetMs = DateTime.parse(r).millisecondsSinceEpoch - DateTime.now().millisecondsSinceEpoch;
    } catch (_) {}
    _duckTimer ??= Timer.periodic(const Duration(milliseconds: 300), (_) => _tickDuck());
    _syncMusic();
  }

  /// خفض صوت الموسيقى تلقائياً أثناء حديث أي شخص، وإرجاعه بعد ثانية ونصف من الصمت.
  void _tickDuck() {
    final p = _mp;
    if (p == null || _songUrl == null) return;
    try {
      if (_room.activeSpeakers.isNotEmpty) _lastSpeech = DateTime.now();
    } catch (_) {}
    final talking = DateTime.now().difference(_lastSpeech).inMilliseconds < 1500;
    final target = talking ? 0.2 : 1.0;
    if ((_duck - target).abs() > 0.01) {
      _duck += (target - _duck) * 0.5;
      _applyMusicVolume();
    }
  }

  void _applyMusicVolume() {
    _mp?.setVolume(_musicMuted ? 0 : (0.9 * _duck).clamp(0.0, 1.0));
  }

  Future<void> _syncMusic() async {
    final url = _songUrl;
    if (url == null) {
      _musicKey = null;
      try {
        await _mp?.stop();
      } catch (_) {}
      if (mounted) setState(() {});
      return;
    }
    try {
      final p = _mp ??= AudioPlayer();
      if (!_doneHooked) {
        _doneHooked = true;
        p.onPlayerComplete.listen((_) {
          if (mounted) setState(() => _songDone = true);
        });
      }
      await p.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
      final started = DateTime.parse(_look['song_started'] as String).millisecondsSinceEpoch;
      final pausedMs = (_look['song_paused_ms'] as num?)?.toInt();
      final nowSrv = DateTime.now().millisecondsSinceEpoch + _srvOffsetMs;
      final pos = pausedMs ?? (nowSrv - started).clamp(0, 1 << 31);
      final key = '$url|${_look['song_started']}';
      _applyMusicVolume();
      if (pausedMs != null) {
        if (_musicKey == null || !_musicKey!.startsWith(url)) {
          await p.setSourceUrl(url);
          await p.seek(Duration(milliseconds: pos));
        }
        _musicKey = '$url|paused';
        await p.pause();
      } else if (_musicKey != key) {
        _musicKey = key;
        _songDone = false;
        await p.setSourceUrl(url);
        await p.seek(Duration(milliseconds: pos));
        await p.resume();
      }
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _song(String action, [String? id]) async {
    try {
      await supa.rpc('room_song', params: {'p_room': widget.roomId, 'p_action': action, 'p_song': id});
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _pickSong() async {
    final s = await Navigator.push<Map<String, dynamic>>(
        context, MaterialPageRoute(builder: (_) => const SongsScreen(pick: true)));
    if (s != null) await _song('play', s['id'] as String);
  }

  Future<void> _musicSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('موسيقى الروم', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            const Text('تُشغَّل الأغنية عند كل المستمعين، ويخفت صوتها تلقائياً عندما يتحدث أحد.',
                style: TextStyle(color: Colors.white60, fontSize: 12)),
            const SizedBox(height: 14),
            GradButton(
                label: _songUrl == null ? 'اختر أغنية' : 'تغيير الأغنية',
                icon: Icons.library_music_rounded,
                onPressed: () {
                  Navigator.pop(c);
                  _pickSong();
                }),
            if (_songUrl != null) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: GradButton(
                      label: _songPaused ? 'استئناف' : 'إيقاف مؤقت',
                      icon: _songPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                      outlined: true,
                      onPressed: () {
                        Navigator.pop(c);
                        _song(_songPaused ? 'resume' : 'pause');
                      }),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GradButton(
                      label: 'إيقاف',
                      icon: Icons.stop_rounded,
                      outlined: true,
                      onPressed: () {
                        Navigator.pop(c);
                        _song('stop');
                      }),
                ),
              ]),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _nowPlaying() {
    if (_songUrl == null) return const SizedBox.shrink();
    final t = (_look['song_title'] ?? '') as String;
    final a = (_look['song_artist'] ?? '') as String;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Icon(_songPaused ? Icons.pause_circle_rounded : Icons.music_note_rounded, size: 18, color: C.pink),
        const SizedBox(width: 8),
        Expanded(
          child: Text(a.isEmpty ? t : '$t · $a',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ),
        GestureDetector(
          onTap: () {
            setState(() => _musicMuted = !_musicMuted);
            _applyMusicVolume();
          },
          child: Icon(_musicMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded, size: 20),
        ),
        if (_canDj) ...[
          const SizedBox(width: 10),
          GestureDetector(onTap: _musicSheet, child: const Icon(Icons.tune_rounded, size: 20)),
        ],
      ]),
    );
  }

  int get _micCount => (_look['mic_count'] as num?)?.toInt() ?? 8;



  void _listenLook() {
    _lookSub = supa
        .from('rooms')
        .stream(primaryKey: ['id'])
        .eq('id', widget.roomId)
        .listen((rows) {
      if (!mounted || rows.isEmpty) return;
      setState(() => _look = Map<String, dynamic>.from(rows.first));
      _syncMusic();
    });
  }

  Future<void> _loadProfiles() async {
    final ids = <String>{
      for (final m in _messages) m['user_id'] as String,
      ..._seats.values,
      for (final p in _participants) p.identity,
    }..removeWhere((id) => id.isEmpty || _profiles.containsKey(id));
    if (ids.isEmpty) return;
    try {
      final rows = await supa.from('profiles').select(kVipCols).inFilter('id', ids.toList());
      for (final r in rows) {
        _profiles[r['id'] as String] = r;
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _setMic(bool on) async {
    final lp = _room.localParticipant;
    if (lp == null) return;
    if (on && _iAmMuted) {
      if (mounted) toast(context, 'صاحب الغرفة كتم المايك الخاص بك');
      return;
    }
    if (on) {
      final st = await Permission.microphone.request();
      if (!st.isGranted) {
        if (mounted) toast(context, 'يلزم السماح باستخدام الميكروفون');
        return;
      }
    }
    try {
      await lp.setMicrophoneEnabled(on);
      if (mounted) setState(() => _micOn = on);
    } catch (e) {
      if (mounted) toast(context, 'تعذّر تشغيل الميكروفون: ${friendlyError(e)}');
    }
  }

  /// كتم/إرجاع صوت الغرفة عندي فقط (إلغاء الاشتراك بمقاطع الصوت الواردة).
  Future<void> _applySpeaker() async {
    for (final rp in _room.remoteParticipants.values) {
      for (final pub in rp.audioTrackPublications) {
        try {
          if (_roomMuted && pub.subscribed) {
            await pub.unsubscribe();
          } else if (!_roomMuted && !pub.subscribed) {
            await pub.subscribe();
          }
        } catch (_) {}
      }
    }
  }

  Future<void> _toggleRoomMute() async {
    setState(() => _roomMuted = !_roomMuted);
    await _applySpeaker();
    if (mounted) toast(context, _roomMuted ? 'كتمت صوت الغرفة عندك فقط' : 'أعدت صوت الغرفة');
  }

  Future<void> _takeSeat(int n, {bool silent = false}) async {
    try {
      await supa.rpc('take_seat', params: {'p_room': widget.roomId, 'p_seat': n});
      if (mounted) {
        setState(() {
          _seats = Map.of(_seats)..removeWhere((_, v) => v == myId);
          _seats[n] = myId;
        });
      }
      if (_connected && !_iAmMuted) await _setMic(true);
    } catch (e) {
      if (mounted && !silent) toast(context, friendlyError(e));
    }
  }

  Future<void> _leaveSeat() async {
    try {
      await supa.rpc('leave_seat', params: {'p_room': widget.roomId});
      await _setMic(false);
      if (mounted) setState(() => _seats = Map.of(_seats)..removeWhere((_, v) => v == myId));
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _kickSeat(int n) async {
    try {
      await supa.rpc('kick_seat', params: {'p_room': widget.roomId, 'p_seat': n});
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _moderate(String uid, String action, bool on) async {
    try {
      await supa.rpc('room_moderate', params: {
        'p_room': widget.roomId,
        'p_user': uid,
        'p_action': action,
        'p_on': on,
      });
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  void _openProfile(String uid) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: uid)));
  }

  Widget _sheetAction(IconData icon, String title, String sub, VoidCallback onTap,
      {Color color = Colors.white}) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w800)),
      subtitle: sub.isEmpty
          ? null
          : Text(sub, style: const TextStyle(color: Colors.white54, fontSize: 12)),
      onTap: onTap,
    );
  }




  // ---------- الهدايا ----------

  Widget _giftIcon(Map<String, dynamic> g, double size) =>
      GiftImage(image: g['image_url'] as String?, emoji: (g['emoji'] ?? '🎁') as String, size: size);

  Future<void> _giftSheet({String? to}) async {
    List<Map<String, dynamic>> gifts = [];
    var gems = 0;
    var gold = 0;
    try {
      gifts = List<Map<String, dynamic>>.from(
          await supa.from('gifts').select().eq('active', true).order('sort'));
      final w0 = await fetchWallet();
      gems = w0.gems;
      gold = w0.gold;
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
      return;
    }
    if (!mounted) return;
    final ids = <String>[
      if (_hostId != null && _hostId != myId) _hostId!,
      ..._seats.values.where((u) => u != myId && u != _hostId),
      ..._participants
          .map((p) => p.identity)
          .where((u) => u != myId && u != _hostId && !_seats.values.contains(u)),
    ];
    final sel = <String>{
      if (to != null && ids.contains(to)) to else if (ids.isNotEmpty) ids.first,
    };
    var qty = 1;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('إهداء هدية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const Spacer(),
                const CoinIcon(size: 18),
                const SizedBox(width: 4),
                Text('$gold', style: const TextStyle(fontWeight: FontWeight.w900)),
                const SizedBox(width: 12),
                const GemIcon(size: 18),
                const SizedBox(width: 4),
                Text('$gems', style: const TextStyle(fontWeight: FontWeight.w900)),
                const SizedBox(width: 6),
                if (!kPlay) GestureDetector(
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopScreen()));
                    try {
                      final w = await fetchWallet();
                      setS(() {
                        gems = w.gems;
                        gold = w.gold;
                      });
                    } catch (_) {}
                  },
                  child: const Icon(Icons.add_circle_rounded, color: C.pink),
                ),
              ]),
              const SizedBox(height: 8),
              if (ids.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('لا يوجد أحد في الغرفة الآن — يمكنك استعراض الهدايا وسترسلها عند دخول أحد',
                      style: TextStyle(color: Colors.black54, fontSize: 12)),
                )
              else
                Row(children: [
                  ChoiceChip(
                    label: const Text('تحديد الكل'),
                    selected: sel.length == ids.length,
                    onSelected: (v) => setS(() {
                      sel.clear();
                      if (v) sel.addAll(ids);
                    }),
                  ),
                  const SizedBox(width: 8),
                  Text('المحدّد: ${sel.length}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
              const SizedBox(height: 6),
              if (ids.isNotEmpty)
              SizedBox(
                height: 74,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: ids.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final id = ids[i];
                    final pr = _profiles[id];
                    final on = sel.contains(id);
                    return GestureDetector(
                      onTap: () => setS(() => sel.contains(id) ? sel.remove(id) : sel.add(id)),
                      child: Container(
                        width: 62,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: on ? C.pink : Colors.transparent, width: 2),
                        ),
                        child: Column(children: [
                          Avatar(name: (pr?['name'] ?? '?') as String, url: pr?['avatar_url'] as String?, size: 36),
                          Text(id == _hostId ? 'المضيف' : ((pr?['name'] ?? '...') as String),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 10)),
                        ]),
                      ),
                    );
                  },
                ),
              ),
              if (_hostId != null && sel.contains(_hostId))
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('دعم صاحب الغرفة يحسب لترند الروم 🔥',
                      style: TextStyle(color: Color(0xFFFDE68A), fontSize: 12)),
                ),
              const SizedBox(height: 10),
              SizedBox(
                height: 300,
                child: GridView.count(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.72,
                  children: [
                    for (final g in gifts)
                      GestureDetector(
                        onTap: () async {
                          // إرسال سريع بلا انتظار: نخصم محلياً فوراً ونؤكد الرصيد من الخادم بالخلفية
                          final targets = ids.where(sel.contains).toList();
                          if (ids.isEmpty) {
                            toast(context, 'لا يوجد أحد في الغرفة لإهدائه الآن');
                            return;
                          }
                          if (targets.isEmpty) {
                            toast(context, 'حدّد مستلماً واحداً على الأقل أو اضغط تحديد الكل');
                            return;
                          }
                          final cost = ((g['price'] as num?) ?? 0).toInt() * qty * targets.length;
                          final isCoin = g['currency'] == 'coins';
                          if ((isCoin ? gold : gems) < cost) {
                            toast(context, isCoin ? 'رصيدك من العملات لا يكفي، استلم هديتك اليومية' : kPlay ? 'رصيدك من الجواهر لا يكفي' : 'رصيدك من الجواهر لا يكفي، اضغط + للشحن');
                            return;
                          }
                          setS(() => isCoin ? gold -= cost : gems -= cost);
                          try {
                            for (final t in targets) {
                              await supa.rpc('send_gift', params: {
                                'p_room': widget.roomId,
                                'p_to': t,
                                'p_gift': g['id'],
                                'p_qty': qty,
                              });
                            }
                            _refreshMessages();
                            fetchWallet().then((w) {
                              try {
                                setS(() {
                                  gems = w.gems;
                                  gold = w.gold;
                                });
                              } catch (_) {}
                            }).catchError((_) {});
                          } catch (e) {
                            fetchWallet().then((w) {
                              try {
                                setS(() {
                                  gems = w.gems;
                                  gold = w.gold;
                                });
                              } catch (_) {}
                            }).catchError((_) {});
                            final msg = e.toString();
                            if (mounted) {
                              toast(
                                  context,
                                  msg.contains('not enough gold')
                                      ? 'رصيدك من العملات لا يكفي'
                                      : msg.contains('not enough gems')
                                      ? (kPlay ? 'رصيدك من الجواهر لا يكفي' : 'رصيدك من الجواهر لا يكفي، اضغط + للشحن')
                                      : msg.contains('target not in room')
                                          ? 'هذا الشخص غادر الغرفة'
                                          : friendlyError(e));
                            }
                          }
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: C.glass,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: C.glassBorder),
                          ),
                          padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
                          child: Column(children: [
                            Expanded(child: Center(child: _giftIcon(g, 44))),
                            SizedBox(
                              height: 16,
                              width: double.infinity,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(g['name'] as String,
                                    maxLines: 1,
                                    style: const TextStyle(fontSize: 12, height: 1.1, fontWeight: FontWeight.w700)),
                              ),
                            ),
                            SizedBox(
                              height: 16,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  g['currency'] == 'coins' ? const CoinIcon(size: 12) : const GemIcon(size: 12),
                                  Text(' ${g['price']}', style: const TextStyle(fontSize: 12, height: 1.1)),
                                ]),
                              ),
                            ),
                          ]),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(children: [
                const Text('الكمية:  '),
                for (final q in const [1, 5, 10, 50])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      label: Text('$q'),
                      selected: qty == q,
                      onSelected: (_) => setS(() => qty = q),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _giftLine(Map<String, dynamic> m) {
    final meta = Map<String, dynamic>.from((m['meta'] as Map?) ?? const {});
    final uid = m['user_id'] as String;
    final name = (_profiles[uid]?['name'] ?? '...') as String;
    final gems = (meta['gems'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0x33F59E0B), Color(0x00F59E0B)]),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          _giftIcon(meta, 34),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: name, style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFFDE68A))),
              const TextSpan(text: '  أهدى  '),
              TextSpan(text: '${meta['to_name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w900)),
              TextSpan(text: '  ${meta['name'] ?? ''} ×${meta['qty'] ?? 1}'),
            ])),
          ),
          const GemIcon(size: 13),
          Text(' $gems', style: const TextStyle(fontSize: 12)),
        ]),
      ),
    );
  }

  /// مركز مقعد المستخدم داخل مساحة الغرفة، أو null إن لم يكن على مايك.
  Offset? _seatCenter(String? uid, RenderBox? base) {
    if (uid == null || base == null) return null;
    int? n;
    if (uid == _hostId) {
      n = 0;
    } else {
      for (final e in _seats.entries) {
        if (e.value == uid) n = e.key;
      }
    }
    if (n == null) return null;
    final ro = _seatKeys[n]?.currentContext?.findRenderObject();
    if (ro is! RenderBox || !ro.attached) return null;
    return base.globalToLocal(ro.localToGlobal(ro.size.center(Offset.zero)));
  }

  /// المايكات تتكيف مع كل شاشة: تصغر بنسبة واحدة عند ضيق العرض أو قصر الارتفاع بدل أن تتداخل.
  Widget _seatsBlock(BuildContext context) {
    final mq = MediaQuery.sizeOf(context);
    final cols = _micCount == 2 ? 2 : 4;
    final aspect = _micCount == 2 ? 2.2 : 1.4;
    final designW = mq.width < 360 ? 360.0 : mq.width; // أقل عرض نصمم عليه ثم نصغّر الباقي
    final cellW = (designW - 16) / cols;
    final cellH = cellW / aspect;
    final rows = (_micCount / cols).ceil();
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: mq.height * 0.46),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: designW,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _hostRow(),
            const SizedBox(height: 6),
            for (var r = 0; r < rows; r++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: SizedBox(
                  height: cellH,
                  child: Row(children: [
                    for (var c = 0; c < cols; c++)
                      Expanded(
                        child: r * cols + c + 1 <= _micCount
                            ? Center(child: FittedBox(fit: BoxFit.scaleDown, child: _seat(r * cols + c + 1)))
                            : const SizedBox.shrink(),
                      ),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _giftOverlay() {
    if (_fx.isEmpty) return const SizedBox.shrink();
    return Positioned.fill(
      key: _fxKey,
      child: IgnorePointer(
        child: LayoutBuilder(builder: (ctx, box) {
          final base = _fxKey.currentContext?.findRenderObject() as RenderBox?;
          return Stack(clipBehavior: Clip.none, children: [
            for (final m in _fx) _flyingGift(m, box.biggest, base),
          ]);
        }),
      ),
    );
  }

  Widget _flyingGift(Map<String, dynamic> m, Size area, RenderBox? base) {
    final meta = Map<String, dynamic>.from((m['meta'] as Map?) ?? const {});
    final from = _seatCenter(m['user_id'] as String?, base) ?? Offset(area.width / 2, area.height * 0.62);
    final to = _seatCenter(meta['to_id'] as String?, base) ?? Offset(area.width / 2, area.height * 0.2);
    final name = (_profiles[m['user_id']]?['name'] ?? '') as String;
    final qty = meta['qty'] ?? 1;
    return TweenAnimationBuilder<double>(
      key: ValueKey('fx${m['id']}'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1300),
      builder: (c, t, _) {
        // 0..0.2 تظهر عند مايك المُرسِل، 0.2..0.7 تطير بقوس، 0.7..1 تنفجر عند المستلم
        final fly = Curves.easeInOutCubic.transform(((t - 0.2) / 0.5).clamp(0.0, 1.0));
        final mid = Offset.lerp(from, to, 0.5)! + const Offset(0, -70);
        final p = Offset(
          (1 - fly) * (1 - fly) * from.dx + 2 * (1 - fly) * fly * mid.dx + fly * fly * to.dx,
          (1 - fly) * (1 - fly) * from.dy + 2 * (1 - fly) * fly * mid.dy + fly * fly * to.dy,
        );
        final appear = (t / 0.2).clamp(0.0, 1.0);
        final burst = t > 0.7 ? (t - 0.7) / 0.3 : 0.0;
        final scale = (0.4 + 0.7 * appear) * (1 + 0.9 * burst);
        final opacity = (1 - burst).clamp(0.0, 1.0);
        const sz = 64.0;
        return Positioned(
          left: p.dx - sz / 2,
          top: p.dy - sz / 2,
          child: Opacity(
            opacity: opacity,
            child: Transform.scale(
              scale: scale,
              child: SizedBox(
                width: sz,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _giftIcon(meta, sz),
                  if (t < 0.7)
                    Text('$name ×$qty',
                        maxLines: 1,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 6, color: Colors.black)])),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _send() async {
    if (_iAmChatBanned) return;
    final t = _input.text.trim();
    if (t.isEmpty) return;
    _input.clear();
    try {
      await supa.from('room_messages').insert({
        'room_id': widget.roomId,
        'user_id': myId,
        'body': t,
      });
    } catch (e) {
      if (mounted) {
        toast(context,
            _iAmChatBanned ? 'أنت محظور من الكتابة' : 'تعذّر الإرسال: ${friendlyError(e)}');
      }
    }
  }

  Future<void> _sendImage() async {
    if (_iAmChatBanned) return;
    final lvl = await myVipLevel();
    if (!mounted) return;
    if (lvl < 3) {
      toast(context, 'إرسال الصور متاح من VIP 3');
      return;
    }
    final url = await pickAndUploadChatImage(context);
    if (url == null) return;
    try {
      await supa.from('room_messages').insert({
        'room_id': widget.roomId,
        'user_id': myId,
        'body': '📷 صورة',
        'image_url': url,
      });
      Future.delayed(const Duration(seconds: 15), () => removeChatImage(url));
    } catch (e) {
      if (mounted) toast(context, 'تعذّر الإرسال: ${friendlyError(e)}');
    }
  }

  Future<void> _endRoom() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('إنهاء الغرفة؟'),
        content: const Text('ستُغلق الغرفة للجميع.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إنهاء')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('end_room', params: {'p_room': widget.roomId});
    } catch (_) {}
    if (mounted) ActiveRoom.leave();
  }

  // ---------- إعدادات الغرفة (للمالك) ----------

  Future<String?> _pickImage() async {
    final f = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 1400, imageQuality: 85);
    if (f == null) return null;
    try {
      final bytes = await f.readAsBytes();
      final ext = extOf(f.name, ['jpg', 'jpeg', 'png', 'webp'], 'jpg');
      return await uploadMedia(
        bucket: 'avatars',
        folder: myId,
        bytes: bytes,
        ext: ext,
        contentType: 'image/${ext == 'jpg' ? 'jpeg' : ext}',
      );
    } catch (e) {
      if (mounted) toast(context, 'تعذّر رفع الصورة: ${friendlyError(e)}');
      return null;
    }
  }

  Future<void> _saveLook(String bgPreset, String? bgUrl, String skin, String? skinUrl) async {
    try {
      await supa.rpc('room_set_look', params: {
        'p_room': widget.roomId,
        'p_bg_preset': bgPreset,
        'p_bg_url': bgUrl ?? '',
        'p_mic_skin': skin,
        'p_mic_skin_url': skinUrl ?? '',
      });
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _renameRoom() async {
    final t = TextEditingController(text: (_look['title'] ?? widget.title) as String);
    final tp = TextEditingController(text: (_look['topic'] ?? widget.topic) as String);
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.of(c).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('تعديل اسم الروم', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          TextField(controller: t, maxLength: 60, decoration: const InputDecoration(labelText: 'اسم الروم')),
          TextField(
              controller: tp,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'الموضوع (اختياري)')),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: GradButton(label: 'حفظ', onPressed: () => Navigator.pop(c, true))),
        ]),
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('room_rename', params: {'p_room': widget.roomId, 'p_title': t.text, 'p_topic': tp.text});
      if (mounted) toast(context, 'تم تعديل الاسم');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }





  /// خلفيات الغرفة: شبكة من 3 أعمدة، بعضها مجاني وبعضها يُشترى بسعر يحدده المدير.
  Future<void> _bgSheet() async {
    var catalog = <Map<String, dynamic>>[];
    final owned = <String>{};
    try {
      catalog = List<Map<String, dynamic>>.from(
          await supa.from('room_backgrounds').select().eq('active', true).order('sort'));
      final o = await supa.from('user_backgrounds').select('bg_id').eq('user_id', myId);
      for (final r in o as List) {
        owned.add(r['bg_id'] as String);
      }
    } catch (_) {}
    if (!mounted) return;
    final skin = (_look['mic_skin'] ?? 'none') as String;
    final skinUrl = _look['mic_skin_url'] as String?;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (c) => StatefulBuilder(builder: (c, setS) {
        var curUrl = _look['bg_url'] as String?;
        final curPreset = (_look['bg_preset'] ?? 'violet') as String;

        Future<void> pick(Map<String, dynamic> b) async {
          final id = b['id'] as String;
          final price = (b['price'] as num).toInt();
          if (price > 0 && !owned.contains(id)) {
            final yes = await showDialog<bool>(
              context: context,
              builder: (d) => AlertDialog(
                title: Text('شراء «${b['name']}»'),
                content: Text('السعر $price جوهرة، تشتريها مرة واحدة وتبقى لك.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
                  FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('شراء')),
                ],
              ),
            );
            if (yes != true) return;
            try {
              await supa.rpc('buy_room_background', params: {'p_bg': id});
              owned.add(id);
            } catch (e) {
              if (mounted) toast(context, friendlyError(e));
              return;
            }
          }
          await _saveLook(curPreset, b['image_url'] as String, skin, skinUrl);
          _look['bg_url'] = b['image_url'];
          setS(() {});
        }

        Future<void> pickDefault() async {
          await _saveLook('violet', null, skin, skinUrl);
          _look['bg_url'] = null;
          _look['bg_preset'] = 'violet';
          setS(() {});
        }

        const ink = Color(0xFF1F1B2E);
        const violet = Color(0xFF7C3AED);
        Widget cell({
          required Widget bg,
          required String label,
          required bool selected,
          String? badge,
          required VoidCallback onTap,
        }) =>
            GestureDetector(
              onTap: onTap,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: selected ? violet : Colors.transparent, width: 3),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: Stack(fit: StackFit.expand, children: [
                    bg,
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 44,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [Color(0xCC000000), Color(0x00000000)]),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 6,
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                    if (badge != null)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                              color: Colors.black54, borderRadius: BorderRadius.circular(10)),
                          child: Text(badge,
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                      ),
                    if (selected)
                      const Positioned(
                        top: 6,
                        left: 6,
                        child: CircleAvatar(
                            radius: 10,
                            backgroundColor: violet,
                            child: Icon(Icons.check_rounded, size: 14, color: Colors.white)),
                      ),
                  ]),
                ),
              ),
            );

        return Container(
          height: MediaQuery.of(c).size.height * 0.62,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: ink),
            child: Column(children: [
              const SizedBox(height: 16),
              const Text('خلفية', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 3,
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1,
                  children: [
                    cell(
                      bg: DecoratedBox(decoration: BoxDecoration(gradient: roomBgOf('violet').gradient)),
                      label: 'الخلفية الافتراضية',
                      selected: (curUrl == null || curUrl.isEmpty) && curPreset == 'violet',
                      onTap: pickDefault,
                    ),
                    for (final b in catalog)
                      cell(
                        bg: bgImage(b['image_url'] as String,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF312E81))),
                        label: b['name'] as String,
                        selected: curUrl == b['image_url'],
                        badge: (b['price'] as num) == 0 || owned.contains(b['id'])
                            ? null
                            : '💎 ${b['price']}',
                        onTap: () => pick(b),
                      ),
                  ],
                ),
              ),
            ]),
          ),
        );
      }),
    );
  }

  Future<void> _settingsSheet() async {
    var bg = (_look['bg_preset'] ?? 'violet') as String;
    var bgUrl = _look['bg_url'] as String?;
    var skin = (_look['mic_skin'] ?? 'none') as String;
    var skinUrl = _look['mic_skin_url'] as String?;
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) {
          Widget upTile(String label, String? url, Future<void> Function() onTap) => GestureDetector(
                onTap: onTap,
                child: Container(
                  width: 70,
                  height: 70,
                  margin: const EdgeInsetsDirectional.only(end: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white38),
                    image: url != null
                        ? DecorationImage(image: CachedNetworkImageProvider(url), fit: BoxFit.cover)
                        : null,
                  ),
                  child: url != null
                      ? null
                      : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.image_rounded, size: 22),
                          Text(label, style: const TextStyle(fontSize: 10)),
                        ]),
                ),
              );
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('إطار المايكات',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                const SizedBox(height: 14),
                const Text('خلفية المايكات', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                SizedBox(
                  height: 84,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    upTile('رفع صورة', skinUrl, () async {
                      final u = await _pickImage();
                      if (u != null) {
                        setS(() => skinUrl = u);
                        await _saveLook(bg, bgUrl, skin, skinUrl);
                      }
                    }),
                    for (final id in micSkinIds)
                      GestureDetector(
                        onTap: () {
                          setS(() {
                            skin = id;
                            skinUrl = null;
                          });
                          _saveLook(bg, bgUrl, skin, null);
                        },
                        child: Container(
                          width: 70,
                          margin: const EdgeInsetsDirectional.only(end: 8),
                          child: Column(children: [
                            Container(
                              width: 56,
                              height: 56,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: skinUrl == null && skin == id
                                        ? Colors.white
                                        : Colors.white24,
                                    width: skinUrl == null && skin == id ? 2.5 : 1),
                              ),
                              child: MicSkin(skin: id, size: 40),
                            ),
                            Text(micSkinNames[id]!, style: const TextStyle(fontSize: 11)),
                          ]),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: GradButton(
                    label: 'إنهاء الغرفة',
                    icon: Icons.power_settings_new_rounded,
                    outlined: true,
                    onPressed: () {
                      Navigator.pop(c);
                      _endRoom();
                    },
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    FarmFeed.wins.removeListener(_onFarmWin);
    _closed = true;
    _beat?.cancel();
    _xpTimer?.cancel();
    _msgSub?.cancel();
    _seatSub?.cancel();
    _flagSub?.cancel();
    _lookSub?.cancel();
    _seatStSub?.cancel();
    _fxSub?.cancel();
    _saTimer?.cancel();
    _imgTimer?.cancel();
    _bcastTimer?.cancel();
    _bcastSub?.cancel();
    _duckTimer?.cancel();
    _mp?.stop();
    _mp?.dispose();
    _events?.dispose();
    _input.dispose();
    () async {
      try {
        await supa.rpc('leave_room', params: {'p_room': widget.roomId});
      } catch (_) {}
      try {
        await _room.disconnect();
      } catch (_) {}
      await _room.dispose();
    }();
    super.dispose();
  }

  // ---------- واجهة ----------





  /// رسائل الدردشة ومعها أرباح المزرعة التي وقعت منذ دخولي (الأحدث أولاً).
  List<Map<String, dynamic>> _feedItems() {
    final wins = FarmFeed.wins.value.where((w) => DateTime.tryParse('${w['created_at']}')?.toUtc().isAfter(_joinedAt) ?? false).toList();
    if (wins.isEmpty) return _messages;
    DateTime at(Map<String, dynamic> m) => DateTime.tryParse('${m['created_at']}')?.toUtc() ?? DateTime.now().toUtc();
    return [..._messages, ...wins]..sort((a, b) => at(b).compareTo(at(a)));
  }

  void _onFarmWin() {
    if (mounted) setState(() {});
  }

  Widget _farmLine(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(colors: [Color(0xE6B45309), Color(0xE67C2D12)]),
            border: Border.all(color: const Color(0xFFF5C76A), width: 1.2),
          ),
          child: Text(text, style: const TextStyle(color: Color(0xFFFFF1C2), fontSize: 13.5, fontWeight: FontWeight.w800, height: 1.5)),
        ),
      );

  /// رسالة بدون إطار: صورة + اسم + مستوى + لقب + وسم الرتبة، والنص تحته.
  Widget _message(Map<String, dynamic> m) {
    if (m['kind'] == 'gift') return _giftLine(m);
    if (m['kind'] == 'farm_win') return _farmLine('${m['text']}');
    final uid = m['user_id'] as String;
    final prof = _profiles[uid];
    final name = (prof?['name'] ?? '...') as String;
    final role = _roleOf(uid);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(
          onTap: () => _userSheet(uid),
          child: SizedBox(width: 48, height: 40, child: Center(child: Avatar(name: name, url: prof?['avatar_url'] as String?, size: 34))),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 5, children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: VipName(name,
                    level: vipLevelOfRow(prof),
                    maxLines: 1,
                    style: const TextStyle(fontSize: 13, color: Color(0xFFC4B5FD), fontWeight: FontWeight.w800)),
              ),
              if (vipLevelOfRow(prof) > 0) VipBadge(level: vipLevelOfRow(prof), height: 22, wings: false),
              if (prof?['fam_rank'] != null) FamilyStripFromRow(row: prof, height: 24),
              if (prof?['verified'] == true)
                const Icon(Icons.verified_rounded, color: Color(0xFF4DA3FF), size: 18),
              if (honorOf((prof?['honor_pts'] as num?)?.toInt() ?? 0).idx >= 0)
                HonorBadge(idx: honorOf((prof?['honor_pts'] as num?)?.toInt() ?? 0).idx, size: 22),
              if (role != 'user')
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: role == 'owner' ? const Color(0xFFF59E0B) : const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(role == 'owner' ? 'مالك' : 'مشرف',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                ),
            ]),
            const SizedBox(height: 2),
            if ((m['image_url'] as String?) != null)
              ChatImage(m['image_url'] as String)
            else
              chatBubble(prof?['sel_bubble'] as String?, Text(m['body'] as String, style: const TextStyle(fontSize: 15, height: 1.35))),
          ]),
        ),
      ]),
    );
  }





  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(brightness: Brightness.dark),
      child: Scaffold(
        backgroundColor: const Color(0xFF0A2A66),
        body: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Stack(fit: StackFit.expand, children: [
            RoomBackground(preset: _look['bg_preset'] as String?, url: _look['bg_url'] as String?),
            SafeArea(
              bottom: false,
              child: Column(children: [
                _topBar(),
                const SizedBox(height: 14),
                if (_error != null)
                  Container(
                    width: double.infinity,
                    color: const Color(0x55FF0000),
                    padding: const EdgeInsets.all(10),
                    child: Text('تعذّر الاتصال بالصوت: $_error', style: const TextStyle(fontSize: 13)),
                  ),
                _nowPlaying(),
                const SizedBox(height: 4),
                _seatsBlock(context),
                Expanded(child: _feed()),
                _bottomBar(),
              ]),
            ),
            _giftOverlay(),
            GiftStagePlayer(key: _stageKey),
            _bcastBanner(),
            Positioned(left: 8, bottom: MediaQuery.paddingOf(context).bottom + 72, child: const RoomMiniBanner()),
          ]),
        ),
      ),
    );
  }
}
