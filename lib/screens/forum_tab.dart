import 'package:cached_network_image/cached_network_image.dart';
import 'safety.dart';
import '../widgets/net_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../honor.dart';
import '../level.dart';
import '../main.dart';
import '../media.dart';
import '../theme.dart';
import 'chat_screen.dart';
import 'profile_screen.dart';
import 'notifs_screen.dart';
import 'stories.dart';

const _ink = Color(0xFF1F2937);
const _soft = Color(0xFF9CA3AF);

/// يفتح نافذة منشور جديد ويعيد true عند النشر.
Future<bool> showForumCompose(BuildContext context) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => const _ComposeSheet(),
  );
  return r == true;
}

/// المنتدى: منشورات الناس (متابعة = من أتابعهم، مقترح = الجميع).
class ForumTab extends StatefulWidget {
  final bool active;
  const ForumTab({super.key, required this.active});

  @override
  State<ForumTab> createState() => _ForumTabState();
}

class _ForumTabState extends State<ForumTab> {
  int _unread = 0;

  Future<void> _loadUnread() async {
    try {
      final n = await supa.rpc('notifs_unread');
      if (mounted) setState(() => _unread = (n as num?)?.toInt() ?? 0);
    } catch (_) {}
  }

  String _mode = 'all';
  List<Map<String, dynamic>> _posts = [];
  bool _loading = true, _more = true, _busyMore = false;
  String? _error;
  final _scroll = ScrollController();
  bool _loadedOnce = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _loadMore();
    });
    if (widget.active) {
      _load();
      _loadUnread();
    }
  }

  @override
  void didUpdateWidget(covariant ForumTab old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      _load(silent: _loadedOnce);
      _loadUnread();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _fetch({String? before}) async {
    final r = await supa.rpc('forum_feed', params: {'p_mode': _mode, 'p_before': before, 'p_limit': 20});
    await Blocks.ensure();
    return List<Map<String, dynamic>>.from(r as List);
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final l = await _fetch();
      if (!mounted) return;
      setState(() {
        l.removeWhere((x) => Blocks.has(x['user_id']));
        _posts = l;
        _more = l.length >= 20;
        _loading = false;
        _error = null;
        _loadedOnce = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!silent) _error = friendlyError(e);
      });
    }
  }

  Future<void> _loadMore() async {
    if (_busyMore || !_more || _posts.isEmpty) return;
    _busyMore = true;
    try {
      final l = await _fetch(before: _posts.last['created_at'] as String);
      if (!mounted) return;
      setState(() {
        _posts.addAll(l.where((x) => !Blocks.has(x['user_id'])));
        _more = l.length >= 20;
      });
    } catch (_) {}
    _busyMore = false;
  }

  Future<void> _like(Map<String, dynamic> p) async {
    final wasLiked = p['liked'] == true;
    final was = (p['likes'] as num).toInt();
    setState(() {
      p['liked'] = !wasLiked;
      p['likes'] = was + (wasLiked ? -1 : 1);
    });
    try {
      final r = await supa.rpc('forum_like', params: {'p_post': p['id']}) as List;
      if (!mounted || r.isEmpty) return;
      setState(() {
        p['liked'] = r.first['liked'];
        p['likes'] = r.first['likes'];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        p['liked'] = wasLiked;
        p['likes'] = was;
      });
      toast(context, friendlyError(e));
    }
  }

  Future<void> _delete(Map<String, dynamic> p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف المنشور؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supa.rpc('forum_delete', params: {'p_post': p['id']});
      if (mounted) setState(() => _posts.removeWhere((x) => x['id'] == p['id']));
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _compose() async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const _ComposeSheet(),
    );
    if (done == true) {
      if (_mode != 'all') setState(() => _mode = 'all');
      _load();
    }
  }

  Future<void> _comments(Map<String, dynamic> p) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _CommentsSheet(post: p, onCount: (n) => setState(() => p['comments'] = n)),
    );
  }

  Widget _tab(String m, String t) {
    final on = _mode == m;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_mode == m) return;
        setState(() => _mode = m);
        _load();
      },
      child: Padding(
        padding: const EdgeInsets.only(left: 18),
        child: Text(t,
            style: TextStyle(
                fontSize: on ? 22 : 18, fontWeight: on ? FontWeight.w900 : FontWeight.w600, color: on ? _ink : _soft)),
      ),
    );
  }

  Widget _post(Map<String, dynamic> p) {
    final uid = p['user_id'] as String;
    final mine = uid == myId;
    final name = (p['name'] ?? '') as String;
    final g = (p['gender'] ?? '').toString();
    final female = g.contains('أنثى') || g.toLowerCase().contains('female');
    final male = g.contains('ذكر') || g.toLowerCase() == 'male';
    final honor = honorOf((p['honor_pts'] as num?)?.toInt() ?? 0);
    final body = (p['body'] ?? '') as String;
    final img = p['image_url'] as String?;
    final av = p['avatar_url'] as String?;
    final liked = p['liked'] == true;
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6), width: 8))),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: uid))),
            child: CircleAvatar(
              radius: 21,
              backgroundColor: const Color(0xFFE5E7EB),
              backgroundImage: (av != null && av.isNotEmpty) ? CachedNetworkImageProvider(av) : null,
              child: (av == null || av.isEmpty) ? Text(name.isEmpty ? '?' : name.characters.first) : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 5, children: [
                Text(name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink)),
                if (p['verified'] == true) const Icon(Icons.verified_rounded, color: Color(0xFF4DA3FF), size: 16),
                if (honor.idx >= 0) HonorBadge(idx: honor.idx, size: 20),
                if (male || female)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                        color: female ? const Color(0xFFFCE7F3) : const Color(0xFFDBEAFE), borderRadius: BorderRadius.circular(9)),
                    child: Text(female ? '♀' : '♂',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w800, color: female ? const Color(0xFFDB2777) : const Color(0xFF2563EB))),
                  ),
              ]),
              Text(timeAgo(DateTime.parse(p['created_at'] as String)), style: const TextStyle(fontSize: 11, color: _soft)),
            ]),
          ),
          if (!mine)
            GestureDetector(
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ChatScreen(peerId: uid, peerName: name, peerAvatar: av))),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(color: const Color(0xFFF472B6), borderRadius: BorderRadius.circular(14)),
                child: const Text('دردشة', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
        if (body.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(body, style: const TextStyle(fontSize: 15, height: 1.7, color: _ink)),
          ),
        if (img != null && img.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: GestureDetector(
              onTap: () => showDialog(
                  context: context,
                  builder: (_) => Dialog(
                      backgroundColor: Colors.black,
                      insetPadding: EdgeInsets.zero,
                      child: InteractiveViewer(child: NetImage(img)))),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: NetImage(img,
                    width: 200,
                    height: 200,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(width: 200, height: 200, color: const Color(0xFFE5E7EB))),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            InkWell(
              onTap: () => _like(p),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Row(children: [
                  Icon(liked ? Icons.thumb_up_alt_rounded : Icons.thumb_up_alt_outlined,
                      size: 22, color: liked ? const Color(0xFFEF4444) : const Color(0xFF6B7280)),
                  const SizedBox(width: 5),
                  Text('${p['likes']}', style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13)),
                ]),
              ),
            ),
            const SizedBox(width: 18),
            InkWell(
              onTap: () => _comments(p),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Row(children: [
                  const Icon(Icons.chat_bubble_outline_rounded, size: 22, color: Color(0xFF6B7280)),
                  const SizedBox(width: 5),
                  Text('${p['comments']}', style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13)),
                ]),
              ),
            ),
            const Spacer(),
            if (mine)
              IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _delete(p),
                  icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFF9CA3AF))),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(children: [
              _tab('follow', 'متابعة'),
              _tab('all', 'مقترح'),
              const Spacer(),
              GestureDetector(
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const ForumNotifsScreen()));
                  _loadUnread();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Badge(
                    isLabelVisible: _unread > 0,
                    label: Text(_unread > 99 ? '99+' : '$_unread'),
                    child: const Icon(Icons.notifications_none_rounded, size: 26, color: Color(0xFF374151)),
                  ),
                ),
              ),
              GestureDetector(
                onTap: _compose,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF60A5FA), Color(0xFF8B5CF6)]),
                      borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.photo_camera_rounded, color: Colors.white, size: 20),
                ),
              ),
            ]),
          ),
          const StoriesBar(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _load(silent: true),
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: C.pink))
                  : _error != null
                      ? ListView(children: [
                          const SizedBox(height: 120),
                          Center(child: Text(_error!, style: const TextStyle(color: _soft))),
                          Center(child: TextButton(onPressed: _load, child: const Text('إعادة المحاولة'))),
                        ])
                      : _posts.isEmpty
                          ? ListView(children: [
                              const SizedBox(height: 120),
                              const Icon(Icons.forum_outlined, size: 64, color: Color(0xFFD1D5DB)),
                              const SizedBox(height: 12),
                              Center(
                                child: Text(
                                    _mode == 'follow'
                                        ? 'لا توجد منشورات ممّن تتابعهم بعد'
                                        : 'لا توجد منشورات بعد، كن أول من ينشر',
                                    style: const TextStyle(color: Color(0xFF6B7280), fontSize: 15)),
                              ),
                            ])
                          : ListView.builder(
                              controller: _scroll,
                              padding: const EdgeInsets.only(bottom: 110),
                              itemCount: _posts.length,
                              itemBuilder: (_, i) => _post(_posts[i]),
                            ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _ComposeSheet extends StatefulWidget {
  const _ComposeSheet();

  @override
  State<_ComposeSheet> createState() => _ComposeSheetState();
}

class _ComposeSheetState extends State<_ComposeSheet> {
  final _c = TextEditingController();
  XFile? _img;
  bool _busy = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 85);
    if (f != null && mounted) setState(() => _img = f);
  }

  Future<void> _publish() async {
    final t = _c.text.trim();
    if (t.isEmpty && _img == null) {
      toast(context, 'اكتب نصاً أو أضف صورة');
      return;
    }
    setState(() => _busy = true);
    try {
      String? url;
      if (_img != null) {
        final bytes = await _img!.readAsBytes();
        final ext = extOf(_img!.name, ['jpg', 'jpeg', 'png', 'webp'], 'jpg');
        url = await uploadMedia(
          bucket: 'avatars',
          folder: '$myId/forum',
          bytes: bytes,
          ext: ext,
          contentType: 'image/${ext == 'jpg' ? 'jpeg' : ext}',
        );
      }
      await supa.rpc('forum_create', params: {'p_body': t, 'p_image': url});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('منشور جديد', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: _ink)),
        const SizedBox(height: 10),
        TextField(
          controller: _c,
          maxLines: 5,
          maxLength: 1000,
          style: const TextStyle(color: _ink),
          decoration: InputDecoration(
              hintText: 'بماذا تفكر؟', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
        ),
        if (_img != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              const Icon(Icons.image_rounded, color: _soft),
              const SizedBox(width: 6),
              Expanded(child: Text(_img!.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink))),
              IconButton(onPressed: () => setState(() => _img = null), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
        Row(children: [
          OutlinedButton.icon(
              onPressed: _busy ? null : _pick, icon: const Icon(Icons.add_photo_alternate_outlined), label: const Text('صورة')),
          const Spacer(),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF472B6)),
            onPressed: _busy ? null : _publish,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('نشر'),
          ),
        ]),
      ]),
    );
  }
}

