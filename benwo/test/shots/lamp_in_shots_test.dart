// 拦截开头：光球从湖上飞进小屋的窗。SHOTS=1 flutter test test/shots/lamp_in_shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:benwo/ui/common.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _out = Platform.environment['SHOTS_DIR'] ?? '/tmp/benwo_shots';

void main() {
  final skip = Platform.environment['SHOTS'] != '1';
  testWidgets('光球飞进小屋', (t) async {
    for (final (name, size) in const [('win', Size(1280, 760)), ('pad', Size(820, 1180))]) {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final cam = TripCamera(0, true)..intro = 0, key = GlobalKey(), w = size.width > size.height ? '_w' : '';
      await t.runAsync(() async {
        for (final n in ['lamp/near', 'lamp/far', 'lamp/wide', 'now$w', 'now${w}_aux']) {
          await TripArt.load(n);
        }
        await TripArt.fx('lamp_in$w');
        await TripArt.fx('place_now$w');
      });
      await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.dark), home: RepaintBoundary(key: key, child: TripStage(camera: cam, child: const SizedBox()))));
      for (final p in const [0.0, 0.35, 0.5, 0.62, 0.78, 0.95, 1.0]) {
        cam.intro = p;
        cam.poke();
        await t.pump(const Duration(milliseconds: 40));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
        cam.intro = p;
        cam.poke();
        await t.pump();
        await t.runAsync(() async {
          final im = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
          final b = await im.toByteData(format: ui.ImageByteFormat.png);
          Directory(_out).createSync(recursive: true);
          File('$_out/in_${name}_${(p * 100).round()}.png').writeAsBytesSync(b!.buffer.asUint8List());
        });
        expect(t.takeException(), isNull);
      }
      await t.pumpWidget(const SizedBox());
      cam.dispose();
    }
  }, skip: skip, timeout: const Timeout(Duration(minutes: 3)));
}
