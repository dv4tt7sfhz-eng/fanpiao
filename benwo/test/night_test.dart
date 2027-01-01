// 半夜改作息不能当晚变松；人格测试挑弱项要和大家的平均比。
import 'dart:convert';

import 'package:benwo/ai/planner.dart';
import 'package:benwo/ai/talk.dart';
import 'package:benwo/core/cooldown.dart';
import 'package:benwo/core/free.dart';
import 'package:benwo/core/models.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/data/bigfive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppStore store({int cool = 0, String sleep = '23:00', String wake = '07:00'}) => AppStore()
  ..profile = Profile(sleep: sleep, wake: wake)
  ..guard = GuardConfig(coolHours: cool);

(String, String) night(AppStore s) => (s.profile!.sleep, s.profile!.wake);

void main() {
  final late = DateTime(2026, 12, 28, 1, 30), noon = DateTime(2026, 12, 28, 12), end = DateTime(2026, 12, 28, 7);

  test('半夜改早起床、改晚睡觉、睡和起改成一样：这一晚都还是原来的', () {
    for (final (a, b) in [('23:00', '01:00'), ('02:00', '07:00'), ('07:00', '07:00')]) {
      final s = store();
      expect(s.setProfile(Profile(sleep: a, wake: b), now: late), end, reason: '$a $b');
      expect(night(s), ('23:00', '07:00'), reason: '$a $b');
      final p = s.pendingGuard.single;
      expect(p.path, AppStore.nightPath);
      expect(p.value, {'sleep': a, 'wake': b, 'was': {'sleep': '23:00', 'wake': '07:00'}});
    }
  });

  test('开了冷静期：等冷静期；到点还在半夜，就等这一晚过完', () {
    final s = store(cool: 4);
    expect(s.setProfile(Profile(sleep: '23:30', wake: '06:00'), now: noon), DateTime(2026, 12, 28, 16));
    expect(s.setProfile(Profile(sleep: '23:30', wake: '06:00'), now: DateTime(2026, 12, 28, 20)), DateTime(2026, 12, 29, 7));
    expect(s.pendingGuard.length, 1, reason: '再改一次是换掉，不叠加');
  });

  test('改长马上生效；白天没开冷静期也马上生效', () {
    final s = store(cool: 4);
    expect(s.setProfile(Profile(sleep: '22:00', wake: '08:00'), now: late), null);
    expect(night(s), ('22:00', '08:00'));
    final q = store();
    expect(q.setProfile(Profile(sleep: '00:30', wake: '06:30'), now: noon), null);
    expect(night(q), ('00:30', '06:30'));
  });

  test('离睡觉不到 5 小时才往后推：今晚照旧，明天起算', () {
    for (final t in [DateTime(2026, 12, 28, 22, 55), DateTime(2026, 12, 28, 18)]) {
      final s = store();
      expect(s.setProfile(Profile(sleep: '02:00', wake: '07:00'), now: t), DateTime(2026, 12, 29, 7), reason: '$t');
      expect(night(s), ('23:00', '07:00'));
    }
    final owl = store(sleep: '01:00', wake: '09:00');
    expect(owl.setProfile(Profile(sleep: '03:00', wake: '09:00'), now: DateTime(2026, 12, 28, 23)), DateTime(2026, 12, 29, 9));
    final early = store();
    expect(early.setProfile(Profile(sleep: '22:00', wake: '07:00'), now: DateTime(2026, 12, 28, 22, 55)), null, reason: '改早不用等');
  });

  test('一头长一头短：长的那头现在就算，短的那头等', () {
    final s = store();
    expect(s.setProfile(Profile(sleep: '22:00', wake: '06:00'), now: late), end);
    expect(night(s), ('22:00', '07:00'));
    final q = store();
    q.setProfile(Profile(sleep: '00:30', wake: '09:00'), now: late);
    expect(night(q), ('23:00', '09:00'));
  });

  test('撤回：睡觉时间回到改之前的样子，中间又改过一次也一样', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final s = store();
    s.setProfile(Profile(sleep: '22:00', wake: '06:00'), now: late);
    s.setProfile(Profile(sleep: '22:00', wake: '05:00'), now: late);
    expect(night(s), ('22:00', '07:00'));
    await s.revokePending(s.pendingGuard.single);
    expect(night(s), ('23:00', '07:00'));
    expect(s.pendingGuard, isEmpty);
  });

  test('改回原来的，等着的那条就没了；别的几项马上生效', () {
    final s = store();
    s.setProfile(Profile(sleep: '23:00', wake: '01:00', busy: '周一 8:00-10:00'), now: late);
    expect(s.profile!.busy, '周一 8:00-10:00');
    s.setProfile(Profile(sleep: '23:00', wake: '07:00'), now: late);
    expect(s.pendingGuard, isEmpty);
  });

  test('到点以后真的换过去；换备份也绕不过', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final s = store(cool: 4);
    s.pendingGuard = [const PendingChange(AppStore.nightPath, {'sleep': '00:00', 'wake': '06:00'}, 1000, 'x')];
    await s.load();
    s
      ..profile = Profile(sleep: '23:00', wake: '07:00')
      ..pendingGuard = [const PendingChange(AppStore.nightPath, {'sleep': '00:00', 'wake': '06:00'}, 1000, 'x')];
    await s.save();
    expect(night(s), ('00:00', '06:00'));
    expect(s.pendingGuard, isEmpty);

    final other = store(sleep: '03:00', wake: '04:00');
    s
      ..profile = Profile(sleep: '23:00', wake: '07:00')
      ..guard = GuardConfig(coolHours: 4);
    expect(await s.importBackup(other.exportBackup()), null);
    expect(night(s), ('23:00', '07:00'));
    expect(s.pendingGuard.where((p) => p.path == AppStore.nightPath).length, 1);
    // 备份里的作息一样：原来等着的那条留着
    final same = store(sleep: '23:00', wake: '07:00');
    expect(await s.importBackup(same.exportBackup()), null);
    expect(s.pendingGuard.where((p) => p.path == AppStore.nightPath).length, 1);
  });

  test('弱项：和大家的平均比', () {
    expect(bfWeakest({'O': 63, 'C': 60, 'E': 51, 'A': 66, 'S': 44}), isNot('S'), reason: '全是一般人的水平，不能说情绪最弱');
    expect(bfWeakest({'O': 60, 'C': 58, 'E': 50, 'A': 50, 'S': 44}), 'A');
    expect(bfWeakest({'O': 60, 'C': 58, 'E': 50, 'A': 64, 'S': 20}), 'S');
    expect(bfWeakest({}), 'C');
  });

  group('按空闲时间排', () {
    final now = DateTime(2026, 12, 28, 7);
    AppStore busy() => AppStore()..profile = Profile(wake: '07:00', sleep: '23:00', focus: '上午', busy: '周一到周五 8:00-12:00、14:00-17:30 上课');

    test('模板也避开上课', () async {
      final s = busy(), g = Goal(title: '学英语', days: 7, minutes: 60);
      s.goals.add(g);
      await Planner.create(s, g, now: now);
      for (final d in g.plan!.days) {
        final f = FreeDay.of(s.profile, d.date);
        for (final k in d.tasks) {
          expect(k.at.isEmpty || f.fits(minsOf(k.at), k.min), isTrue, reason: '${d.date} ${k.time} ${k.min} 分钟');
        }
        expect(d.tasks.where((k) => k.at.isNotEmpty).length, d.tasks.length, reason: '都放得下');
      }
    });

    test('今天有变化：平常上课的时间也能用', () {
      final s = busy(), d = DayPlan('2026-12-28', [TaskItem(title: '背单词', time: '09:00', min: 30)]);
      fitDay(s.profile, d, now: now, fixed: false);
      expect(d.tasks.single.time, '09:00');
    });

    test('跟光球说：没说几点就挑空着的，说了就听他的', () {
      final s = AppStore()..profile = Profile(busy: '每天 19:00-21:00 晚自习');
      final j = jsonDecode('{"say":"好，每天背一点。","card":{"kind":"plan","title":"背单词","at":"19:30","day":"每天","min":10}}') as Map;
      expect(Talk.read(j, s, const {}, '我想每天背单词')!.card!.at, '18:45');
      expect(Talk.read(j, s, const {}, '每天晚上 7 点半背单词')!.card!.at, '19:30');
      final t = Talk.guess(s, '我想每天背单词');
      expect(t.card!.at, '18:45');
      expect(t.say.contains('18:45'), isTrue);
      expect(Talk.guess(AppStore(), '我想每天背单词').say.contains('晚上 7 点半'), isTrue);
    });
  });
}
