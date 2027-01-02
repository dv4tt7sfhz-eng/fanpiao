// 救大脑、动物升阶（5.3）
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:benwo/core/dates.dart';
import 'package:benwo/core/grow.dart';
import 'package:benwo/core/models.dart';
import 'package:benwo/core/more_models.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/doing.dart';
import 'package:benwo/ui/grow_page.dart';
import 'package:benwo/ui/growth.dart';
import 'package:benwo/ui/habits.dart';
import 'package:benwo/ui/lock_pages.dart';
import 'package:benwo/ui/now.dart' show isNight;
import 'package:benwo/ui/review.dart';
import 'package:benwo/ui/save_brain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> show(WidgetTester t, Widget p) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(393, 1400);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.dark), home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => p)), child: const Text('开'))))));
  await t.tap(find.text('开'));
  await settle(t);
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
  }
  expect(t.takeException(), isNull);
}

LockSession save(int ago) {
  final now = DateTime.now().millisecondsSinceEpoch;
  return LockSession(kind: 'save', title: '救大脑', start: now - ago * 1000, end: now - ago * 1000 + 180000);
}

void main() {
  late List<Animal> all;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = 'win';
    SceneView.stillness.value = true;
    TestWidgetsFlutterBinding.ensureInitialized();
    all = await Grow.all();
  });
  tearDown(() => Guard.testPlatform = null);

  test('救大脑：做完记一次，中途走了不记；不算进专注记录', () async {
    final s = AppStore();
    await s.load();
    s.session = save(200);
    s.finishSession(completed: true);
    expect((s.saves.length, s.focusLogs.length, s.session), (1, 0, null));
    s.session = save(10);
    s.finishSession(completed: false);
    expect((s.saves.length, s.focusLogs.length), (1, 0));
    await s.save();
    final b = AppStore();
    await b.load();
    expect(b.saves, s.saves);
    expect(b.savesWeek(DateTime.now()), 1);
  });

  test('过了很久才回来：记上一次，不再弹出来；刚过的留着', () async {
    final s = AppStore()..session = save(180 + 600);
    await closeOldSave(s);
    expect(s.session?.kind, 'save');
    s.session = save(180 + 1900);
    await closeOldSave(s);
    expect((s.session, s.saves.length), (null, 1));
  });

  testWidgets('专注到点没去记就按救大脑：专注照样记上，马上开始断开', (t) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final s = AppStore()..session = LockSession(title: '背单词', start: now - 1600000, end: now - 100000);
    await show(t, Builder(builder: (c) => TextButton(onPressed: () => openSave(c, s), child: const Text('按'))));
    await t.tap(find.text('按'));
    await settle(t);
    expect((s.focusLogs.single.title, s.session!.kind), ('背单词', 'save'));
    expect(find.byType(SaveBrainPage), findsOneWidget);
    await t.tap(find.text('先不做了'));
    await settle(t);
  });

  test('三件慢的事：一直是三件不同的，夜里不叫人下楼、不叫醒别人', () {
    for (var i = 0; i < 200; i++) {
      final l = slowThree(i, night: true);
      expect({for (final x in l) x.title}.length, 3);
      expect(l.any((x) => x.title.contains('下楼') || x.title.contains('说句话')), false);
    }
  });

  testWidgets('救大脑：还没到三分钟在倒数；先不做了就走', (t) async {
    final s = AppStore()..session = save(10);
    await show(t, SaveBrainPage(store: s));
    expect(find.text('什么都不用做。'), findsOneWidget);
    expect(find.textContaining('2:'), findsOneWidget);
    await t.tap(find.text('先不做了'));
    await settle(t);
    expect((s.session, s.saves.length), (null, 0));
    expect(find.text('开'), findsOneWidget);
  });

  testWidgets('救大脑：到点给三件，挑一件放下手机去做', (t) async {
    final s = AppStore()..session = save(181);
    await show(t, SaveBrainPage(store: s));
    await settle(t);
    expect(find.text('好了，挑一件慢的事'), findsOneWidget);
    expect(s.saves.length, 1);
    expect(find.text('都不选，就这样'), findsOneWidget);
    await t.tap(find.byType(Glass).first);
    await settle(t);
    expect(find.text('去吧'), findsOneWidget);
    await t.tap(find.text('好了'));
    await settle(t);
    expect(find.text('开'), findsOneWidget);
    expect(s.saves.length, 1, reason: '只记一次');
  });

  test('任务表：十六只，编号不重，每阶三条路都有', () {
    expect(all.length, 16);
    final ids = [for (final a in all) for (final st in a.stages) for (final k in [...st.tasks, ...st.pocket]) k.id];
    expect(ids.toSet().length, ids.length);
    for (final a in all) {
      expect(File('assets/grow/${a.id}.png').existsSync(), true, reason: a.name);
      expect(a.stages.length, 4);
      for (final st in a.stages) {
        expect({for (final k in st.tasks) k.road}, containsAll(['累', '无聊', '躲事']), reason: '${a.name}${st.title}');
      }
    }
    expect({for (var i = 0; i < 16; i++) Grow.suggest([i >> 3 & 1, i >> 2 & 1, i >> 1 & 1, i & 1])}, {for (final a in all) a.name}, reason: '四个问题能挑到每一只');
    expect(jsonEncode([for (final a in all) a.intro]).contains(RegExp('[A-Z]{4}')), false);
  });

  test('一天只算一件；做两天亮一个脚印；四个亮了才能升阶；断几天不清零', () {
    final a = all.first, g = Grown();
    var day = 0;
    while (!Grow.gateOpen(a, g)) {
      day += 3; // 隔着做也一样
      final k = Grow.forToday(a, g, day)!;
      expect(Grow.did(g, k, '$day'), true);
      expect(Grow.did(g, k, '$day'), false);
      expect(day < 60, true);
    }
    expect(day, 8 * 3);
    expect(Grow.pass(a, g), true);
    expect((g.stage, Grow.pass(a, g)), (2, false));
    final x = Grown(stage: 5);
    for (var i = 0; i < a.lastDays; i++) {
      expect(Grow.pass(a, x), false);
      expect(Grow.didLast(x, 'd$i'), true);
      expect(Grow.didLast(x, 'd$i'), false);
    }
    expect(Grow.pass(a, x), true);
    expect(Grown.of(jsonDecode(jsonEncode(x.toJson())) as Map).stage, 6);
    expect(Grown.of({'stage': 99, 'times': 'x'}).stage, 6);
  });

  test('点错了能撤回；撤回以后今天还能再做；口袋里的也能撤；升过阶就不能撤', () {
    final a = all.firstWhere((a) => a.stages.first.pocket.isNotEmpty), st = a.stages.first, g = Grown(day: 'd1', today: st.tasks.last.id, times: {st.tasks.last.id: 1});
    Grow.did(g, st.tasks.first, 'd2');
    expect(Grow.canUndo(g, 'd3'), false);
    Grow.undo(g, 'd2');
    expect((g.times.length, g.today, g.day), (1, st.tasks.last.id, ''));
    expect(Grow.did(g, st.tasks.first, 'd2'), true);
    Grow.did(g, st.pocket.first, 'd2');
    Grow.undo(g, 'd2', st.pocket.first);
    expect((g.times[st.pocket.first.id], g.times[st.tasks.first.id]), (null, 1));
    final x = Grown(stage: 5);
    Grow.didLast(x, 'd1');
    Grow.undo(x, 'd1');
    expect((Grow.lastDone(x), Grow.didLast(x, 'd1')), (0, true));
    for (final k in st.tasks.take(4)) {
      g.times[k.id] = 2;
    }
    expect(Grow.pass(a, g), true);
    expect(Grow.canUndo(g, 'd2'), false);
  });

  test('「换一件」挨个换，每一件都轮得到；夜里有安静的就先给安静的', () {
    expect([for (final a in all) for (final st in a.stages) if (!st.tasks.any(Grow.quiet)) a.name], ['猫', '猎豹'], reason: '这两只有一阶全是找人的');
    for (final a in all) {
      for (var i = 1; i <= 4; i++) {
        final st = a.stages[i - 1], g = Grown(stage: i, times: {st.tasks[0].id: 1, st.tasks[1].id: 1}, today: st.tasks[1].id);
        final seen = [for (var k = 0; k < st.tasks.length; k++) Grow.forToday(a, g, 20270103, skip: k)!.id];
        expect(seen.toSet().length, st.tasks.length);
        expect(seen.first, st.tasks[0].id, reason: '先补只做过一次的');
        final n = Grow.forToday(a, Grown(stage: i), 20270103, night: true)!;
        expect(Grow.quiet(n), st.tasks.any(Grow.quiet), reason: '${a.name} 第 $i 阶：${n.text}');
      }
    }
  });

  testWidgets('点了「做了」可以撤回；看别的动物时按返回，回到养着的那只', (t) async {
    final s = AppStore()..animal = '猫头鹰';
    await show(t, GrowPage(store: s));
    await t.tap(find.text('做了'));
    await settle(t);
    await t.tap(find.text('点错了，撤回'));
    await settle(t);
    expect(s.growing.times.isEmpty, true);
    expect(find.text('做了'), findsOneWidget);
    await t.scrollUntilVisible(find.text('换一只（这只会留着）'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('换一只（这只会留着）'));
    await settle(t);
    expect(find.text('养哪一只'), findsOneWidget);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.text('养哪一只'), findsNothing);
    expect(find.byType(GrowPage), findsOneWidget);
  });

  testWidgets('安卓：人不在跟前就先不收，到点那声才响得了；回来再给三件', (t) async {
    Guard.testPlatform = 'android';
    final s = AppStore()..session = save(181);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    addTearDown(() => t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
    await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.dark), home: SaveBrainPage(store: s)));
    await t.pump(const Duration(seconds: 2));
    expect((s.session?.kind, s.saves.length), ('save', 0));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(const Duration(seconds: 1));
    await settle(t);
    expect((s.session, s.saves.length), (null, 1));
    expect(find.text('好了，挑一件慢的事'), findsOneWidget);
  });

  testWidgets('只写 2 分钟：按返回走，写下的字也留一份，只留一份', (t) async {
    final s = AppStore();
    await show(t, WritePage(store: s));
    await t.enterText(find.byType(TextField), '第一句');
    await t.binding.handlePopRoute();
    await settle(t);
    expect([for (final n in s.notes) n.text], ['第一句']);
    await t.tap(find.text('开'));
    await settle(t);
    await t.enterText(find.byType(TextField), '第二句');
    await t.tap(find.text('停在这里'));
    await settle(t);
    expect([for (final n in s.notes) n.text], ['第二句', '第一句']);
  });

  testWidgets('养一只：挑、做一件、换一只再回来，进度还在', (t) async {
    final s = AppStore();
    await show(t, GrowPage(store: s));
    expect(find.text('养哪一只'), findsOneWidget);
    await t.tap(find.text('猫头鹰'));
    await settle(t);
    expect(s.animal, '猫头鹰');
    final k = Grow.forToday(all.first, s.growing, seedOf(todayStr()), night: isNight(null, DateTime.now()))!;
    expect(find.text(k.text), findsOneWidget);
    await t.tap(find.text('做了'));
    await settle(t);
    expect(s.growing.times[k.id], 1);
    expect(find.text('今天这一件做完了，明天再来。'), findsOneWidget);
    await t.scrollUntilVisible(find.text('换一只（这只会留着）'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('换一只（这只会留着）'));
    await settle(t);
    await t.scrollUntilVisible(find.text('章鱼'), 100, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('章鱼'));
    await settle(t);
    expect((s.animal, s.growing.times.isEmpty, s.grown['猫头鹰']!.times[k.id]), ('章鱼', true, 1));
  });

  testWidgets('四个问题挑一只', (t) async {
    final s = AppStore();
    await show(t, GrowPage(store: s));
    await t.tap(find.text('不知道选哪只，答 4 个问题'));
    await settle(t);
    for (final q in Grow.ask) {
      await t.tap(find.text(q.$2));
      await settle(t);
    }
    await t.tap(find.text('就养它'));
    await settle(t);
    expect(s.animal, '河狸');
  });

  testWidgets('写了没存就按返回：问一句；接着写，字还在；没写就直接走', (t) async {
    final s = AppStore();
    await show(t, DayReviewPage(store: s));
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.byType(DayReviewPage), findsNothing);
    await t.tap(find.text('开'));
    await settle(t);
    await t.enterText(find.byType(TextField).first, '背完单词');
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.text('还没保存'), findsOneWidget);
    await t.tap(find.text('接着写'));
    await settle(t);
    expect(find.text('背完单词'), findsOneWidget);
    await t.tap(find.text('保存'));
    await settle(t);
    expect(s.reviews.single.did, '背完单词');
    expect(find.byType(DayReviewPage), findsNothing);
  });

  testWidgets('删习惯先问一句；关着的定时锁机改完还是关着', (t) async {
    final h = Habit(name: '读书')..toggle(todayStr());
    final s = AppStore()..habits = [h];
    await show(t, HabitEditPage(store: s, habit: h));
    await t.tap(find.byTooltip('删除'));
    await settle(t);
    expect(find.textContaining('打过的 1 天'), findsOneWidget);
    await t.tap(find.text('取消'));
    await settle(t);
    expect(s.habits.length, 1);
    await t.tap(find.byTooltip('删除'));
    await settle(t);
    await t.tap(find.text('删除').last);
    await settle(t);
    expect(s.habits, isEmpty);
    final x = LockSchedule(on: false);
    s.schedules = [x];
    await t.pumpWidget(const SizedBox());
    await show(t, ScheduleEditPage(store: s, item: x));
    await t.tap(find.text('保存'));
    await settle(t);
    expect(s.schedules.single.on, false);
  });

  testWidgets('大五人格和小挑战：在别的页面练完回来，数字是新的', (t) async {
    final s = AppStore();
    await show(t, GrowthPage(store: s));
    await t.scrollUntilVisible(find.text('留白时间'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('这周 0 分').evaluate().length, 3);
    s.notes.insert(0, Note(t: DateTime.now().millisecondsSinceEpoch, kind: 'blank', text: '', minutes: 5));
    unawaited(s.save());
    await settle(t);
    expect(find.text('这周 5 分').evaluate().length, 1);
  });
}
