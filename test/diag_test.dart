import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khamin_voice/emoji_stage.dart';
import 'package:khamin_voice/gift_stage.dart';
import 'package:khamin_voice/svga.dart';

void main() {
  testWidgets('diag', (t) async {
    final key = GlobalKey();
    Future<void> shot(String name, Widget w) async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(MaterialApp(home: Center(child: RepaintBoundary(key: key, child: Container(width: 260, height: 260, color: const Color(0xFF1E3A8A), child: w)))));
      for (var i = 0; i < 12; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 700)));
        await t.pump(const Duration(milliseconds: 250));
      }
      final ex = t.takeException();
      for (final e in find.byType(CustomPaint).evaluate()) {
        final w = e.widget as CustomPaint;
        if (w.painter.runtimeType.toString().contains('Svga')) {
          final rb = e.renderObject! as RenderBox;
          print('INFO $name painter size=${rb.size} at=${rb.localToGlobal(Offset.zero)}');
        }
      }
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 0.5);
        final raw = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
        var other = 0;
        for (var i = 0; i < raw.length; i += 4) {
          if ((raw[i] - 0x1E).abs() + (raw[i + 1] - 0x3A).abs() + (raw[i + 2] - 0x8A).abs() > 20) other++;
        }
        final png = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
        print('SHOT $name pixels=$other ex=$ex');
        print('PNG $name ${base64Encode(png)}');
      });
    }

    for (final n in ['diag_e', 'diag_g', 'diag_c']) {
      await t.runAsync(() async {
        final d = await rootBundle.load('assets/gifts/svga/$n.svga');
        final mv = await SvgaMovie.decode(d.buffer.asUint8List());
        print('INFO $n ${mv.w}x${mv.h} fps=${mv.fps} frames=${mv.frames} sprites=${mv.sprites.length} images=${mv.images.length} sizes=${mv.images.values.take(5).map((i) => '${i.width}x${i.height}').toList()}');
      });
    }
    await t.runAsync(() async {
      for (final n in ['diag_e', 'diag_g']) {
        final d = await rootBundle.load('assets/gifts/svga/$n.svga');
        final mv = await SvgaMovie.decode(d.buffer.asUint8List());
        for (final fi in [0, 10, 20]) {
          var vis = 0;
          String first = '';
          for (final dynamic s in mv.sprites) {
            if (fi >= s.frames.length) continue;
            final dynamic f = s.frames[fi];
            if (f.alpha <= 0.001) continue;
            vis++;
            if (first.isEmpty) first = 'key=${s.key} matte=${s.matte} a=${f.alpha} layout=${f.lx},${f.ly},${f.lw},${f.lh} m=${[f.m[0], f.m[1], f.m[4], f.m[5], f.m[12], f.m[13]]} img=${mv.images[s.key]?.width}x${mv.images[s.key]?.height}';
          }
          print('INFO $n frame=$fi visible=$vis lens=${mv.sprites.map((dynamic s) => s.frames.length).toSet()} $first');
        }
        final img = mv.images.values.first;
        final raw = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
        var op = 0;
        for (var i = 3; i < raw.length; i += 4) {
          if (raw[i] > 10) op++;
        }
        print('INFO $n image0 opaque=$op');
      }
    });
    for (final n in ['diag_e', 'diag_g', 'diag_c', 'angel']) {
      await t.runAsync(() async {
        await SvgaMovie.load('asset:$n.svga').timeout(const Duration(seconds: 60));
        print('INFO preloaded $n');
      });
    }
    await shot('control', Center(child: Container(width: 60, height: 60, color: const Color(0xFFFF0000))));
    await shot('builtin', const SvgaView(src: 'asset:angel.svga', loop: true));
    await shot('thumb', Center(child: SizedBox(width: 60, height: 60, child: const SvgaView(src: 'asset:diag_e.svga', loop: true))));
    const meta = {'url': 'asset:diag_e.svga', 'placement': 'behind', 'scale': 2.245, 'dx': 0.035, 'dy': -0.635};
    await shot(
        'emojistage',
        const Center(
            child: SizedBox(
                width: 98,
                height: 98,
                child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                  EmojiFxWidget(meta: meta, size: 84, behind: true),
                  SizedBox(width: 84, height: 84),
                  EmojiFxWidget(meta: meta, size: 84),
                ]))));
    for (final n in ['diag_g', 'diag_c']) {
      await shot(n, GiftStageView(gift: {'name': 'x', 'svga_url': 'asset:$n.svga'}, fromName: 'a', toName: 'b', tune: (k) => GiftTune.defaults[k]!, loop: true));
    }
  });
}