class _CommentsSheet extends StatefulWidget {
  final Map<String, dynamic> post;
  final void Function(int) onCount;
  const _CommentsSheet({required this.post, required this.onCount});

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  List<Map<String, dynamic>> _l = [];
  bool _loading = true, _sending = false;
  final _c = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('forum_comment_list', params: {'p_post': widget.post['id']});
      if (mounted) {
        setState(() {
          _l = List<Map<String, dynamic>>.from(r as List)..removeWhere((x) => Blocks.has(x['user_id']));
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        toast(context, friendlyError(e));
      }
    }
  }

  Future<void> _send() async {
    final t = _c.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final n = await supa.rpc('forum_comment_add', params: {'p_post': widget.post['id'], 'p_body': t});
      _c.clear();
      widget.onCount((n as num).toInt());
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(children: [
          const Padding(
            padding: EdgeInsets.all(14),
            child: Text('التعليقات', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: _ink)),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: C.pink))
                : _l.isEmpty
                    ? const Center(child: Text('لا توجد تعليقات بعد', style: TextStyle(color: _soft)))
                    : ListView.builder(
                        itemCount: _l.length,
                        itemBuilder: (_, i) {
                          final c = _l[i];
                          final av = c['avatar_url'] as String?;
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundImage: (av != null && av.isNotEmpty) ? CachedNetworkImageProvider(av) : null,
                              child: (av == null || av.isEmpty) ? const Icon(Icons.person) : null,
                            ),
                            title: Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _ink)),
                            subtitle: Text('${c['body']}', style: const TextStyle(color: _ink, height: 1.5)),
                          );
                        },
                      ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _c,
                  maxLength: 500,
                  style: const TextStyle(color: _ink),
                  decoration: InputDecoration(
                      counterText: '',
                      hintText: 'اكتب تعليقاً...',
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(20))),
                ),
              ),
              IconButton(onPressed: _send, icon: const Icon(Icons.send_rounded, color: Color(0xFFF472B6))),
            ]),
          ),
        ]),
      ),
    );
  }
}
