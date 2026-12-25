// 一镜到底：镜头怎么走、手指怎么带、在那个地方做完事怎么记、字什么时候点得到
import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/journey.dart';
import 'package:benwo/ui/now.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ui_smoke_test.dart' show ch, fakeNative, fakeRoadData, makeStore, ops, roadsFixture, roadsReply;

void run(TripCamera c, double seconds, [double dt = 1 / 60]) {
  for (var t = 0.0; t < seconds; t += dt) {
    c.step(dt);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = 'win';
    fakeRoadData = roadsFixture();
    ops.clear();
    roadsReply = '';
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async => fakeNative(c));
  });

  group('镜头', () {
    setUp(() => SceneView.stillness.value = false);
    tearDown(() => SceneView.stillness.value = true);

    test('隔壁的走过去，隔得远的有直接的一段，绕一圈接得上', () {
      final c = TripCamera();
      c.goTo(1);
      run(c, 1.3);
      expect(c.where.a, 0);
      expect(c.where.p, inExclusiveRange(0.2, 0.8));
      run(c, 2);
      expect((c.s, c.place, c.travelling), (1.0, 1, false));
      c.goTo(4);
      run(c, 1.4);
      expect((c.where.a, c.where.b), (1, 4));
      run(c, 2.5);
      expect(c.s, 4.0);
      c.goTo(5);
      run(c, 3);
      c.goTo(0);
      run(c, 1);
      expect((c.where.a, c.where.b, c.where.sky), (5, 0, true));
      run(c, 3);
      expect(c.s, 0.0);
      c.goTo(5);
      run(c, 3);
      expect(c.s, 5.0);
    });

    test('手指：滑一点点弹回来，滑得多就到下一个，甩一下也到', () {
      final c = TripCamera();
      c.grab();
      c.pull(0.06, 0);
      run(c, 0.3);
      c.release();
      run(c, 4);
      expect(c.s, 0.0);
      c.grab();
      c.pull(0.4, 0);
      run(c, 0.5);
      c.release();
      run(c, 4);
      expect(c.s, 1.0);
      // 往下甩
      c.grab();
      for (var i = 1; i <= 6; i++) {
        c.pull(-0.03 * i, 0);
        run(c, 1 / 60);
      }
      c.release();
      run(c, 4);
      expect(c.s, 0.0);
      // 一次最多走一个地方；往旁边拖只是绕着看
      c.grab();
      c.pull(3, 0);
      run(c, 1);
      c.release();
      run(c, 4);
      expect(c.s, 1.0);
      c.grab();
      c.pull(0, 0.3);
      run(c, 0.6);
      expect(c.pan.dx, lessThan(-0.3));
      c.release(turn: false);
      run(c, 14);
      expect(c.s, 1.0);
      expect(c.moving, false, reason: '停稳以后不再一直重画');
    });

    test('每一对地方之间都有镜头', () {
      for (var i = 0; i < 6; i++) {
        for (var k = i + 1; k < 6; k++) {
          final a = tripPlaces[i], b = tripPlaces[k];
          expect(tripShots.contains('${a}_$b') || tripShots.contains('${b}_$a'), true, reason: '$a $b');
        }
      }
    });
  });

  Future<JourneyPageState> open(WidgetTester t, {Size size = const Size(390, 844)}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.dark), home: Scaffold(body: JourneyPage(store: makeStore()..session = null))));
    await t.pump(const Duration(milliseconds: 50));
    return t.state<JourneyPageState>(find.byType(JourneyPage));
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f.hitTestable());
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
    expect(t.takeException(), isNull);
  }

  testWidgets('不在眼前的按钮点不到、读屏也读不到', (t) async {
    final p = await open(t);
    expect(find.text('听 1 分钟雨声').hitTestable(), findsOneWidget, reason: '小屋前面那块');
    expect(find.text('开始').hitTestable(), findsNothing);
    p.cam.put(4);
    await t.pump();
    expect(find.text('开始').hitTestable(), findsOneWidget);
    expect(find.text('25 分').hitTestable(), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('听雨：到了最小的才记，听够了问一句', (t) async {
    final p = await open(t);
    await tap(t, find.text('累'));
    expect(p.cam.place, 1);
    await tap(t, find.text('开始'));
    expect(find.text('听够了'), findsOneWidget);
    // 没听够就停：不记
    await tap(t, find.text('听够了'));
    expect(ops.where((o) => o['op'] == 'did'), isEmpty);
    expect(p.doing, Doing.none);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('读一页：停在书页上，翻页记一次；写：留在「写过的开头」里', (t) async {
    final p = await open(t);
    p.cam.put(2);
    await t.pump();
    await tap(t, find.text('开始'));
    expect(p.cam.s, closeTo(2.47, 0.001), reason: '镜头停在白页占满的地方');
    expect(find.text('下一页'), findsOneWidget);
    p.shown = DateTime.now().subtract(const Duration(seconds: 20));
    await tap(t, find.text('下一页'));
    expect(ops.where((o) => o['op'] == 'did').single['road'], 'bored');
    expect(ops.where((o) => o['op'] == 'turn').length, 1);
    p.shown = DateTime.now().subtract(const Duration(seconds: 20));
    await tap(t, find.text('下一页'));
    expect(ops.where((o) => o['op'] == 'did').length, 1, reason: '一次只记一回');
    await tap(t, find.text('就读到这里'));
    expect(find.text('好点了吗？'), findsOneWidget);
    await tap(t, find.text('好一点'));
    expect(ops.where((o) => o['op'] == 'feel').single, {'op': 'feel', 'road': 'bored', 'v': 2});
    expect((p.cam.s, p.cam.busy, p.doing), (2.0, false, Doing.none));

    p.cam.put(3);
    await t.pump();
    await tap(t, find.text('开始'));
    expect(p.cam.s, closeTo(2.53, 0.001));
    await t.enterText(find.byType(TextField), '打开作业，抄下题目。');
    p.did = true;
    await tap(t, find.text('停在这里'));
    expect(p.widget.store.notes.first.kind, 'write');
    expect(p.widget.store.notes.first.text, '打开作业，抄下题目。');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('按 Esc、返回键：先停下手上的事，再回到小屋', (t) async {
    final p = await open(t, size: const Size(1280, 800));
    p.cam.put(1);
    await t.pump();
    await tap(t, find.text('开始'));
    expect(p.doing, Doing.sound);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump(const Duration(seconds: 1));
    expect(p.doing, Doing.none);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pump();
    expect(p.cam.place, 2);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(p.cam.place, 0);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('打开「今天」：盖在镜头前面，后面还在，回来镜头退回去', (t) async {
    final p = await open(t);
    await tap(t, find.textContaining('下一件事：'));
    expect(find.byType(TodayPage), findsOneWidget);
    expect(find.byType(JourneyPage), findsOneWidget, reason: '后面还是那个地方');
    expect(p.cam.close, 1);
    await t.binding.handlePopRoute();
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
    expect((p.cam.close, p.cam.busy), (0.0, false));
    await t.pumpWidget(const SizedBox());
  });
}
