part of 'profile_screen.dart';

// واجهة الملف الشخصي الجديدة: غلاف + إطار + شارات + تبويبات + شريط إجراءات.

extension _ProfileUi on _ProfileScreenState {
  Future<void> _loadRel() async {
    try {
      final r = await supa.rpc('forum_user_posts', params: {'p_user': widget.userId, 'p_limit': 20});
      _r(() => _userPosts = List<Map<String, dynamic>>.from(r as List));
    } catch (_) {}
    if (_isMe) {
      try {
        final f = await supa.rpc('my_friends');
        _r(() => _myFriends = List<Map<String, dynamic>>.from(f as List));
      } catch (_) {}
      return;
    }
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
    final img = av;
    final g = (p['gender'] ?? '').toString();
    final female = g.contains('أنثى') || g.toLowerCase().contains('female');
    final male = g.contains('ذكر') || g.toLowerCase() == 'male';
    final age = p['age'];
    final lvl = activeVipLevel(p, _vipLevel);
    _maybePlayMusic(lvl);
    final name = p['name'] as String;
    final honor = honorOf(_honor);
    // الارتفاع يكبر مع الألقاب وشارة العائلة كي لا تُزاح الصورة والإطار عن مكانها
    final height = (h * 0.44).clamp(330.0, 380.0) + 44 + (_titles.isNotEmpty ? 42 : 0);
    return SizedBox(
      height: top + height,
      child: Stack(fit: StackFit.expand, children: [
        if (img.isNotEmpty)
          NetImage(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: const Color(0xFF3B2A5A)))
        else
          Container(color: const Color(0xFF3B2A5A)),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xAA000000), Color(0x88000000), Color(0x99000000), Color(0xDD000000)],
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
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            // صورة الحساب بالإطار — كبيرة قرب الأعلى
            SizedBox(
              width: 100,
              height: 100,
              child: Center(
            child: FramedAvatar(
              size: kStdAvatar,
              frameUrl: _frameUrl,
              selFrame: _selFrame,
              vipLevel: lvl,
              honorPts: _honor,
              child: Container(
                width: kStdAvatar,
                height: kStdAvatar,
                decoration: const BoxDecoration(shape: BoxShape.circle),
                child: ClipOval(
                  child: (lvl > 0 && (_animUrl ?? '').isNotEmpty)
                      ? NetImage(_animUrl!,
                          fit: BoxFit.cover, width: 54, height: 54, errorBuilder: (_, __, ___) => _avatarFallback(name))
                      : av.isEmpty
                          ? _avatarFallback(name)
                          : NetImage(av,
                              fit: BoxFit.cover, width: 54, height: 54, errorBuilder: (_, __, ___) => _avatarFallback(name)),
                ),
              ),
            ))),
              const SizedBox(width: 4),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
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
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(name,
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          shadows: [Shadow(blurRadius: 6, color: Colors.black87)])),
                ),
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
                  const SizedBox(height: 6),
                ]),
              ),
            ]),
            const SizedBox(height: 6),
            // الشارات: رتبة الشرف + أوسمة VIP للحساب الفعلية
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              GestureDetector(
                onTap: () => showHonorSheet(context, _honor),
                child: HonorBadge(idx: honor.idx, size: 34),
              ),
              if (lvl > 0) VipBadge(level: lvl, height: 30),
              UserFamilyStrip(userId: widget.userId, height: 34),
            ]),
            if (_titles.isNotEmpty) ...[
              const SizedBox(height: 8),
              Align(alignment: AlignmentDirectional.centerStart, child: TitlesRow(codes: _titles, height: 30)),
            ],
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
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Text(tabs[i],
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: _tab2 == i ? FontWeight.w900 : FontWeight.w700,
                          color: _tab2 == i ? const Color(0xFF4F46E5) : const Color(0xFF6B7280)))),
                  const SizedBox(height: 4),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: _tab2 == i ? 28 : 0,
                    height: 4,
                    decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF5B6BFF), Color(0xFF9A5CFF)]), borderRadius: BorderRadius.circular(2)),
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
    final av = (p['avatar_url'] ?? '') as String;
    final name = p['name'] as String;
    final lvl = activeVipLevel(p, _vipLevel);
    return Container(
      color: const Color(0xFFF6F7FB),
      child: Column(children: [
        SizedBox(
          height: top + 200,
          child: Stack(fit: StackFit.expand, children: [
            Image.asset('assets/theme/me_cover.jpg', fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x99000000), Color(0x40000000), Color(0x33000000), Color(0xCC000000)],
                  stops: [0, 0.35, 0.55, 1],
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
              right: 92,
              top: top + 54,
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Row(mainAxisAlignment: MainAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            shadows: [Shadow(blurRadius: 4, color: Colors.black), Shadow(blurRadius: 10, color: Colors.black87)])),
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
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, shadows: [Shadow(blurRadius: 4, color: Colors.black), Shadow(blurRadius: 8, color: Colors.black87)])),
                ),
              ]),
            ),
            Positioned(
              right: 4,
              top: top + 40,
              child: SizedBox(
                width: 100,
                height: 100,
                child: Center(
                  child: Container(
                    width: kStdAvatar + 6,
                    height: kStdAvatar + 6,
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    child: ClipOval(
                      child: av.isEmpty
                          ? _avatarFallback(name)
                          : NetImage(av, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _avatarFallback(name)),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 12,
              child: Row(children: [
                _meStat('الأصدقاء', _myFriends.length, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FriendsTab(active: true)))),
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

  Widget _pAvatar(String? url, String name, double size) => Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE5E7EB)),
        child: ClipOval(
          child: (url != null && url.isNotEmpty)
              ? NetImage(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _avatarFallback(name))
              : _avatarFallback(name),
        ),
      );

  Widget _postRow(Map<String, dynamic> m) {
    final img = m['image_url'] as String?;
    final body = (m['body'] ?? '') as String;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (body.isNotEmpty) Text(body, style: const TextStyle(fontSize: 14, height: 1.6, color: Color(0xFF1F2937))),
        if (img != null && img.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: GestureDetector(
              onTap: () => _viewPhoto(img),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: NetImage(img, width: 180, height: 180, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: 180, height: 180, color: const Color(0xFFE5E7EB))),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Row(children: [
          Text(timeAgo(DateTime.parse(m['created_at'] as String)), style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF))),
          const Spacer(),
          const Icon(Icons.thumb_up_alt_outlined, size: 16, color: Color(0xFF6B7280)),
          const SizedBox(width: 4),
          Text('${m['likes']}', style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
          const SizedBox(width: 12),
          const Icon(Icons.chat_bubble_outline_rounded, size: 16, color: Color(0xFF6B7280)),
          const SizedBox(width: 4),
          Text('${m['comments']}', style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
        ]),
      ]),
    );
  }

  Widget _idTile(String label, List<Color> g, Widget? badge, String sub) => Expanded(
        child: Container(
          height: 84,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
              gradient: LinearGradient(colors: g, begin: Alignment.topCenter, end: Alignment.bottomCenter),
              borderRadius: BorderRadius.circular(14)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(height: 40, child: Center(child: badge ?? Icon(Icons.remove_rounded, color: Colors.white.withValues(alpha: 0.8), size: 24))),
            const SizedBox(height: 4),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF7C2D12))),
            Text(label, style: const TextStyle(fontSize: 9.5, color: Color(0xAA7C2D12))),
          ]),
        ),
      );

  Widget _relCard(Map<String, dynamic> p) {
    final c = _couple;
    final myAv = p['avatar_url'] as String?;
    final name = p['name'] as String;
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFFDA4AF), Color(0xFFFECDD3)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(18)),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('كابلز', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Color(0xFFE11D48))),
            const Spacer(),
            if (_isMe)
              GestureDetector(
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const CoupleScreen()));
                  _couple = await fetchActiveCouple(widget.userId);
                  _r(() {});
                },
                child: const Text('إضافة الكابلز ›', style: TextStyle(fontSize: 12, color: Color(0xFFE11D48))),
              ),
          ]),
          const SizedBox(height: 8),
          Container(
            height: 130,
            width: double.infinity,
            decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFFE4EA), Color(0xFFFFF4F6)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                borderRadius: BorderRadius.circular(14)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(
                height: 56,
                width: 100,
                child: Stack(alignment: Alignment.center, children: [
                  Positioned(right: 4, child: _pAvatar(c == null ? myAv : (c['partner_avatar'] as String?), c == null ? name : '${c['partner_name']}', 52)),
                  Positioned(
                      left: 4,
                      child: c == null
                          ? Container(width: 52, height: 52, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFD1DA)), child: const Icon(Icons.favorite_rounded, color: Color(0xFFFF5C8A)))
                          : _pAvatar(myAv, name, 52)),
                  const Positioned(bottom: 0, child: Icon(Icons.favorite_rounded, color: Color(0xFFFF5C8A), size: 22)),
                ]),
              ),
              const SizedBox(height: 8),
              Text(c == null ? 'لا يوجد كابلز حتى الآن' : 'مرتبط مع ${c['partner_name']} • ${((c['days'] as int?) ?? 0) == 0 ? 'اليوم' : '${c['days']} يوم'}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF1F2937))),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _friendsCard() {
    final shown = _myFriends.take(3).toList();
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFE9E1FF), Color(0xFFD3B8F7)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(18)),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('أصدقاء', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Color(0xFF7C3AED))),
          const SizedBox(height: 8),
          Row(children: [
            for (var i = 0; i < 3; i++)
              Expanded(
                child: Container(
                  height: 104,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(12)),
                  child: i < shown.length
                      ? GestureDetector(
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: shown[i]['id'] as String))),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            _pAvatar(shown[i]['avatar_url'] as String?, '${shown[i]['name']}', 52),
                            const SizedBox(height: 6),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Text('${shown[i]['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1F2937))),
                            ),
                          ]),
                        )
                      : const Center(child: Text('فارغ', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)))),
                ),
              ),
          ]),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FriendsTab(active: true))),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(color: const Color(0xFFF3EEFE), borderRadius: BorderRadius.circular(10)),
              child: const Text('جميع الأصدقاء', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF7C3AED), fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _tabBody(Map<String, dynamic> p) {
    final photos = _plist('photos');
    final lvl = activeVipLevel(p, _vipLevel);
    switch (_tab2) {
      case 0:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 4),
          if (_isMe)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFD9FBD9), Color(0xFFA9ECEC), Color(0xFFC0DCFF)]),
                  borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('تبدو جيداً اليوم', style: TextStyle(fontSize: 12, color: Color(0xFF374151))),
                const SizedBox(height: 4),
                const Text('إنه توقيت جيد لمشاركة الصور', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF111827))),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () async {
                    if (await showForumCompose(context)) await _loadRel();
                  },
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                    child: const Text('+ انشر منشور', style: TextStyle(color: Color(0xFF7C3AED), fontWeight: FontWeight.w800, fontSize: 14)),
                  ),
                ),
              ]),
            ),
          const SizedBox(height: 12),
          if (_userPosts.isEmpty)
            _emptyNote(Icons.photo_library_outlined, _isMe ? 'لا يوجد منشور، أنشئ واحداً الآن' : 'لا توجد منشورات')
          else
            for (final m in _userPosts) _postRow(m),
        ]);
      case 2:
        final h = honorOf(_honor);
        final titles = _titles.length;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 4),
          _sec('الهوية'),
          Row(children: [
            _idTile('VIP', const [Color(0xFFFED7AA), Color(0xFFFDBA74)], lvl > 0 ? VipBadge(level: lvl, height: 28) : null, lvl > 0 ? 'VIP $lvl' : 'لا شيء'),
            _idTile('مستوى الشرف', const [Color(0xFFFEF08A), Color(0xFFFDE047)], h.idx >= 0 ? HonorBadge(idx: h.idx, size: 38) : null, h.idx >= 0 ? h.name : 'لا شيء'),
            _idTile('النبيل', const [Color(0xFFFBCFE8), Color(0xFFF9A8D4)], titles > 0 ? const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 30) : null, titles > 0 ? '$titles لقب' : 'لا شيء'),
          ]),
          const SizedBox(height: 14),
          LevelsCard(userId: widget.userId),
          HonorSummary(pts: _honor),
          const SizedBox(height: 14),
          _giftsCard(),
        ]);
      case 3:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 6),
          _relCard(p),
          if (_isMe) _friendsCard(),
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
          if (photos.isNotEmpty)
            SizedBox(
              height: 106,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final u in photos)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: GestureDetector(
                      onTap: () => _viewPhoto(u),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: NetImage(u, width: 106, height: 106, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: 106, height: 106, color: const Color(0xFFE5E7EB))),
                      ),
                    ),
                  ),
              ]),
            ),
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
