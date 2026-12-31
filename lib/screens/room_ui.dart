part of 'room_screen.dart';

// واجهة الغرفة الجديدة: مقاعد، شريط علوي وسفلي، قوائم بيضاء سفلية.

const _kInk = Color(0xFF1F2937);
const _kSoft = Color(0xFF6B7280);
const _kLine = Color(0xFFE5E7EB);
const _kViolet = Color(0xFF7C3AED);
const _kMute = Color(0xFFA78BFA);

class _Fx {
  final String emoji;
  final Map<String, dynamic>? meta; // حركة SVGA من نظام الإيموجي الجديد
  final DateTime at;
  _Fx(this.emoji, {this.meta}) : at = DateTime.now();
}

class _Act {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final Color? tint;
  final String? badge;
  final String? art;
  const _Act(this.icon, this.label, this.onTap, {this.color, this.tint, this.badge, this.art});
}

/// خط مائل فوق الأيقونة (كرسي مشطوب).
class _SlashPainter extends CustomPainter {
  final Color color;
  const _SlashPainter(this.color);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(s.width * 0.1, s.height * 0.1), Offset(s.width * 0.9, s.height * 0.9), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

String _today() {
  final d = DateTime.now();
  String t(int x) => x.toString().padLeft(2, '0');
  return '${t(d.day)}/${t(d.month)}/${d.year}';
}

Future<T?> _whiteSheet<T>(BuildContext context, WidgetBuilder b, {bool scroll = true}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: scroll,
    backgroundColor: Colors.white,
    barrierColor: Colors.black54,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (c) => Theme(
      data: Theme.of(context).copyWith(
        textTheme: Theme.of(context).textTheme.apply(bodyColor: _kInk, displayColor: _kInk),
        iconTheme: const IconThemeData(color: _kInk),
      ),
      child: DefaultTextStyle.merge(style: const TextStyle(color: _kInk), child: b(c)),
    ),
  );
}

Widget _sheetTitle(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
      child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _kInk)),
    );

extension _RoomUi on _RoomScreenState {
  // ---------------------------------------------------------------- مقاعد

