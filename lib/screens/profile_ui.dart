part of 'profile_screen.dart';

// واجهة الملف الشخصي الجديدة: غلاف + إطار + شارات + تبويبات + شريط إجراءات.

extension _ProfileUi on _ProfileScreenState {
  Future<void> _loadRel() async {
    if (_isMe) return;
    try {
      final st = await supa.rpc('friend_state', params: {'p_id': widget.userId});
      _r(() => _friend = '$st');
    } catch (_) {}
    try {
      final r = await supa.rpc('user_room', params: {'p_id': widget.userId}) as List;
      _r(() => _liveRoom = r.isEmpty ? null : Map<String, dynamic>.from(r.first as Map));
    } catch (_) {}
  }

  Widget _pill(Widget child, {VoidCallback? onTap}) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(16)),
          child: child,
        ),
      );

  Widget _head2(Map<String, dynamic> p) {
    final top = MediaQuery.paddingOf(context).top;
    final h = MediaQuery.sizeOf(context).height;
    final cover = (p['cover_url'] ?? '') as String;
    final av = (p['avatar_url'] ?? '') as String;
    final img = cover.isNotEmpty ? cover : av;
    final g = (p['gender'] ?? '').toString();
    final female = g.contains('أنثى') || g.toLowerCase().contains('female');
    final male = g.contains('ذكر') || g.toLowerCase() == 'male';
    final age = p['age'];
    final lvl = activeVipLevel(p, _vipLevel);
    _maybePlayMusic(lvl);
    final name = p['name'] as String;
    final honor = honorOf(_honor);
    final height = (h * 0.5).clamp(380.0, 470.0);
    return SizedBox(
      height: top + height,
      child: Stack(fit: StackFit.expand, children: [
        if (img.isNotEmpty)
          Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _defaultCover())
        else
          _defaultCover(),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x66000000), Color(0x00000000), Color(0x55000000), Color(0xCC000000)],
              stops: [0, 0.3, 0.6, 1],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, top + 8, 16, 34),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (!widget.embedded) _topBtn(Icons.chevron_right_rounded, () => Navigator.pop(context)),
              const Spacer(),
              if (_musicStarted && !widget.embedded) ...[
                _topBtn(_musicOn ? Icons.music_note_rounded : Icons.music_off_rounded, _toggleMusic),
                const SizedBox(width: 8),
              ],
              if (_isMe) ...[
                _topBtn(Icons.edit_rounded, _edit),
                const SizedBox(width: 8),
              ],
              _topBtn(Icons.more_horiz_rounded, _menu),
            ]),
            const Spacer(),
            // صورة الحساب بالإطار — كبيرة قرب الأعلى
            SizedBox(
              width: 100,
              height: 100,
              child: Center(
            child: FramedAvatar(
              size: 54,
              frameUrl: _frameUrl,
              selFrame: _selFrame,
              vipLevel: lvl,
              child: Container(
                width: 54,
                height: 54,
                padding: EdgeInsets.all(_hasFrame(lvl) ? 0 : 3),
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _hasFrame(lvl) ? Colors.transparent : Colors.white,
                    gradient: _hasFrame(lvl) ? null : const LinearGradient(colors: [Color(0xFFFFE082), Color(0xFFA855F7)])),
                child: ClipOval(
                  child: (lvl > 0 && (_animUrl ?? '').isNotEmpty)
                      ? Image.network(_animUrl!,
                          fit: BoxFit.cover, width: 54, height: 54, errorBuilder: (_, __, ___) => _avatarFallback(name))
                      : av.isEmpty
                          ? _avatarFallback(name)
                          : Image.network(av,
                              fit: BoxFit.cover, width: 54, height: 54, errorBuilder: (_, __, ___) => _avatarFallback(name)),
                ),
              ),
            ))),
            SizedBox(height: _hasFrame(lvl) ? 6 : 8),
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (age != null || male || female) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFCFEAFF), borderRadius: BorderRadius.circular(14)),
                  child: Text('${age ?? ''} ${female ? '♀' : (male ? '♂' : '')}'.trim(),
                      style: TextStyle(
                          color: female ? const Color(0xFFE0407F) : const Color(0xFF2B8CF0), fontWeight: FontWeight.w900, fontSize: 13)),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(blurRadius: 6, color: Colors.black87)])),
              ),
              if (p['verified'] == true) ...[
                const SizedBox(width: 5),
                const Icon(Icons.verified_rounded, color: Color(0xFF4DA3FF), size: 20),
              ],
              if (lvl >= 2) ...[
                const SizedBox(width: 6),
                _adminChip(lvl),
              ],
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              _pill(
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.copy_rounded, size: 14, color: Colors.white70),
                    const SizedBox(width: 6),
                    Text('ID: ${p['num']}',
                        textDirection: TextDirection.ltr, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                  ]), onTap: () {
                Clipboard.setData(ClipboardData(text: '${p['num']}'));
                toast(context, 'تم نسخ الرقم');
              }),
              _pill(Text('${p['followers'] ?? 0} متابعين', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                  onTap: () => _openFollows(true)),
            ]),
            const SizedBox(height: 10),
            // الشارات: رتبة الشرف + أوسمة VIP للحساب الفعلية
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              GestureDetector(
                onTap: () => showHonorSheet(context, _honor),
                child: HonorBadge(idx: honor.idx, size: 44),
              ),
              if (lvl > 0) VipBadge(level: lvl, height: 46),
            ]),
          ]),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: -1,
          child: Container(
            height: 22,
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
          ),
        ),
      ]),
    );
  }

  Widget _tabsBar() {
    final tabs = <String>['منشورات', 'الملف الشخصي', 'الشرف', 'العلاقة'];
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      child: Row(children: [
          for (var i = 0; i < tabs.length; i++)
            Expanded(child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _r(() => _tab2 = i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(tabs[i],
                      style: TextStyle(
                          fontSize: _tab2 == i ? 15 : 14,
                          fontWeight: _tab2 == i ? FontWeight.w900 : FontWeight.w600,
                          color: _tab2 == i ? const Color(0xFF1F2937) : const Color(0xFF9CA3AF))),
                  const SizedBox(height: 4),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: _tab2 == i ? 22 : 0,
                    height: 3,
                    decoration: BoxDecoration(color: const Color(0xFF1F2937), borderRadius: BorderRadius.circular(2)),
                  ),
                ]),
              ),
            )),
        ]),
    );
  }

  // ---- واجهة «أنا»: غلاف + إحصاءات + بطاقات + شبكة. الهدايا والألقاب في الملف الشخصي فقط (زر <) ----
  Widget _meStat(String l, Object v, VoidCallback? f) => Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: f,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$v',
                style: const TextStyle(
                    color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 6, color: Colors.black87)])),
            const SizedBox(height: 2),
            Text(l, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
          ]),
        ),
      );

  Widget _meView(Map<String, dynamic> p) {
    final top = MediaQuery.paddingOf(context).top;
    final cover = (p['cover_url'] ?? '') as String;
    final av = (p['avatar_url'] ?? '') as String;
    final img = cover.isNotEmpty ? cover : av;
    final name = p['name'] as String;
    final lvl = activeVipLevel(p, _vipLevel);
    return Container(
      color: const Color(0xFFF6F7FB),
      child: Column(children: [
        SizedBox(
          height: top + 244,
          child: Stack(fit: StackFit.expand, children: [
            if (img.isNotEmpty)
              Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _defaultCover())
            else
              _defaultCover(),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0xAA000000)],
                  stops: [0, 0.3, 0.55, 1],
                ),
              ),
            ),
            Positioned(left: 16, top: top + 12, child: _topBtn(Icons.edit_rounded, _edit)),
            Positioned(
              left: 6,
              top: top + 100,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: widget.userId))),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(color: Color(0x66000000), shape: BoxShape.circle),
                  child: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 26),
                ),
              ),
            ),
            Positioned(
              left: 56,
              right: 96,
              top: top + 42,
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            shadows: [Shadow(blurRadius: 6, color: Colors.black87)])),
                  ),
                  if (p['verified'] == true) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.verified_rounded, color: Color(0xFF4DA3FF), size: 18),
                  ],
                ]),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: '${p['num']}'));
                    toast(context, 'تم نسخ الرقم');
                  },
                  child: Text('ID: ${p['num']}',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
            Positioned(
              right: 16,
              top: top + 56,
              child: Container(
                width: 70,
                height: 70,
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                child: ClipOval(
                  child: av.isEmpty
                      ? _avatarFallback(name)
                      : Image.network(av, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _avatarFallback(name)),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 12,
              child: Row(children: [
                _meStat('الزوار', p['visits'] ?? 0,
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VisitorsScreen()))),
                _meStat('يتابع', p['following'] ?? 0, () => _openFollows(false)),
                _meStat('المتابعون', p['followers'] ?? 0, () => _openFollows(true)),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 120),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _summaryCards(p),
            const SizedBox(height: 10),
            _inviteCard(),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 1))],
              ),
              child: _featureGrid(p),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _emptyNote(IconData i, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Column(children: [
            Icon(i, size: 54, color: const Color(0xFFD4D4E0)),
            const SizedBox(height: 10),
            Text(t, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF9AA0AE), fontSize: 15, height: 1.6)),
          ]),
        ),
      );

  Widget _tabBody(Map<String, dynamic> p) {
    final photos = _plist('photos');
    switch (_tab2) {
      case 0:
        if (photos.isEmpty) return _emptyNote(Icons.photo_library_outlined, _isMe ? 'لم تنشر صوراً بعد.\nأضفها من تعديل الملف' : 'لا توجد منشورات');
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _infoSection(p, showAbout: false),
        );
      case 2:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 6),
          HonorSummary(pts: _honor),
          const SizedBox(height: 12),
          _giftsCard(),
          if (_titles.isNotEmpty) ...[
            _sec('الألقاب'),
            TitlesRow(codes: _titles, height: 40),
          ],
        ]);
      case 3:
        final c = _couple;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 6),
          if (c == null) _emptyNote(Icons.favorite_border_rounded, 'لا توجد علاقة معلنة') else _coupleCard(),
        ]);
      case 4:
        if (!_isMe) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 6),
          _summaryCards(p),
          const SizedBox(height: 10),
          _inviteCard(),
          const SizedBox(height: 14),
          _featureGrid(p),
        ]);
      default:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _infoSection(p, showPhotos: false),
          const SizedBox(height: 12),
          Row(children: [
            _statChip('الزوار', p['visits'] ?? 0,
                _isMe ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VisitorsScreen())) : null),
            const SizedBox(width: 8),
            _statChip('يتابع', p['following'] ?? 0, () => _openFollows(false)),
            const SizedBox(width: 8),
            _statChip('المتابعون', p['followers'] ?? 0, () => _openFollows(true)),
          ]),
        ]);
    }
  }

  Widget _statChip(String l, Object v, VoidCallback? f) => Expanded(
        child: GestureDetector(
          onTap: f,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: const Color(0xFFF4F6FB), borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              Text('$v', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Color(0xFF1F2937))),
              Text(l, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
            ]),
          ),
        ),
      );

  // ---------------------------------------------------------------- شريط الإجراءات

  Future<void> _friendAction() async {
    if (_relBusy) return;
    final id = widget.userId;
    if (_friend == 'friends' || _friend == 'sent') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(_friend == 'friends' ? 'إزالة الصديق؟' : 'إلغاء طلب الصداقة؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('لا')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('نعم')),
          ],
        ),
      );
      if (ok != true) return;
    }
    _r(() => _relBusy = true);
    try {
      if (_friend == 'none') {
        final st = await supa.rpc('friend_request', params: {'p_to': id});
        _r(() => _friend = '$st');
        if (mounted) toast(context, st == 'friends' ? 'أصبحتما صديقين' : 'تم إرسال طلب الصداقة');
      } else if (_friend == 'received') {
        await supa.rpc('friend_respond', params: {'p_from': id, 'p_accept': true});
        _r(() => _friend = 'friends');
        if (mounted) toast(context, 'أصبحتما صديقين');
      } else {
        await supa.rpc('friend_remove', params: {'p_id': id});
        _r(() => _friend = 'none');
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
      await _loadRel();
    } finally {
      _r(() => _relBusy = false);
    }
  }

  Future<void> _goRoom({required bool gift}) async {
    final r = _liveRoom;
    if (r == null) {
      toast(context, 'الهدايا تُرسل داخل الغرف، وهذا المستخدم ليس في غرفة الآن');
      return;
    }
    await openRoom(context, r);
    if (gift) {
      Future.delayed(const Duration(milliseconds: 600), () {
        // الغرفة هي التي تعرض واجهة الهدايا
      });
    }
  }

  Widget _barItem(Widget icon, String label, VoidCallback? onTap) => Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(height: 40, child: Center(child: icon)),
              const SizedBox(height: 3),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: Color(0xFF4B5563), fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );

  Widget _bar2(Map<String, dynamic> p) {
    final f = p['is_following'] == true;
    final fl = _friend;
    final friendLabel = fl == 'friends' ? 'صديقان' : (fl == 'sent' ? 'تم الإرسال' : (fl == 'received' ? 'قبول الطلب' : 'طلب الصداقة'));
    return Container(
      padding: EdgeInsets.fromLTRB(10, 4, 10, 4 + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 16, offset: const Offset(0, -4))],
      ),
      child: Row(children: [
        _barItem(
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), gradient: const LinearGradient(colors: [Color(0xFFFF8FB8), Color(0xFFFFC857)])),
              child: const Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 26),
            ),
            'هدية',
            () => _goRoom(gift: true)),
        if (_liveRoom != null)
          _barItem(const Icon(Icons.meeting_room_rounded, size: 34, color: Color(0xFF9CA3AF)), 'غرفة', () => _goRoom(gift: false)),
        _barItem(
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(shape: BoxShape.circle, color: f ? const Color(0xFFE5E7EB) : const Color(0xFF6D4AF0)),
              child: Icon(f ? Icons.check_rounded : Icons.add_rounded, color: f ? const Color(0xFF4B5563) : Colors.white, size: 28),
            ),
            f ? 'تتابعه' : 'متابعة +',
            _toggleFollow),
        _barItem(
            Icon(fl == 'friends' ? Icons.people_alt_rounded : (fl == 'sent' ? Icons.hourglass_top_rounded : Icons.person_add_alt_1_rounded),
                size: 36, color: fl == 'sent' ? const Color(0xFF9CA3AF) : const Color(0xFF3B9BFF)),
            friendLabel,
            _relBusy ? null : _friendAction),
        _barItem(
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: const Color(0xFFFF4FA3)),
              child: const Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 24),
            ),
            'دردشة',
            () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => ChatScreen(peerId: p['id'] as String, peerName: p['name'] as String, peerAvatar: p['avatar_url'] as String?)))),
      ]),
    );
  }
}
