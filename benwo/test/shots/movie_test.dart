// 把软件动起来的样子一帧一帧画出来（真的界面，不是另画的）：
// MOVIE=/tmp/movie.raw flutter test test/shots/movie_test.dart，再用 ffmpeg 拼。每帧 540×1170，RGBA，每秒 30 帧
import 'dart:io';

import 'package:benwo/core/rulebook.dart';
import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/doing.dart';
import 'package:benwo/ui/orb.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui_smoke_test.dart' show ch, fakeNative, fakeRoadData, makeStore, roadsFixture;
import 'shots_test.dart' show withFont;

final _env = Platform.environment;

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await l.load();
}

void main() {
  final to = _env['MOVIE'];
  testWidgets('动起来', (t) async {
    const fonts = '/home/claude/shots/fonts';
    await t.runAsync(() async {
      for (final fam in ['Roboto', 'NotoSansSC', 'FlutterTest']) {
        await _font(fam, ['$fonts/NotoSansSC-Regular.otf', '$fonts/NotoSansSC-Bold.otf']);
      }
      await _font('MaterialIcons', ['/home/claude/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
      await _font('packages/cupertino_icons/CupertinoIcons', ['/root/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf']);
      await LampArt.load();
      await Slab.load();
    });
    RuleBook.use(File('assets/rulebook.json').readAsStringSync());
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = 'android';
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async => fakeNative(c));
    t.view
      ..physicalSize = const Size(1080, 2340)
      ..devicePixelRatio = 3
      ..padding = const FakeViewPadding(top: 96, bottom: 48);
    addTearDown(t.view.reset);
    SceneClock.fixed = 14;
    SceneView.stillness.value = false;
    fakeRoadData = roadsFixture()..['line'] = '现在挺平稳，想做什么就去做。';
    final key = GlobalKey(), nav = GlobalKey<NavigatorState>(), orb = GlobalKey<OrbPageState>(), s = makeStore()..session = null, out = File(to!).openSync(mode: FileMode.write);
    await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            navigatorKey: nav,
            theme: withFont(buildTheme(Brightness.dark)),
            navigatorObservers: [Lamp.routes],
            builder: (_, c) => LampStage(child: c!),
            home: Scaffold(resizeToAvoidBottomInset: false, backgroundColor: Colors.transparent, body: OrbPage(key: orb, store: s)))));
    var n = 0;
    Future<void> roll(double secs) async {
      for (var i = 0; i < (secs * 30).round(); i++) {
        // 一帧走两小步：弹簧更准
        for (var k = 0; k < 2; k++) {
          SceneClock.fixed = SceneClock.fixed! + 1 / 60;
          await t.pump(const Duration(microseconds: 16667));
        }
        await t.runAsync(() async {
          final im = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
          out.writeFromSync((await im.toByteData())!.buffer.asUint8List());
          im.dispose();
        });
        n++;
      }
    }

    final o = orb.currentState!;
    await roll(2.2);
    o.turnTo(1);
    await roll(1.3);
    o.turnTo(2);
    await roll(1.3);
    o.turnTo(0);
    await roll(1.2);
    o.play();
    await roll(9.5);
    o.home();
    await roll(1.0);
    o.go(1);
    await roll(1.5);
    o.go(2);
    await roll(1.5);
    o.go(0);
    await roll(1.2);
    nav.currentState!.push<void>(MaterialPageRoute(builder: (_) => RunPage(title: '听雨', say: '闭上眼睛听，手机放着就好。', rain: true)));
    await roll(2.6);
    out.closeSync();
    expect(t.takeException(), isNull);
    debugPrint('$n 帧');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  }, skip: to == null, timeout: const Timeout(Duration(minutes: 9)));
}