  Widget _seatCircle(double size, {required Widget child, Widget? badge, bool ring = false}) {
    return SizedBox(
      width: size + 6,
      height: size + 6,
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0x477896FF), Color(0x383C46A0)]),
            border: Border.all(color: ring ? _kMute : const Color(0x8CA0B9FF), width: ring ? 2.2 : 1.5),
            boxShadow: const [BoxShadow(color: Color(0x596E8CFF), blurRadius: 14)],
          ),
          alignment: Alignment.center,
          child: child,
        ),
        if (badge != null) PositionedDirectional(end: 0, bottom: 0, child: badge),
      ]),
    );
  }

  Widget _micBadge({required bool off}) => Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(colors: [Color(0xFFA855F7), Color(0xFF6D4AF0)]),
          border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.4),
        ),
        child: Icon(off ? Icons.mic_off_rounded : Icons.mic_rounded, size: 11, color: Colors.white),
      );

  Widget _closedChair() => SizedBox(
        width: 22,
        height: 22,
        child: Stack(children: [
          Icon(Icons.event_seat_rounded, size: 22, color: Colors.white.withValues(alpha: 0.5)),
          CustomPaint(size: const Size(22, 22), painter: _SlashPainter(Colors.white.withValues(alpha: 0.6))),
        ]),
      );

  Widget _fxBehind(String uid, double size) {
    final m = _magicFx[uid];
    if (m?.meta == null) return const SizedBox.shrink();
    return EmojiFxWidget(key: ValueKey('b${m!.at}'), meta: m.meta!, size: size, behind: true);
  }

  Widget _fxLayer(String uid, double size) {
    final m = _magicFx[uid];
    if (m == null) return const SizedBox.shrink();
    if (m.meta != null) return EmojiFxWidget(key: ValueKey('f${m.at}'), meta: m.meta!, size: size);
    return Positioned.fill(
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(m.at),
          tween: Tween(begin: 0.2, end: 1.0),
          duration: const Duration(milliseconds: 600),
          curve: Curves.elasticOut,
          builder: (c, v, _) => Center(
            child: Transform.scale(scale: v, child: Text(m.emoji, style: TextStyle(fontSize: size * 0.85))),
          ),
        ),
      ),
    );
  }

  Future<void> _blastCrowd() async {
    Navigator.of(context).maybePop();
    try {
      await supa.rpc('family_room_blast');
      if (mounted) toast(context, 'تم نشر دعوة الغرفة لكل أفراد العائلة 📣');
    } catch (e) {
      final s = '$e';
      if (mounted) toast(context, s.contains('cooldown') ? 'يمكنك النشر مرة كل 30 دقيقة' : s.contains('level 4') ? 'تحتاج مستوى نشاط 4' : friendlyError(e));
    }
  }

  /// صف المضيف: في غرف العائلة يظهر بجانبه «مايك العشيق» (مقعد 12)
  Widget _hostRow() {
    if (_look['family_id'] == null) return Center(child: _seat(0));
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      _seat(0),
      const SizedBox(width: 26),
      Column(mainAxisSize: MainAxisSize.min, children: [
        _seat(12),
      ]),
    ]);
  }

  /// مقعد رقم n. 0 = المضيف.
  Widget _seat(int n) => KeyedSubtree(key: seatKey(n), child: _seatInner(n));

  Widget _seatInner(int n) {
    final uid = _seats[n];
    final isHostSeat = n == 0;
    final size = kSeatAvatar; // نفس الحجم لكل المقاعد بما فيها المضيف (الروم الواسع)
    final st = _seatState[n];
    final closed = st?['closed'] == true;
    final seatMuted = st?['muted'] == true;
    final admin = _rank(_myRole) >= 2;

    if (uid == null) {
      return GestureDetector(
        onTap: () {
          if (isHostSeat) {
            if (widget.isHost) {
              _takeSeat(0);
            } else {
              toast(context, 'هذا المقعد للمضيف فقط');
            }
            return;
          }
          if (n == 12) {
            _takeSeat(12);
            return;
          }
          if (admin) {
            _seatMenu(n, closed: closed, muted: seatMuted);
            return;
          }
          if (closed) {
            toast(context, 'هذا المقعد مقفل');
            return;
          }
          _takeSeat(n);
        },
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _seatCircle(
            size,
            child: isHostSeat
                ? Icon(Icons.workspace_premium_rounded, size: 24, color: Colors.white.withValues(alpha: 0.6))
                : (closed && n != 12
                    ? _closedChair()
                    : Icon(Icons.add_rounded, size: 24, color: Colors.white.withValues(alpha: 0.7))),
            badge: (!closed && seatMuted && !isHostSeat) ? _micBadge(off: true) : null,
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
            decoration: BoxDecoration(
              color: const Color(0xB30A0E32),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0x80A0B9FF)),
            ),
            child: Text(isHostSeat ? 'المضيف' : (n == 12 ? 'العشيق' : '$n'),
                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ]),
      );
    }

    final prof = _profiles[uid];
    final name = (prof?['name'] ?? '...') as String;
    final p = _participantOf(uid);
    final speaking = p?.isSpeaking ?? false;
    final lkMuted = uid == myId ? !_micOn : (p?.isMuted ?? true);
    final forced = !SuperAdmins.has(uid) && (_flags[uid]?['muted'] == true || seatMuted);
    final away = n == 0 && uid == _hostId && uid != myId && _connected && p == null;
    final off = !away && (lkMuted || forced);
    final role = _roleOf(uid);
    return GestureDetector(
      onTap: () => _userSheet(uid, seat: n),
      child: SizedBox(
        width: 68,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: size + 14,
            height: size + 14,
            child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              _fxBehind(uid, size),
              MicSkin(skin: (_look['mic_skin'] ?? 'none') as String, url: _look['mic_skin_url'] as String?, size: size + 14),
              SizedBox(
                width: size,
                height: size,
                child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                  Opacity(opacity: away ? 0.4 : 1, child: prof == null ? SizedBox(width: size, height: size) : rowAvatar(prof, name, size, speaking: (speaking && !off) || (_songPlaying && _look['song_by'] == uid), ring: false, playIntro: true)),
                  if (away)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x99000000)),
                          child: const Center(child: Text('خارج', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900))),
                        ),
                      ),
                    ),
                ]),
              ),
              if (role == 'owner')
                const Positioned(top: -2, left: 2, child: Icon(Icons.workspace_premium_rounded, color: Color(0xFFFBBF24), size: 22)),
              if (role == 'mod')
                const Positioned(
                  top: 0,
                  left: 4,
                  child: CircleAvatar(radius: 10, backgroundColor: Color(0xFF2563EB), child: Icon(Icons.shield_rounded, size: 12, color: Colors.white)),
                ),
              if (speaking || off) PositionedDirectional(end: 2, bottom: 2, child: _micBadge(off: off)),
              _fxLayer(uid, size),
            ]),
          ),
          const SizedBox(height: 2),
          VipName(name,
              level: vipLevelOfRow(prof),
              maxLines: 1,
              style: TextStyle(fontSize: isHostSeat ? 12 : 10.5, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.95), shadows: const [Shadow(blurRadius: 4, color: Colors.black87)])),
        ]),
      ),
    );
  }

  // ---------------------------------------------------------------- شريط علوي

  Widget _topBar() {
    final title = (_look['title'] ?? widget.title) as String;
    final locked = _look['locked'] == true;
    final admin = _rank(_myRole) >= 2;
    Widget ib(IconData i, VoidCallback f, {String? tip, Widget? badge}) => IconButton(
          tooltip: tip,
          onPressed: f,
          padding: const EdgeInsets.symmetric(horizontal: 2),
          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
          visualDensity: VisualDensity.compact,
          icon: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: const Color(0x8C0C1034),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            alignment: Alignment.center,
            child: Stack(clipBehavior: Clip.none, children: [Icon(i, size: 18, color: Colors.white), if (badge != null) badge]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Text(_today(), style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.55))),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
        child: Row(children: [
          Flexible(
            child: GestureDetector(
              onTap: ActiveRoom.minimize,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: const Color(0x8C0C1034), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white.withValues(alpha: 0.16))),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.chevron_right_rounded, size: 22, color: Colors.white),
                  Container(width: 1, height: 18, margin: const EdgeInsets.symmetric(horizontal: 8), color: Colors.white30),
                  Flexible(
                    child: Text(title,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 6),
                  Icon(locked ? Icons.lock_rounded : Icons.vpn_key_outlined, size: 18, color: locked ? const Color(0xFFFDE68A) : Colors.white),
                ]),
              ),
            ),
          ),
          const Spacer(),
          _famActChip(),
          ib(Icons.person_outline_rounded, _membersSheet,
              tip: 'المتواجدون',
              badge: PositionedDirectional(
                  end: -4, bottom: -2, child: Text('${_participants.length}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)))),
          const RocketIcon(where: 'room', size: 30),
          if (admin) ib(Icons.settings_outlined, _adminSheet, tip: 'إعدادات الغرفة'),
          ib(Icons.reply_rounded, _shareRoom, tip: 'مشاركة'),
          ib(Icons.power_settings_new_rounded, _powerOverlay, tip: 'خروج'),
        ]),
      ),
    ]);
  }

  Widget _famActChip() {
    final fid = _look['family_id'] as String?;
    if (fid == null) return const SizedBox.shrink();
    if (_famActFor != fid) {
      _famActFor = fid;
      supa.rpc('family_room_info', params: {'p_family': fid}).then((r) {
        final lv = ((r as Map?)?['act'] as Map?)?['lvl'];
        if (mounted && lv is int) setState(() => _famActLvl = lv);
      }).catchError((_) {});
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      GestureDetector(
        onTap: () => showFamilyRoomSheet(context, fid),
        child: Container(
          margin: const EdgeInsetsDirectional.only(end: 6),
          padding: const EdgeInsets.fromLTRB(10, 3, 5, 3),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFFFB347), Color(0xFFFF7A59)]),
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [BoxShadow(color: Color(0x73FF8C50), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Text('الغرفة\nالمتقدمة', style: TextStyle(fontSize: 10.5, height: 1.1, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(width: 5),
            ActivityLevelBadge(lvl: _famActLvl < 1 ? 1 : _famActLvl, size: 28),
          ]),
        ),
      ),
      GestureDetector(
        onTap: () async {
          try {
            await supa.rpc('join_family_room', params: {'p_family': fid});
            if (mounted) toast(context, 'انضممت إلى الغرفة المتقدمة كضيف');
          } catch (e) {
            final m = '$e';
            if (mounted) {
              toast(context, m.contains('already member') ? 'أنت عضو في هذه العائلة' : m.contains('room full') ? 'الغرفة ممتلئة' : m.contains('suspended') ? 'العائلة موقوفة' : 'تعذر الانضمام');
            }
          }
        },
        child: Container(
          width: 36,
          height: 36,
          margin: const EdgeInsetsDirectional.only(end: 4),
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [BoxShadow(color: Color(0x4DFFFFFF), blurRadius: 12)]),
          child: const Icon(Icons.add_rounded, size: 24, color: Color(0xFFE2582C)),
        ),
      ),
    ]);
  }

  void _shareRoom() {
    final title = (_look['title'] ?? widget.title) as String;
    Clipboard.setData(ClipboardData(text: 'تعال إلى غرفة «$title» في تطبيق Hi Arabs'));
    toast(context, 'تم نسخ دعوة الغرفة');
  }

  Future<void> _powerOverlay() async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'إغلاق',
      barrierColor: Colors.black87,
      pageBuilder: (c, _, __) => SafeArea(
        child: Material(
          color: Colors.transparent,
          child: Stack(children: [
            Positioned.fill(child: GestureDetector(onTap: () => Navigator.pop(c))),
            Positioned(
              top: 60,
              left: 0,
              right: 0,
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _bigCircle(Icons.power_settings_new_rounded, 'خروج الغرفة', const Color(0xFFEF6B5E), () {
                  Navigator.pop(c);
                  _confirmLeave();
                }),
                _bigCircle(Icons.close_fullscreen_rounded, 'تصغير', _kInk, () {
                  Navigator.pop(c);
                  ActiveRoom.minimize();
                }),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _bigCircle(IconData i, String label, Color color, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
            child: Icon(i, size: 32, color: color),
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
        ]),
      );

  // ---------------------------------------------------------------- الخلاصة والشريط السفلي

  Widget _feed() {
    final bio = ((_look['bio'] as String?) ?? '').trim();
    final welcome = ((_look['welcome'] as String?) ?? '').trim();
    return Padding(
      padding: const EdgeInsets.only(left: 0),
      child: Builder(builder: (context) {
        final feed = _feedItems();
        return ListView.builder(
        reverse: true,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        itemCount: feed.length + 1,
        itemBuilder: (_, i) {
          if (i == feed.length) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFF080A28).withValues(alpha: 0.7), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withValues(alpha: 0.14))),
                child: Text(
                  bio.isNotEmpty ? bio : 'أهلاً بك في Hi Arabs. تحدّث بلطف واحترم الجميع، والمحتوى المسيء يؤدي إلى الحظر.',
                  style: const TextStyle(color: Color(0xFFFFE3A3), fontSize: 14, height: 1.7, fontWeight: FontWeight.w500),
                ),
              ),
              if (welcome.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: const Color(0xFF080A28).withValues(alpha: 0.7), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withValues(alpha: 0.14))),
                  child: Text('👋 $welcome', style: const TextStyle(color: Color(0xFFFFD75E), fontSize: 14)),
                ),
              ],
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 7, 8, 7),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(colors: [Color(0xE65A6EFF), Color(0xE68C5AFF)])),
                child: Row(children: [
                  const Icon(Icons.person_add_alt_1_rounded, size: 22),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('ادعُ أصدقاءك إلى الغرفة والدردشة', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14))),
                  GestureDetector(
                    onTap: _shareRoom,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                      child: const Text('ادعُ', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: Color(0xFF4A3FD0))),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 6),
            ]);
          }
          return _message(feed[i]);
        },
        );
      }),
    );
  }

  Widget _bottomBar() {
    final seated = _mySeat != null;
    final micOff = !seated || !_micOn || _iAmMuted;
    Widget plain(IconData i, VoidCallback f, {Color? color}) => IconButton(
          onPressed: f,
          iconSize: 24,
          visualDensity: VisualDensity.compact,
          icon: Icon(i, color: color ?? Colors.white),
        );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
        child: Row(children: [
          plain(_roomMuted ? Icons.volume_off_rounded : Icons.volume_up_outlined, _toggleRoomMute),
          plain(
            micOff ? Icons.mic_off_outlined : Icons.mic_none_rounded,
            seated && _connected
                ? () {
                    if (_iAmMuted) {
                      toast(context, 'تم كتم المايك الخاص بك');
                    } else {
                      _setMic(!_micOn);
                    }
                  }
                : () => toast(context, 'اجلس على مقعد للتحدث'),
          ),
          plain(Icons.sentiment_satisfied_alt_outlined, _emojiSheet),
          plain(Icons.chat_bubble_outline_rounded, _chatSheet),
          const Spacer(),
          GestureDetector(
            onTap: () => _giftSheet(),
            child: Container(
              width: 46,
              height: 46,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              child: Image.asset('assets/room_ui/gift.webp', fit: BoxFit.contain),
            ),
          ),
          GestureDetector(
            onTap: _openFarm,
            child: Container(
              width: 38,
              height: 38,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              child: Image.asset('assets/room_ui/farm.webp', fit: BoxFit.contain),
            ),
          ),
          GestureDetector(
            onTap: _menuSheet,
            child: SizedBox(width: 38, height: 38, child: Image.asset('assets/room_ui/menu.webp', fit: BoxFit.contain)),
          ),
        ]),
      ),
    );
  }

  Future<void> _chatSheet() async {
    if (_iAmChatBanned) {
      toast(context, 'تم حظرك من الكتابة في هذه الغرفة');
      return;
    }
    if (_look['chat_closed'] == true && _rank(_myRole) < 2) {
      toast(context, 'الكتابة مغلقة من صاحب الغرفة');
      return;
    }
    await _whiteSheet<void>(
      context,
      (c) => Padding(
        padding: EdgeInsets.fromLTRB(14, 14, 14, 14 + MediaQuery.of(c).viewInsets.bottom),
        child: Row(children: [
          IconButton(onPressed: () {
            Navigator.pop(c);
            _sendImage();
          }, icon: const Icon(Icons.image_outlined, color: _kViolet)),
          Expanded(
            child: TextField(
              controller: _input,
              autofocus: true,
              maxLength: 500,
              style: const TextStyle(color: _kInk),
              onSubmitted: (_) {
                Navigator.pop(c);
                _send();
              },
              decoration: const InputDecoration(hintText: 'اكتب رسالة...', counterText: ''),
            ),
          ),
          IconButton(
            onPressed: () {
              Navigator.pop(c);
              _send();
            },
            icon: const Icon(Icons.send_rounded, color: _kViolet),
          ),
        ]),
      ),
    );
  }

  Future<void> _emojiSheet() => showEmojiPicker(context, roomId: widget.roomId);

  // ---------------------------------------------------------------- قوائم عامة

  Widget _actGrid(List<_Act> acts, BuildContext c, {int cols = 4}) {
    final w = (MediaQuery.of(c).size.width - 32) / cols;
    return Wrap(runSpacing: 14, children: [
      for (final a in acts)
        SizedBox(
          width: w,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.pop(c);
              a.onTap();
            },
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(clipBehavior: Clip.none, children: [
                if (a.art != null)
                  SizedBox(width: 58, height: 58, child: Image.asset('assets/room_ui/${a.art}.webp', fit: BoxFit.contain))
                else
                  Container(
                    width: 46,
                    height: 46,
                    margin: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: a.tint ?? const Color(0xFFF4F6FB), borderRadius: BorderRadius.circular(14)),
                    child: Icon(a.icon, size: 26, color: a.color ?? _kInk),
                  ),
                if (a.badge != null)
                  Positioned(
                    top: -6,
                    right: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(10)),
                      child: Text(a.badge!, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                    ),
                  ),
              ]),
              const SizedBox(height: 6),
              Text(a.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, height: 1.25, color: _kInk)),
            ]),
          ),
        ),
    ]);
  }

  Future<void> _openFarm() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (c) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SizedBox(height: MediaQuery.of(c).size.height * 0.88, child: const FarmScreen()),
      ),
    );
  }

  /// قائمة المربعات (الزر السفلي الأيسر).
  Future<void> _menuSheet() async {
    final admin = _rank(_myRole) >= 2;
    await _whiteSheet<void>(
      context,
      (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _sheetTitle('ترفيه الغرفة'),
            _actGrid([
              _Act(Icons.agriculture_rounded, 'المزرعة', _openFarm, art: 'farm_m', color: const Color(0xFF16A34A), tint: const Color(0xFFDCFCE7)),
              if (_look['family_id'] != null && _rank(_myRole) >= 2 && _famActLvl >= 4)
                _Act(Icons.campaign_rounded, 'نشر الحشد', _blastCrowd, color: const Color(0xFFE2582C), tint: const Color(0xFFFFEDE5)),
              _Act(Icons.casino_rounded, 'لودو', () => Navigator.push(context, MaterialPageRoute(builder: (_) => LudoLobbyScreen(roomId: widget.roomId))), art: 'games', color: const Color(0xFF2563EB), tint: const Color(0xFFE0F2FE)),
            ], c),
            _sheetTitle('المزيد'),
            _actGrid([
              _Act(Icons.workspace_premium_rounded, 'VIP', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VipScreen())), art: 'vip', color: const Color(0xFFD97706), tint: const Color(0xFFFEF3C7)),
              _Act(Icons.storefront_rounded, 'المتجر', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen())), art: 'store', color: const Color(0xFFDB2777), tint: const Color(0xFFFCE7F3)),
              _Act(Icons.checkroom_rounded, 'مظهري', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LookScreen())), art: 'look', color: const Color(0xFF7C3AED), tint: const Color(0xFFEDE9FE)),
              if (!kPlay) _Act(Icons.diamond_outlined, 'شحن الجواهر', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChargeStoreScreen())), art: 'charge', color: const Color(0xFF0891B2), tint: const Color(0xFFE0F2FE)),
              _Act(Icons.monetization_on_rounded, 'عملات مجانية', () => showDailyReward(context, manual: true), art: 'coins', color: const Color(0xFFCA8A04), tint: const Color(0xFFFEF9C3)),
            ], c),
            _sheetTitle('أدوات الغرفة'),
            _actGrid([
              if (_iAmOwner) _Act(Icons.wallpaper_rounded, 'خلفية', _bgSheet, art: 'bg'),
              if (_canDj) _Act(Icons.music_note_rounded, 'الموسيقى', _musicSheet, art: 'music', tint: const Color(0xFFFCE7F3), color: const Color(0xFFDB2777)),
              _Act(Icons.image_outlined, 'صورة (VIP 3)', _sendImage, art: 'photo', tint: const Color(0xFFDCFCE7), color: const Color(0xFF16A34A)),
              if (_iAmOwner) _Act(Icons.mic_external_on_rounded, 'شكل المايك', _settingsSheet, art: 'mic'),
              if (admin) _Act(Icons.settings_outlined, 'إعدادات الغرفة', _adminSheet),
            ], c),
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- قائمة المقعد

  Future<void> _setSeat(int n, {required bool closed, required bool muted}) async {
    final prevSt = _seatState[n];
    final prevSeats = _seats;
    try {
      // فوري على شاشتي قبل وصول رد الخادم
      _r(() {
        _seatState[n] = {'room_id': widget.roomId, 'seat_no': n, 'closed': closed, 'muted': muted};
        if (closed) _seats = Map.of(_seats)..remove(n);
      });
      await supa.rpc('room_seat_set', params: {'p_room': widget.roomId, 'p_seat': n, 'p_closed': closed, 'p_muted': muted});
    } catch (e) {
      _r(() {
        if (prevSt == null) {
          _seatState.remove(n);
        } else {
          _seatState[n] = prevSt;
        }
        _seats = prevSeats;
      });
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _seatMenu(int n, {required bool closed, required bool muted}) async {
    await _whiteSheet<void>(
      context,
      (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
          child: _actGrid([
            _Act(Icons.mic_rounded, 'صعود', () => _takeSeat(n)),
            _Act(Icons.person_add_alt_1_outlined, 'دعوة', () => _pickInvite(n)),
            if (closed) _Act(Icons.event_seat_outlined, 'فتح', () => _setSeat(n, closed: false, muted: false)),
            if (!closed) _Act(muted ? Icons.mic_none_rounded : Icons.mic_off_outlined, muted ? 'إلغاء الكتم' : 'كتم', () => _setSeat(n, closed: false, muted: !muted)),
            if (!closed) _Act(Icons.block_flipped, 'قفل', () => _setSeat(n, closed: true, muted: false)),
          ], c),
        ),
      ),
    );
  }

  Future<void> _pickInvite(int seat) async {
    final seated = _seats.values.toSet();
    final cand = _participants.where((p) => !seated.contains(p.identity) && p.identity != myId).toList();
    if (cand.isEmpty) {
      toast(context, 'لا يوجد مستمعون لدعوتهم');
      return;
    }
    final uid = await _whiteSheet<String>(
      context,
      (c) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
          _sheetTitle('ادعُ إلى المقعد $seat'),
          for (final p in cand)
            ListTile(
              leading: rowAvatar(_profiles[p.identity], (_profiles[p.identity]?['name'] ?? p.name) as String, 38),
              title: Text((_profiles[p.identity]?['name'] ?? p.name) as String, style: const TextStyle(color: _kInk)),
              onTap: () => Navigator.pop(c, p.identity),
            ),
        ]),
      ),
    );
    if (uid == null) return;
    try {
      await supa.rpc('room_invite_seat', params: {'p_room': widget.roomId, 'p_to': uid, 'p_seat': seat});
      if (mounted) toast(context, 'تم إرسال الدعوة');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _membersSheet() async {
    final ps = _participants;
    await _whiteSheet<void>(
      context,
      (c) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
          _sheetTitle('المتواجدون (${ps.length})'),
          for (final p in ps)
            ListTile(
              leading: rowAvatar(_profiles[p.identity], (_profiles[p.identity]?['name'] ?? p.name) as String, 38),
              title: Text((_profiles[p.identity]?['name'] ?? (p.name.isNotEmpty ? p.name : '...')) as String, style: const TextStyle(color: _kInk)),
              onTap: () {
                Navigator.pop(c);
                _userSheet(p.identity);
              },
            ),
        ]),
      ),
    );
  }

  // ---------------------------------------------------------------- إعدادات الغرفة (أدمن)

  Future<void> _adminSheet() async {
    final owner = _iAmOwner;
    final title = TextEditingController(text: (_look['title'] ?? widget.title) as String);
    final bio = TextEditingController(text: (_look['bio'] as String?) ?? '');
    var tag = (_look['tag'] as String?) ?? 'لعبة';
    var welcome = (_look['welcome'] as String?) ?? '';
    await _whiteSheet<void>(
      context,
      (c) => StatefulBuilder(builder: (c, setS) {
        Widget row(String t, String v, VoidCallback f) => InkWell(
              onTap: f,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(children: [
                  Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _kInk)),
                  const Spacer(),
                  Text(v, style: const TextStyle(color: _kSoft, fontSize: 13)),
                  const Icon(Icons.chevron_left_rounded, color: _kSoft),
                ]),
              ),
            );
        final admin = _rank(_myRole) >= 2;
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Center(child: Text('أدمن الغرفة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _kInk))),
              if (owner) ...[
                const SizedBox(height: 14),
                const Text('اسم الغرفة', style: TextStyle(fontWeight: FontWeight.w800, color: _kInk)),
                const SizedBox(height: 8),
                TextField(controller: title, maxLength: 40, style: const TextStyle(color: _kInk), decoration: const InputDecoration(counterText: '')),
                const SizedBox(height: 8),
                const Text('بيان الغرفة', style: TextStyle(fontWeight: FontWeight.w800, color: _kInk)),
                const SizedBox(height: 8),
                TextField(
                    controller: bio,
                    maxLength: 300,
                    maxLines: 2,
                    style: const TextStyle(color: _kInk),
                    decoration: const InputDecoration(hintText: 'اكتب «تعليمات دخول» غرفتك الخاصة بك', counterText: '')),
                row('علامة الغرفة', tag, () async {
                  final t = await _tagSheet(tag);
                  if (t != null) setS(() => tag = t);
                }),
                const Divider(height: 1, color: _kLine),
                row('إعدادات الترحيب', welcome.isEmpty ? 'غير محرر' : 'محرر', () async {
                  final w = await _welcomeDialog(welcome);
                  if (w != null) setS(() => welcome = w);
                }),
                const Divider(height: 1, color: _kLine),
                row('وضع المايك', '${_micCount == 8 ? 'افتراضي' : '$_micCount مايك'}', () async {
                  await _micModeSheet();
                  setS(() {});
                }),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: GradButton(
                    label: 'حفظ',
                    onPressed: () async {
                      try {
                        await supa.rpc('room_set_info', params: {
                          'p_room': widget.roomId,
                          'p_title': title.text.trim(),
                          'p_bio': bio.text.trim(),
                          'p_tag': tag,
                          'p_welcome': welcome.trim(),
                        });
                        if (c.mounted) Navigator.pop(c);
                        if (mounted) toast(context, 'تم حفظ إعدادات الغرفة');
                      } catch (e) {
                        if (mounted) toast(context, friendlyError(e));
                      }
                    },
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (admin)
                _actGrid([
                  if (owner) _Act(Icons.manage_accounts_outlined, 'أدمن الغرفة', _modsSheet),
                  if (owner && _songUrl != null) _Act(Icons.music_off_outlined, 'قم بإيقاف وضع الموسيقى', () => _song('stop')),
                  if (owner) _Act(_look['locked'] == true ? Icons.lock_rounded : Icons.lock_outline_rounded, _look['locked'] == true ? 'تغيير القفل' : 'قفل الغرفة', _passDialog),
                  _Act(_look['chat_closed'] == true ? Icons.chat_outlined : Icons.speaker_notes_off_outlined, _look['chat_closed'] == true ? 'فتح الكتابة' : 'إغلاق الكتابة',
                      () => _roomFlag('chat_closed', _look['chat_closed'] != true)),
                  if (owner) _Act(_look['listen_ok'] == false ? Icons.hearing_disabled_outlined : Icons.hearing_outlined, _look['listen_ok'] == false ? 'السماح للمتفرج بالاستماع' : 'يسمح المتفرج بالاستماع',
                      () => _roomFlag('listen_ok', _look['listen_ok'] == false)),
                  if (owner) _Act(Icons.power_settings_new_rounded, 'إنهاء الغرفة', _endRoom, color: const Color(0xFFEF4444)),
                ], c),
            ]),
          ),
        );
      }),
    );
  }

  Future<void> _roomFlag(String key, bool on) async {
    try {
      await supa.rpc('room_set_flag', params: {'p_room': widget.roomId, 'p_key': key, 'p_on': on});
      _r(() => _look[key] = on);
      if (mounted) {
        toast(context, key == 'chat_closed' ? (on ? 'تم إغلاق الكتابة' : 'تم فتح الكتابة') : (on ? 'المتفرج يستمع' : 'منع المتفرج من الاستماع'));
      }
      _applySpeaker();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<String?> _tagSheet(String cur) async {
    const tags = ['مسابقة', 'لعبة', 'عائلة', 'أصدقاء', 'موسيقى', 'كرة القدم', 'لودو', 'القرآن', 'الأخرى'];
    var sel = cur;
    return _whiteSheet<String>(
      context,
      (c) => StatefulBuilder(builder: (c, setS) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('تحديد العلامات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _kInk)),
              const SizedBox(height: 4),
              const Text('تحديد العلامات للعثور على أصدقاء جدد', style: TextStyle(color: _kSoft, fontSize: 13)),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 10, children: [
                for (final t in tags)
                  GestureDetector(
                    onTap: () => setS(() => sel = t),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(color: sel == t ? _kViolet : const Color(0xFFF1F2F6), borderRadius: BorderRadius.circular(20)),
                      child: Text(t, style: TextStyle(color: sel == t ? Colors.white : _kSoft, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ]),
              const SizedBox(height: 20),
              SizedBox(width: double.infinity, child: GradButton(label: 'تم', onPressed: () => Navigator.pop(c, sel))),
            ]),
          ),
        );
      }),
    );
  }

  Future<String?> _welcomeDialog(String cur) async {
    final ctrl = TextEditingController(text: cur);
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('رسالة الترحيب'),
        content: TextField(controller: ctrl, maxLength: 200, maxLines: 3, decoration: const InputDecoration(hintText: 'تظهر لكل من يدخل الغرفة')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('تقديم')),
        ],
      ),
    );
  }

  Future<void> _passDialog() async {
    final locked = _look['locked'] == true;
    final ctrl = TextEditingController();
    final res = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(locked ? 'الغرفة مقفلة 🔒' : 'تعيين كلمة المرور للغرفة'),
        content: TextField(
          controller: ctrl,
          maxLength: 10,
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(hintText: '0/10', counterText: ''),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          if (locked) TextButton(onPressed: () => Navigator.pop(c, ''), child: const Text('فتح الغرفة')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('تقديم')),
        ],
      ),
    );
    if (res == null) return;
    if (res.isNotEmpty && res.length < 4) {
      if (mounted) toast(context, 'كلمة المرور من 4 إلى 10 أرقام');
      return;
    }
    if (res.isEmpty && !locked) return;
    try {
      await supa.rpc('set_room_password', params: {'p_room': widget.roomId, 'p_pass': res.isEmpty ? null : res});
      _r(() => _look['locked'] = res.isNotEmpty);
      if (mounted) toast(context, res.isNotEmpty ? 'تم قفل الغرفة 🔒' : 'تم فتح الغرفة 🔓');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _modsSheet() async {
    final mods = _flags.entries.where((e) => e.value['is_mod'] == true).map((e) => e.key).toList();
    await _whiteSheet<void>(
      context,
      (c) => StatefulBuilder(builder: (c, setS) {
        return SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
            const Center(child: Text('أدمن الغرفة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _kInk))),
            const SizedBox(height: 12),
            if (mods.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('لا يوجد أدمن بعد. اضغط على صورة عضو لتعيينه', style: TextStyle(color: _kSoft))),
              ),
            for (final uid in List.of(mods))
              ListTile(
                leading: IconButton(
                  onPressed: () async {
                    await _moderate(uid, 'mod', false);
                    setS(() => mods.remove(uid));
                  },
                  icon: const Icon(Icons.remove_circle_rounded, color: Color(0xFFF43F5E)),
                ),
                title: Text((_profiles[uid]?['name'] ?? '...') as String, textAlign: TextAlign.start, style: const TextStyle(color: _kInk, fontWeight: FontWeight.w700)),
                trailing: rowAvatar(_profiles[uid], (_profiles[uid]?['name'] ?? '...') as String, 40),
              ),
          ]),
        );
      }),
    );
  }

  Future<void> _micModeSheet() async {
    var sel = _micCount;
    final vip = await myVipLevel();
    if (!mounted) return;
    final n = await _whiteSheet<int>(
      context,
      (c) => StatefulBuilder(builder: (c, setS) {
        Widget mini(int k, String label, List<Widget> seats) => GestureDetector(
              onTap: () {
                if (k == 12 && vip < 4) {
                  toast(context, '12 مايك متاح من VIP 4');
                  return;
                }
                setS(() => sel = k);
              },
              child: Column(children: [
                Container(
                  height: 112,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF6D4AF0), Color(0xFF8B5CF6)]),
                    border: sel == k ? Border.all(color: _kViolet, width: 3) : null,
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: seats),
                ),
                const SizedBox(height: 6),
                Text(label, style: TextStyle(fontSize: 13, color: sel == k ? _kViolet : _kInk, fontWeight: FontWeight.w700)),
              ]),
            );
        Widget dot({bool host = false}) => Container(
              width: 16,
              height: 16,
              margin: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(shape: BoxShape.circle, color: host ? Colors.white : Colors.white.withValues(alpha: 0.28)),
            );
        Widget rowOf(int k, {bool host = false}) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < k; i++) dot(host: host && i == 0)]);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('وضع المايك', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _kInk)),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 14,
                mainAxisSpacing: 12,
                childAspectRatio: 1.35,
                children: [
                  mini(8, 'افتراضي', [rowOf(1, host: true), rowOf(4), rowOf(4)]),
                  mini(2, '2 مايك', [rowOf(2, host: true)]),
                  mini(12, '12 مايك (VIP 4)', [rowOf(4, host: true), rowOf(4), rowOf(4)]),
                ],
              ),
              const SizedBox(height: 8),
              const Text('عند تقليل العدد يُنزَل من يجلس على المقاعد المحذوفة', style: TextStyle(fontSize: 12, color: _kSoft)),
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: GradButton(label: 'حفظ', onPressed: () => Navigator.pop(c, sel))),
            ]),
          ),
        );
      }),
    );
    if (n == null || n == _micCount) return;
    try {
      await supa.rpc('set_room_mic_count', params: {'p_room': widget.roomId, 'p_count': n});
      if (mounted) toast(context, 'تم تغيير وضع المايك');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  // ---------------------------------------------------------------- بطاقة المستخدم

  Future<void> _userSheet(String uid, {int seat = -1}) async {
    final prof = _profiles[uid];
    final name = (prof?['name'] ?? '...') as String;
    final mine = uid == myId;
    final role = _roleOf(uid);
    final ownerActs = _iAmOwner && !mine && role != 'owner';
    final punish = _canPunish(uid);
    final fl = _flags[uid] ?? const <String, dynamic>{};
    final muted = fl['muted'] == true;
    final banned = fl['chat_banned'] == true;
    final isMod = fl['is_mod'] == true;
    await _whiteSheet<void>(
      context,
      (c) {
        void done(VoidCallback f) {
          Navigator.pop(c);
          f();
        }

        return _UserSheetBody(
          uid: uid,
          name: name,
          row: prof,
          mine: mine,
          isMod: isMod,
          canSetAdmin: ownerActs,
          onSetAdmin: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (d) => AlertDialog(
                title: Text(isMod ? 'هل تسحب إشرافه؟' : 'هل ستعينه أدمن الغرفة؟'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
                  FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('تأكيد')),
                ],
              ),
            );
            if (ok == true) {
              await _moderate(uid, 'mod', !isMod);
              if (mounted) toast(context, isMod ? 'تم سحب الإشراف' : 'تم تعيين أدمن الغرفة');
            }
          },
          onProfile: () => done(() => _openProfile(uid)),
          onLook: () => done(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const LookScreen()))),
          onGift: () => done(() => _giftSheet(to: uid)),
          onMagic: () => done(() => _magicSheet(uid)),
          onChat: () => done(() => Navigator.push(
              context, MaterialPageRoute(builder: (_) => ChatScreen(peerId: uid, peerName: name, peerAvatar: prof?['avatar_url'] as String?)))),
          admin: [
            if (punish) _Act(Icons.logout_rounded, 'طرد', () => _moderate(uid, 'kick', true), color: const Color(0xFFEF4444)),
            if (ownerActs && seat > 0) _Act(Icons.block_flipped, 'قفل', () async {
              await _kickSeat(seat);
              await _setSeat(seat, closed: true, muted: false);
            }),
            if (ownerActs && seat > 0) _Act(muted ? Icons.mic_none_rounded : Icons.mic_off_outlined, muted ? 'إلغاء كتم' : 'كتم', () => _moderate(uid, 'mute', !muted)),
            if (punish) _Act(banned ? Icons.chat_outlined : Icons.speaker_notes_off_outlined, banned ? 'السماح بالكلام' : 'حظر الكلام', () => _moderate(uid, 'chatban', !banned)),
            if ((ownerActs || mine) && seat > 0) _Act(Icons.mic_external_off_outlined, 'ترك المايك', () => mine ? _leaveSeat() : _kickSeat(seat)),
          ],
          pop: () => Navigator.pop(c),
        );
      },
    );
  }

  // ---------------------------------------------------------------- السحر المضحك

  Future<void> _magicSheet(String toUid) async {
    var items = <Map<String, dynamic>>[];
    var gold = 0;
    await EmojiCatalog.load(force: true);
    final newMagic = <Map<String, dynamic>>[
      for (final p in EmojiCatalog.packsOf('magic')) ...EmojiCatalog.itemsOf('${p['id']}'),
    ];
    try {
      items = List<Map<String, dynamic>>.from(await supa.from('room_magic').select().eq('active', true).order('sort'));
      final w = await supa.from('wallets').select('gold').eq('user_id', myId).maybeSingle();
      gold = (w?['gold'] as num?)?.toInt() ?? 0;
    } catch (_) {}
    if (!mounted) return;
    await _whiteSheet<void>(
      context,
      (c) => StatefulBuilder(builder: (c, setS) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('سحر مضحك', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _kInk)),
                const Spacer(),
                Text('🪙 $gold', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFB45309))),
              ]),
              const SizedBox(height: 4),
              Text('يظهر فوق صورته في الغرفة أمام الجميع', style: TextStyle(color: _kSoft, fontSize: 12)),
              const SizedBox(height: 14),
              if (newMagic.isNotEmpty) ...[
                EmojiItemGrid(
                  items: newMagic,
                  onTap: (it) async {
                    try {
                      await supa.rpc('send_emoji', params: {'p_room': widget.roomId, 'p_item': it['id'], 'p_to': toUid});
                      if (c.mounted) Navigator.pop(c);
                    } catch (e) {
                      final t = e.toString().contains('not enough') ? 'رصيدك لا يكفي' : friendlyError(e);
                      if (c.mounted) showSendError(c, t);
                    }
                  },
                ),
                const SizedBox(height: 10),
              ],
              Wrap(runSpacing: 12, children: [
                for (final m in items)
                  SizedBox(
                    width: (MediaQuery.of(c).size.width - 32) / 4,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        try {
                          final g = await supa.rpc('send_magic', params: {'p_room': widget.roomId, 'p_to': toUid, 'p_code': m['code']});
                          if (c.mounted) Navigator.pop(c);
                          _refreshMessages();
                          if (mounted) toast(context, 'تم الإرسال، رصيدك $g 🪙');
                        } catch (e) {
                          final t = e.toString().contains('not enough gold') ? 'رصيدك من العملات الذهبية لا يكفي' : friendlyError(e);
                          if (mounted) toast(context, t);
                        }
                      },
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 54,
                          height: 54,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: const Color(0xFFF4F6FB), borderRadius: BorderRadius.circular(16)),
                          child: Text('${m['emoji']}', style: const TextStyle(fontSize: 30)),
                        ),
                        const SizedBox(height: 4),
                        Text('${m['name']}', style: const TextStyle(fontSize: 12, color: _kInk)),
                        Text('🪙 ${m['price']}', style: const TextStyle(fontSize: 11, color: Color(0xFFB45309), fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
              ]),
            ]),
          ),
        );
      }),
    );
  }

  /// أحداث الرسائل: سحر مضحك ودعوة للمايك (الأولى تُهمل عند أول تحميل).
  void _detectEvents(List<Map<String, dynamic>> rows) {
    final ev = rows.where((r) => r['kind'] == 'magic' || r['kind'] == 'invite' || r['kind'] == 'emoji').toList()
      ..sort((a, b) => (a['id'] as num).compareTo(b['id'] as num));
    final maxId = ev.isEmpty ? 0 : (ev.last['id'] as num).toInt();
    if (_lastEvId == -1) {
      _lastEvId = maxId;
      return;
    }
    final fresh = ev.where((r) => (r['id'] as num).toInt() > _lastEvId).toList();
    if (fresh.isEmpty) return;
    _lastEvId = maxId;
    for (final r in fresh) {
      final meta = (r['meta'] is Map) ? Map<String, dynamic>.from(r['meta'] as Map) : <String, dynamic>{};
      final to = '${meta['to']}';
      if (r['kind'] == 'emoji') {
        _showEmojiFx(to, meta);
      } else if (r['kind'] == 'magic') {
        final fx = _Fx('${meta['emoji'] ?? r['body']}');
        _r(() => _magicFx[to] = fx);
        Timer(const Duration(seconds: 3), () {
          if (mounted && _magicFx[to] == fx) _r(() => _magicFx.remove(to));
        });
      } else if (r['kind'] == 'invite' && to == myId) {
        _inviteDialog((meta['seat'] as num?)?.toInt() ?? 1);
      }
    }
  }

  /// يحمّل الحركة أولاً ثم يبدأ عدّ مدتها، حتى لا تنتهي المدة قبل أن تظهر.
  Future<void> _showEmojiFx(String to, Map<String, dynamic> meta) async {
    try {
      for (final u in [meta['url'], meta['result_url']]) {
        if (u is String && u.isNotEmpty) await SvgaMovie.load(u).timeout(const Duration(seconds: 20));
      }
    } catch (_) {}
    if (!mounted) return;
    final fx = _Fx('', meta: meta);
    _r(() => _magicFx[to] = fx);
    Timer(Duration(milliseconds: emojiFxDurationMs(meta)), () {
      if (mounted && _magicFx[to] == fx) _r(() => _magicFx.remove(to));
    });
  }

  Future<void> _inviteDialog(int seat) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('دعوة إلى المايك'),
        content: Text('دعاك مشرف الغرفة للصعود إلى المقعد $seat'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('رفض')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('قبول')),
        ],
      ),
    );
    if (ok == true) await _takeSeat(seat);
  }
}

