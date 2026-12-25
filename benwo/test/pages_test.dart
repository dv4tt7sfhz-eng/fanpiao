// 各个页面的排版：手机字放大 1.3 倍、平板竖着和横着都放得下；点的地方够大；平板上内容居中不拉满。
import 'dart:io';

import 'package:benwo/core/rulebook.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/bigfive_page.dart';
import 'package:benwo/ui/brain_page.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/goal_form.dart';
import 'package:benwo/ui/growth.dart';
import 'package:benwo/ui/guard_page.dart';
import 'package:benwo/ui/habits.dart';
import 'package:benwo/ui/library.dart';
import 'package:benwo/ui/lock_pages.dart';
import 'package:benwo/ui/mine.dart';
import 'package:benwo/ui/now.dart';
import 'package:benwo/ui/people.dart';
import 'package:benwo/ui/plan.dart';
import 'package:benwo/ui/practice.dart';
import 'package:benwo/ui/report.dart';
import 'package:benwo/ui/review.dart';
import 'package:benwo/ui/road_page.dart';
import 'package:benwo/ui/scroll_apps.dart';
import 'package:benwo/ui/selftest.dart';
import 'package:benwo/ui/settings.dart';
import 'package:benwo/ui/setup.dart';
import 'package:benwo/ui/urge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ui_smoke_test.dart' show ch, fakeNative, fakeRoadData, makeStore, roadsFixture, scrollAll, show;

Map<String, Widget> pages(AppStore s) => {
      '守护': WatchPage(store: s),
      '守护和权限': GuardPage(store: s),
      '自己': MinePage(store: s),
      '目标和计划': PlanPage(store: s),
      '每周报告': ReportPage(store: s),
      '累这条路': RoadPage(store: s, road: 'tired'),
      '无聊这条路': RoadPage(store: s, road: 'bored'),
      '第一次设置': SetupPage(store: s),
      '云端AI': AiSettingsPage(store: s),
      '备份': BackupPage(store: s),
      '隐私': const PrivacyPage(),
      '本地大脑': BrainPage(store: s),
      '刷的App': ScrollAppsPage(store: s),
      '习惯': HabitsPage(store: s),
      '新习惯': HabitEditPage(store: s),
      '专注': FocusPage(store: s),
      '见面': MeetPage(store: s, who: '王同学'),
      '定时锁机': SchedulesPage(store: s),
      '改定时锁机': ScheduleEditPage(store: s, item: s.schedules.first),
      '大五和小挑战': GrowthPage(store: s),
      '大五结果': BigFiveResultPage(store: s),
      '找人聊天': PeoplePage(store: s),
      '每天复盘': DayReviewPage(store: s),
      '目标复盘': GoalReviewPage(store: s, goal: s.goals.first),
      '脑科学': const LibraryPage(),
      '新目标': GoalFormPage(store: s),
      '冲动冲浪': UrgePage(store: s),
      '留白': PracticePage(store: s, mode: 'blank'),
      '守护体检': const SelfTestPage(),
    };

void main() {
  setUpAll(() {
    RuleBook.use(File('assets/rulebook.json').readAsStringSync());
    Tips.use(File('assets/tips.json').readAsStringSync());
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = 'android';
    fakeRoadData = roadsFixture();
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async => fakeNative(c));
  });

  void screen(WidgetTester t, Size px, double dpr) {
    t.view.physicalSize = px;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
  }

  for (final (name, px, dpr, scale) in [
    ('手机 360 宽、字放大 1.3 倍', const Size(1080, 1920), 3.0, 1.3),
    ('平板竖着、字放大 1.3 倍', const Size(1200, 2000), 1.5, 1.3),
    ('平板横着、字放大 1.3 倍', const Size(2000, 1200), 1.6, 1.3),
  ]) {
    testWidgets('$name：每页能滚到底，不溢出；能点的地方至少 44', (t) async {
      screen(t, px, dpr);
      final small = <String>{};
      for (final e in pages(makeStore()).entries) {
        await show(t, e.value, scale: scale);
        void check() {
          for (final el in find.byType(Press).evaluate()) {
            final p = el.widget as Press, box = el.renderObject! as RenderBox;
            if (p.onTap == null || !box.hasSize) continue;
            if (box.size.width < 43.9 || box.size.height < 43.9) small.add('${e.key} ${box.size} ${el.describeElement('')}${find.descendant(of: find.byWidget(p), matching: find.byType(Text)).evaluate().map((x) => (x.widget as Text).data).join('/')}');
          }
        }

        check();
        await scrollAll(t);
        check();
        expect(t.takeException(), isNull, reason: e.key);
      }
      expect(small, isEmpty, reason: small.join('\n'));
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('平板竖着：卡片最宽 680、居中，字大一级；手机不变', (t) async {
    screen(t, const Size(1200, 2000), 1.5);
    await show(t, MinePage(store: makeStore()));
    final card = t.getRect(find.byType(GroupList).first);
    expect(card.width, 680);
    expect(card.center.dx, 400);
    expect(MediaQuery.textScalerOf(t.element(find.text('专注锁机'))).scale(20), closeTo(23, 0.01));

    screen(t, const Size(1080, 2340), 3);
    await show(t, MinePage(store: makeStore()));
    expect(t.getRect(find.byType(GroupList).first).width, 320);
    expect(MediaQuery.textScalerOf(t.element(find.text('专注锁机'))).scale(20), 20);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('横条两头的字各占一行：时长和长名字不折行', (t) async {
    screen(t, const Size(1080, 2340), 3);
    for (final scale in [1.0, 1.3]) {
      await show(t, const Scaffold(body: Center(child: SizedBox(width: 280, child: BarRow(label: '抖音极速版超长名字', ratio: 0.5, value: '13小时10分')))), scale: scale);
      final one = 14 * scale * 2;
      expect(t.getSize(find.text('抖音极速版超长名字')).height, lessThan(one));
      expect(t.getSize(find.text('13小时10分')).height, lessThan(one));
    }
  });

  testWidgets('说明收起来，点「了解更多」展开', (t) async {
    screen(t, const Size(1080, 2340), 3);
    await show(t, GuardPage(store: makeStore()));
    expect(find.textContaining('无障碍服务是安卓给辅助软件的开关'), findsNothing);
    await t.tap(find.text('了解更多').first);
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('无障碍服务是安卓给辅助软件的开关'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
