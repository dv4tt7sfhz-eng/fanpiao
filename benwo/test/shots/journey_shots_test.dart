// 一镜到底的截图：SHOTS=1 flutter test test/shots/journey_shots_test.dart。SHOTS_OS=win 画电脑版。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/journey.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui_smoke_test.dart' show ch, fakeNative, fakeRoadData, makeStore, roadsFixture;
import 'shots_test.dart' show withFont;

final _env = Platform.environment;
final _out = _env['SHOTS_DIR'] ?? '/tmp/benwo_shots', _fonts = _env['SHOTS_FONTS'] ?? '/home/claude/shots/fonts';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await l.load();
}

void main() {
  final skip = _env['SHOTS'] != '1', win = _env['SHOTS_OS'] == 'win';
  setUpAll(() async {
    if (skip) return;
    final sc = ['$_fonts/NotoSansSC-Regular.otf', '$_fonts/NotoSansSC-Bold.otf'];
    for (final fam in ['Roboto', 'NotoSansSC', 'FlutterTest']) {
      await _font(fam, sc);
    }
    await _font('MaterialIcons', ['/home/claude/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    await _font('packages/cupertino_icons/CupertinoIcons', ['/root/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf']);
    Directory(_out).createSync(recursive: true);
  });

  testWidgets('一镜到底', (t) async {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = win ? 'win' : 'android';
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      if (c.method == 'roadsDo' && '${c.arguments}'.contains('"page"')) return '{"title":"远山为什么发蓝","text":"几层山叠在一起时，最近的一层是深绿色，远一点的变成灰蓝，最远的几乎和天空融在一起。山上的树其实差不多，颜色却一层比一层淡。画画的人很早就注意到了这件事。\\n\\n眼睛和山之间隔着很厚的空气。空气里的气体分子和细小颗粒会把阳光散射开，蓝光散得尤其多。山越远，这层纱越厚，原来的颜色和明暗对比就越弱。"}';
      return fakeNative(c);
    });
    t.view.physicalSize = win ? const Size(1920, 1200) : const Size(1080, 2340);
    t.view.devicePixelRatio = win ? 1.5 : 3;
    if (!win) t.view.padding = const FakeViewPadding(top: 96, bottom: 72);
    addTearDown(t.view.reset);
    SceneClock.fixed = double.parse(_env['SHOTS_T'] ?? '14');
    fakeRoadData = roadsFixture()..['line'] = '现在挺平稳，想做什么就去做。';
    final key = GlobalKey(), s = makeStore()..session = null;
    await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: withFont(buildTheme(Brightness.dark)), home: Scaffold(resizeToAvoidBottomInset: false, body: JourneyPage(store: s)))));
    await t.runAsync(() async {
      for (var i = 0; i < 600; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        if (TripArt.shader('trip_avoid_mine${win ? '_w' : ''}') != null) break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    final p = t.state<JourneyPageState>(find.byType(JourneyPage));
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 250));
      }
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await t.pump(const Duration(milliseconds: 50));
    }

    Future<void> shot(String n) async {
      await settle();
      expect(t.takeException(), isNull);
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: win ? 1 : 1.2);
        File('$_out/j_$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
      debugPrint('截好：$n');
    }

    Future<void> go(double at) async {
      p.cam.put(at);
      await t.pump();
    }

    for (var i = 0; i < 6; i++) {
      await go(i * 1.0);
      await shot('$i');
    }
    for (final x in const [0.12, 0.44, 3.14, 4.16]) {
      await go(x);
      await shot('t$x');
    }
    Future<void> tap(String x) async {
      await t.tap(find.text(x).hitTestable());
      await settle();
    }

    await go(0);
    await t.tap(find.textContaining('下一件事').hitTestable());
    await settle();
    await shot('today');
    await t.binding.handlePopRoute();
    await settle();
    await go(1);
    await tap('开始');
    await shot('rain');
    p.did = true;
    await tap('听够了');
    await shot('ask');
    await tap('一样');
    await go(2);
    await tap('开始');
    await shot('read');
    await t.binding.handlePopRoute();
    await settle();
    await go(3);
    await tap('开始');
    await t.enterText(find.byType(TextField), '打开作业，把题目抄下来。');
    await shot('write');
    await t.binding.handlePopRoute();
    await settle();
    await go(4);
    await tap('开始');
    await tap('先这样开始').catchError((_) {});
    await shot('focus');
    await t.binding.handlePopRoute();
    await settle();
    await go(5);
    await tap('规律、工具和设置');
    await shot('mine');
    await t.pumpWidget(const SizedBox());
  }, skip: skip);
}