/// محتوى بطاقة المستخدم (قائمة بيضاء من الأسفل).
class _UserSheetBody extends StatefulWidget {
  final String uid, name;
  final Map<String, dynamic>? row;
  final bool mine, isMod, canSetAdmin;
  final VoidCallback onSetAdmin, onProfile, onLook, onGift, onMagic, onChat, pop;
  final List<_Act> admin;
  const _UserSheetBody({
    required this.uid,
    required this.name,
    required this.row,
    required this.mine,
    required this.isMod,
    required this.canSetAdmin,
    required this.onSetAdmin,
    required this.onProfile,
    required this.onLook,
    required this.onGift,
    required this.onMagic,
    required this.onChat,
    required this.admin,
    required this.pop,
  });

  @override
  State<_UserSheetBody> createState() => _UserSheetBodyState();
}

class _UserSheetBodyState extends State<_UserSheetBody> {
  Map<String, dynamic> _d = {};
  List<String> _titles = [];
  int _honor = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    fetchHonor(widget.uid).then((v) {
      if (mounted) setState(() => _honor = v);
    });
    () async {
      try {
        final r = await supa.rpc('get_profile', params: {'p_id': widget.uid}) as List;
        if (r.isNotEmpty && mounted) setState(() => _d = Map<String, dynamic>.from(r.first as Map));
      } catch (_) {}
      try {
        final t = await supa.from('user_titles').select('code').eq('user_id', widget.uid);
        if (mounted) setState(() => _titles = List<Map<String, dynamic>>.from(t).map((e) => '${e['code']}').toList());
      } catch (_) {}
    }();
  }

  Future<void> _follow() async {
    if (_busy) return;
    setState(() => _busy = true);
    final f = _d['is_following'] == true;
    try {
      await supa.rpc(f ? 'unfollow_user' : 'follow_user', params: {'p_id': widget.uid});
      _d['is_following'] = !f;
      _d['followers'] = ((_d['followers'] as num?)?.toInt() ?? 0) + (f ? -1 : 1);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _act(IconData i, String t, VoidCallback f, {Color? color, Color? bg}) {
    return Expanded(
      child: InkWell(
        onTap: f,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: bg ?? (color ?? _kInk).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18)),
            child: Icon(i, size: 28, color: color ?? _kInk),
          ),
          const SizedBox(height: 4),
          Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: _kInk)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vl = vipLevelOfRow(widget.row);
    final age = (_d['age'] as num?)?.toInt();
    final followers = (_d['followers'] as num?)?.toInt();
    final following = _d['is_following'] == true;
    final country = ((_d['nationality'] ?? widget.row?['nationality']) as String?) ?? '';
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(alignment: Alignment.topCenter, clipBehavior: Clip.none, children: [
            Container(
              height: 92,
              margin: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(colors: [Color(0xFF6C7CFF), Color(0xFFB36BFF), Color(0xFFFF8FB8)]),
              ),
              alignment: AlignmentDirectional.topStart,
              child: widget.canSetAdmin
                  ? IconButton(
                      onPressed: widget.onSetAdmin,
                      icon: Icon(Icons.person_add_alt_1_rounded, color: widget.isMod ? const Color(0xFFFFD36B) : Colors.white70, size: 26),
                    )
                  : null,
            ),
            if (!widget.mine)
              PositionedDirectional(
                top: 10,
                end: 20,
                child: SafetyMenu(uid: widget.uid, name: widget.name, where: 'غرفة صوتية', color: Colors.white),
              ),
            Positioned(
              top: 46,
              child: GestureDetector(
                onTap: widget.onProfile,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(colors: [Color(0xFFFFD36B), Color(0xFFFF9E5E), Color(0xFFFFD36B), Color(0xFFFFF3C0), Color(0xFFFFD36B)]),
                    boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 14, offset: Offset(0, 5))],
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    child: rowAvatar(widget.row, widget.name, 72),
                  ),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 62),
          VipName(widget.name, level: vl, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _kInk)),
          const SizedBox(height: 6),
          Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, children: [
            Text(followers == null ? ' ' : '$followers متابعين', style: const TextStyle(color: _kSoft, fontSize: 13)),
            if (country.isNotEmpty) Text(country, style: const TextStyle(color: _kSoft, fontSize: 13)),
            if (age != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(color: const Color(0xFFE0F2FE), borderRadius: BorderRadius.circular(12)),
                child: Text('$age', style: const TextStyle(color: Color(0xFF0369A1), fontWeight: FontWeight.w800, fontSize: 12)),
              ),
          ]),
          const SizedBox(height: 8),
          Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 4, children: [
            if (vl > 0) VipBadge(level: vl, height: 26, tappable: true),
            if (SuperAdmins.has(widget.uid)) const SuperBadge(height: 26),
            GestureDetector(onTap: () => showHonorSheet(context, _honor), child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (SuperAdmins.has(widget.uid)) const SuperHonor(size: 30),
              HonorBadge(idx: honorOf(_honor).idx, size: 30),
            ])),
            GiftBadgesStrip(userId: widget.uid),
            UserFamilyStrip(userId: widget.uid, height: 30),
            VipNameBadge(level: vl, name: widget.name, height: 30),
            if ((widget.row?['verified'] ?? _d['verified']) == true)
              const Icon(Icons.verified_rounded, color: Color(0xFF4DA3FF), size: 28),
          ]),
          const SizedBox(height: 12),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFF4F6FB), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('الألقاب', style: TextStyle(fontWeight: FontWeight.w800, color: _kInk)),
                const Spacer(),
                Text('الألقاب: ${_titles.length}', style: const TextStyle(color: _kSoft, fontSize: 12)),
              ]),
              const SizedBox(height: 8),
              if (_titles.isEmpty && !SuperAdmins.has(widget.uid))
                const Text('لا توجد ألقاب بعد', style: TextStyle(color: _kSoft, fontSize: 12.5))
              else
                TitlesRow(codes: _titles, height: 34, superAdmin: SuperAdmins.has(widget.uid)),
            ]),
          ),
          const SizedBox(height: 14),
          if (!widget.mine)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                _act(following ? Icons.check_circle_rounded : Icons.add_circle_rounded, following ? 'تتابعه' : 'متابعة', _busy || _d.isEmpty ? () {} : _follow, color: _kViolet),
                _act(Icons.sentiment_very_satisfied_rounded, 'سحر مضحك', widget.onMagic, color: const Color(0xFFF59E0B)),
                _act(Icons.card_giftcard_rounded, 'إرسال الهدية', widget.onGift, color: const Color(0xFFF97316)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: GestureDetector(
                      onTap: widget.onChat,
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(color: const Color(0xFFFF5C9A), borderRadius: BorderRadius.circular(23)),
                        alignment: Alignment.center,
                        child: const Text('دردشة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                ),
              ]),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                _act(Icons.person_rounded, 'الملف', widget.onProfile, color: _kViolet),
                _act(Icons.checkroom_rounded, 'مظهري', widget.onLook, color: const Color(0xFFF59E0B)),
              ]),
            ),
          if (widget.admin.isNotEmpty) ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                for (final a in widget.admin)
                  _act(a.icon, a.label, () {
                    widget.pop();
                    a.onTap();
                  }, color: a.color),
              ]),
            ),
          ],
          const SizedBox(height: 18),
        ]),
      ),
    );
  }
}
