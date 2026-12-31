import 'safety.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../main.dart';
import '../media.dart';
import '../theme.dart';
import '../widgets/net_image.dart';
import 'vip_tools.dart';

/// شريط الستوري أعلى المنتدى: أنت + من لديهم ستوري خلال 24 ساعة.
class StoriesBar extends StatefulWidget {
  const StoriesBar({super.key});
  @override
  State<StoriesBar> createState() => _StoriesBarState();
}

class _StoriesBarState extends State<StoriesBar> {
  List<Map<String, dynamic>> _users = [];
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await supa.rpc('stories_feed') as List;
      await Blocks.ensure();
      if (mounted) setState(() => _users = r.map((e) => Map<String, dynamic>.from(e as Map)).where((u) => !Blocks.has(u['id'])).toList());
    } catch (_) {}
  }

  Future<void> _add() async {
    if (_adding) return;
    setState(() => _adding = true);
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1080, imageQuality: 78);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (bytes.length > 4 * 1024 * 1024) {
        if (mounted) toast(context, 'الصورة كبيرة (الحد 4 ميغا)');
        return;
      }
      if (!mounted) return;
      final caption = await _askCaption();
      if (caption == null) return;
      final ext = extOf(x.name, ['jpg', 'jpeg', 'png', 'webp'], 'jpg');
      final url = await uploadMedia(
          bucket: 'avatars',
          folder: '$myId/story',
          bytes: bytes,
          ext: ext,
          contentType: ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg'));
      await supa.rpc('add_story', params: {'p_image': url, 'p_body': caption});
      if (mounted) toast(context, 'تمت إضافة الستوري، تختفي بعد 24 ساعة');
      await _load();
    } catch (e) {
      if (mounted) {
        toast(context, e.toString().contains('too many stories') ? 'وصلت الحد (10 ستوري خلال 24 ساعة)' : friendlyError(e));
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<String?> _askCaption() {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('تعليق على الستوري (اختياري)'),
        content: TextField(controller: c, maxLength: 140, maxLines: 2, decoration: const InputDecoration(hintText: 'اكتب شيئاً...')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('نشر')),
        ],
      ),
    );
  }

  Future<void> _open(int i) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => StoryViewer(users: _users, start: i)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final mine = _users.indexWhere((u) => u['mine'] == true);
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        children: [
          _item(
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFF3F4F6), border: Border.all(color: mine >= 0 ? C.pink : const Color(0xFFE5E7EB), width: 2)),
                child: _adding ? const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(strokeWidth: 2, color: C.pink)) : const Icon(Icons.add_rounded, color: C.pink, size: 28),
              ),
            ]),
            label: 'ستوريك',
            onTap: mine >= 0 ? () => _open(mine) : _add,
            onLong: mine >= 0 ? _add : null,
          ),
          for (var i = 0; i < _users.length; i++)
            if (_users[i]['mine'] != true)
              _item(
                child: Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: ((_users[i]['unseen'] as num?) ?? 0) > 0 ? C.pink : const Color(0xFFD1D5DB), width: 2),
                  ),
                  child: rowAvatar(_users[i], '${_users[i]['name']}', 48),
                ),
                label: '${_users[i]['name']}',
                onTap: () => _open(i),
              ),
        ],
      ),
    );
  }

  Widget _item({required Widget child, required String label, required VoidCallback onTap, VoidCallback? onLong}) => GestureDetector(
        onTap: onTap,
        onLongPress: onLong,
        child: Container(
          width: 66,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          child: Column(children: [
            SizedBox(height: 58, child: Center(child: child)),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF4B5563))),
          ]),
        ),
      );
}

/// عارض الستوري بملء الشاشة: ينتقل تلقائياً كل 5 ثوانٍ، ونقرة يمين/يسار للتنقل.
class StoryViewer extends StatefulWidget {
  final List<Map<String, dynamic>> users;
  final int start;
  const StoryViewer({super.key, required this.users, required this.start});
  @override
  State<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends State<StoryViewer> {
  late int _u = widget.start;
  int _s = 0;
  Timer? _t;

  List<Map<String, dynamic>> get _stories =>
      ((widget.users[_u]['stories'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  @override
  void initState() {
    super.initState();
    _begin();
  }

  void _begin() {
    _t?.cancel();
    final st = _stories;
    if (st.isEmpty) return;
    if (widget.users[_u]['mine'] != true) {
      supa.rpc('story_seen', params: {'p_id': st[_s]['id']}).catchError((_) {});
    }
    _t = Timer(const Duration(seconds: 5), _next);
  }

  void _next() {
    if (!mounted) return;
    if (_s < _stories.length - 1) {
      setState(() => _s++);
    } else if (_u < widget.users.length - 1) {
      setState(() {
        _u++;
        _s = 0;
      });
    } else {
      Navigator.pop(context);
      return;
    }
    _begin();
  }

  void _prev() {
    if (_s > 0) {
      setState(() => _s--);
    } else if (_u > 0) {
      setState(() {
        _u--;
        _s = (_stories.length - 1).clamp(0, 99);
      });
    }
    _begin();
  }

  Future<void> _delete(int id) async {
    try {
      await supa.from('stories').delete().eq('id', id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.users[_u];
    final st = _stories;
    if (st.isEmpty) return const Scaffold(backgroundColor: Colors.black);
    final cur = st[_s];
    final img = cur['image_url'] as String?;
    final mine = u['mine'] == true;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTapUp: (d) => d.localPosition.dx > MediaQuery.sizeOf(context).width / 2 ? _prev() : _next(),
        child: Stack(fit: StackFit.expand, children: [
          if (img != null && img.isNotEmpty) NetImage(img, fit: BoxFit.contain) else const SizedBox(),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 6,
            left: 10,
            right: 10,
            child: Column(children: [
              Row(children: [
                for (var i = 0; i < st.length; i++)
                  Expanded(child: Container(height: 3, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: i <= _s ? Colors.white : Colors.white30, borderRadius: BorderRadius.circular(2)))),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                rowAvatar(u, '${u['name']}', 34),
                const SizedBox(width: 8),
                Expanded(child: Text('${u['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
                if (mine) Text('👁 ${cur['views'] ?? 0}', style: const TextStyle(color: Colors.white)),
                if (mine) IconButton(onPressed: () => _delete((cur['id'] as num).toInt()), icon: const Icon(Icons.delete_outline_rounded, color: Colors.white)),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: Colors.white)),
              ]),
            ]),
          ),
          if ((cur['body'] ?? '').toString().isNotEmpty)
            Positioned(
              left: 16,
              right: 16,
              bottom: MediaQuery.paddingOf(context).bottom + 28,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
                child: Text('${cur['body']}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.5)),
              ),
            ),
        ]),
      ),
    );
  }
}
