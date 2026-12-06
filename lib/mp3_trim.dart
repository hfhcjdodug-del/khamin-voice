import 'dart:typed_data';

/// قص ملف MP3 دون إعادة ترميز: يقسّمه إلى إطارات ويقتطع المقطع المطلوب.
class Mp3Info {
  final List<int> offsets;
  final List<int> lengths;
  final List<double> starts; // زمن بداية كل إطار بالثواني
  final double total;
  Mp3Info(this.offsets, this.lengths, this.starts, this.total);
}

const _br1 = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320];
const _br2 = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160];
const _sr1 = [44100, 48000, 32000];
const _sr2 = [22050, 24000, 16000];
const _sr25 = [11025, 12000, 8000];

Mp3Info? parseMp3(Uint8List b) {
  var i = 0;
  if (b.length > 10 && b[0] == 0x49 && b[1] == 0x44 && b[2] == 0x33) {
    i = 10 + ((b[6] & 0x7f) << 21 | (b[7] & 0x7f) << 14 | (b[8] & 0x7f) << 7 | (b[9] & 0x7f));
  }
  final offs = <int>[], lens = <int>[], starts = <double>[];
  var t = 0.0;
  while (i + 4 <= b.length) {
    if (b[i] != 0xFF || (b[i + 1] & 0xE0) != 0xE0) {
      i++;
      continue;
    }
    final ver = (b[i + 1] >> 3) & 3; // 3=MPEG1, 2=MPEG2, 0=MPEG2.5
    final layer = (b[i + 1] >> 1) & 3; // 1=Layer III
    final bri = b[i + 2] >> 4;
    final sri = (b[i + 2] >> 2) & 3;
    final pad = (b[i + 2] >> 1) & 1;
    if (ver == 1 || layer != 1 || bri == 0 || bri == 15 || sri == 3) {
      i++;
      continue;
    }
    final v1 = ver == 3;
    final br = (v1 ? _br1 : _br2)[bri] * 1000;
    final sr = (v1 ? _sr1 : (ver == 2 ? _sr2 : _sr25))[sri];
    final len = ((v1 ? 144 : 72) * br ~/ sr) + pad;
    if (len < 4 || i + len > b.length) break;
    offs.add(i);
    lens.add(len);
    starts.add(t);
    t += (v1 ? 1152 : 576) / sr;
    i += len;
  }
  if (offs.length < 10) return null;
  return Mp3Info(offs, lens, starts, t);
}

/// يقتطع [seconds] ثانية تبدأ من [start]. يعيد null إن لم يكن الملف MP3 صالحاً.
Uint8List? trimMp3(Uint8List b, Mp3Info info, double start, double seconds) {
  final out = BytesBuilder(copy: false);
  final end = start + seconds;
  for (var k = 0; k < info.offsets.length; k++) {
    final s = info.starts[k];
    if (s < start) continue;
    if (s >= end) break;
    out.add(Uint8List.sublistView(b, info.offsets[k], info.offsets[k] + info.lengths[k]));
  }
  final r = out.toBytes();
  return r.isEmpty ? null : r;
}
