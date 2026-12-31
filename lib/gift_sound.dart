import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

import 'asset_store.dart';

/// صوت الهدية: يُجهَّز قبل العرض ثم يُشغَّل مع أول لقطة بلا تأخير.
class GiftSound {
  AudioPlayer? _p;
  bool _off = false;

  Future<void> prepare(String url) async {
    if (url.isEmpty) return;
    try {
      final f = await AssetStore.fetch(url).timeout(const Duration(seconds: 10));
      final p = AudioPlayer();
      // يمتزج مع صوت الروم ولا يقطعه
      await p.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setSource(DeviceFileSource(f.path));
      if (_off) {
        await p.dispose();
        return;
      }
      _p = p;
    } catch (_) {}
  }

  Future<void> play() async {
    try {
      await _p?.stop();
      await _p?.resume();
    } catch (_) {}
  }

  void dispose() {
    _off = true;
    _p?.dispose();
    _p = null;
  }

  /// تشغيل مرة واحدة (للهدايا الطائرة).
  static Future<void> once(String url) async {
    final s = GiftSound();
    await s.prepare(url);
    await s.play();
    Timer(const Duration(seconds: 12), s.dispose);
  }
}
