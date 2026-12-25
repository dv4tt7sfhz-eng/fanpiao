// 按钮真的管用：改松要等、要确认；改严马上算。
import 'package:benwo/core/cooldown.dart';
import 'package:benwo/core/more_models.dart';
import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/lock_pages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ui_smoke_test.dart' show ch, fakeNative, makeStore, show;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = 'android';
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async => fakeNative(c));
  });

  Future<void> wait(WidgetTester t) => t.pump(const Duration(seconds: 1));

  Future<void> confirm(WidgetTester t) async {
    expect(find.text('再等 60 秒'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '我确定要改松');
    for (var i = 0; i < 61; i++) {
      await wait(t);
    }
    await t.tap(find.widgetWithText(TextButton, '改'));
    await wait(t);
  }

  for (final hours in [0, 12]) {
    testWidgets('严格定时拨开关：要等 60 秒，冷静期 $hours 小时', (t) async {
      final s = makeStore();
      final x = s.schedules.first..strict = true;
      s.guard.coolHours = hours;
      await show(t, SchedulesPage(store: s));
      await t.tap(find.byType(Flip));
      await wait(t);
      // 没确认就关掉对话框：照常锁
      await t.tap(find.text('不改了'));
      await wait(t);
      expect(s.schedules.first.on, isTrue);
      await t.tap(find.byType(Flip));
      await wait(t);
      await confirm(t);
      if (hours == 0) {
        expect(s.schedules.first.on, isFalse);
        expect(s.pendingGuard, isEmpty);
      } else {
        expect(s.schedules.first.on, isTrue);
        expect(s.pendingGuard.single.path, 'sched.${x.id}');
        expect(find.textContaining('冷静期：'), findsOneWidget);
        // 到点才关
        final p = s.pendingGuard.single;
        s.pendingGuard = [PendingChange(p.path, p.value, 0, p.desc)];
        await s.save();
        expect(s.schedules.first.on, isFalse);
        expect(s.pendingGuard, isEmpty);
      }
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('严格定时：删掉、缩短要确认；加长马上算', (t) async {
    final s = makeStore();
    final x = s.schedules.first..strict = true;
    s.guard.coolHours = 0;
    late BuildContext c;
    await show(t, Builder(builder: (context) {
      c = context;
      return const SizedBox();
    }));
    await changeSchedule(c, s, x, LockSchedule.fromJson(x.toJson())..start = '22:00');
    expect(s.schedules.first.start, '22:00');
    for (final next in [LockSchedule.fromJson(s.schedules.first.toJson())..end = '06:00', null]) {
      final r = changeSchedule(c, s, s.schedules.first, next);
      await wait(t);
      await t.tap(find.text('不改了'));
      await wait(t);
      expect(await r, isFalse);
      expect(s.schedules.single.end, '07:00');
    }
    final r = changeSchedule(c, s, s.schedules.first, null);
    await wait(t);
    await confirm(t);
    expect(await r, isTrue);
    expect(s.schedules, isEmpty);
    await t.pumpWidget(const SizedBox());
  });
}
