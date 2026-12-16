// 不依赖界面的逻辑测试：大五人格计分、习惯连续天数、定时锁机的时间窗口、每日小挑战。
import 'package:benwo/core/dates.dart';
import 'dart:convert';
import 'dart:io';

import 'package:benwo/core/adapt.dart';
import 'package:benwo/core/cooldown.dart';
import 'package:benwo/core/models.dart';
import 'package:benwo/core/rulebook.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/ui/share_card.dart';
import 'package:benwo/core/more_models.dart';
import 'package:benwo/data/bigfive.dart';
import 'package:benwo/data/challenges.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('大五人格', () {
    test('一共 50 题，每个方面 10 题', () {
      expect(bfItems.length, 50);
      for (final k in bfOrder) {
        expect(bfItems.where((i) => i.trait == k).length, 10, reason: k);
      }
    });
    test('全选「说不清」= 每个方面 50 分', () {
      final s = bfScore(List.filled(50, 3));
      for (final k in bfOrder) {
        expect(s[k], 50);
      }
    });
    test('正向题全选很符合、反向题全选很不符合 = 100 分', () {
      final a = bfItems.map((i) => i.plus ? 5 : 1).toList();
      final s = bfScore(a);
      for (final k in bfOrder) {
        expect(s[k], 100);
      }
    });
    test('最低的方面就是要练的', () {
      expect(bfWeakest({'O': 70, 'C': 20, 'E': 50, 'A': 60, 'S': 40}), 'C');
    });
  });

  group('习惯', () {
    test('连续天数：今天还没做不算断', () {
      final t = todayStr();
      final h = Habit(name: '背单词', created: DateTime.now().subtract(const Duration(days: 30)).millisecondsSinceEpoch);
      h.done.addAll([addDays(t, -1), addDays(t, -2), addDays(t, -3)]);
      expect(h.streak(t), 3);
      h.done.add(t);
      expect(h.streak(t), 4);
    });
    test('只算该做的日子', () {
      final t = todayStr();
      final wd = weekdayOf(t);
      // 只在今天这个星期几做；上周同一天做过
      final h = Habit(name: '跑步', days: [wd], created: DateTime.now().subtract(const Duration(days: 30)).millisecondsSinceEpoch);
      h.done.addAll([addDays(t, -7), addDays(t, -14)]);
      expect(h.streak(t), 2);
    });
    test('最长连续天数', () {
      final t = todayStr();
      final h = Habit(name: '读书', created: parseYmd(addDays(t, -10)).millisecondsSinceEpoch);
      // 10 天前到 6 天前连续 5 天，中间断了，最近 2 天
      for (var i = 10; i >= 6; i--) {
        h.done.add(addDays(t, -i));
      }
      h.done.addAll([addDays(t, -2), addDays(t, -1)]);
      expect(h.best(t), 5);
      expect(h.streak(t), 2);
    });
    test('昨天漏了要提醒', () {
      final t = todayStr();
      final h = Habit(name: '读书', created: DateTime.now().subtract(const Duration(days: 5)).millisecondsSinceEpoch);
      expect(h.missedYesterday(t), true);
      h.done.add(addDays(t, -1));
      expect(h.missedYesterday(t), false);
    });
  });

  group('定时锁机', () {
    test('跨夜：23:30~07:00', () {
      final x = LockSchedule(start: '23:30', end: '07:00');
      expect(x.activeUntil(DateTime(2026, 12, 16, 23, 45)), DateTime(2026, 12, 17, 7, 0));
      expect(x.activeUntil(DateTime(2026, 12, 17, 6, 59)), DateTime(2026, 12, 17, 7, 0));
      expect(x.activeUntil(DateTime(2026, 12, 17, 7, 0)), null);
      expect(x.activeUntil(DateTime(2026, 12, 17, 12, 0)), null);
    });
    test('只在工作日的白天', () {
      final x = LockSchedule(start: '08:00', end: '11:40', days: [1, 2, 3, 4, 5]);
      expect(x.activeUntil(DateTime(2026, 12, 16, 9, 0)), DateTime(2026, 12, 16, 11, 40)); // 周三
      expect(x.activeUntil(DateTime(2026, 12, 19, 9, 0)), null); // 周六
    });
    test('关掉就不锁', () {
      final x = LockSchedule(start: '00:00', end: '23:59', on: false);
      expect(x.activeUntil(DateTime(2026, 12, 16, 9, 0)), null);
    });
  });

  group('脑科学锁机规则', () {
    test('1000 条知识全部挂在规则上，每条只属于一条规则', () {
      final tips = jsonDecode(File('assets/tips.json').readAsStringSync()) as List;
      expect(tips.length, 1000);
      RuleBook.use(File('assets/rulebook.json').readAsStringSync());
      final seen = <int>{};
      return RuleBook.all().then((rules) {
        for (final r in rules) {
          for (final t in r.tips) {
            expect(seen.add(t), true, reason: '#$t 挂在了两条规则上');
          }
          expect(RuleBook.groups.contains(r.group), true);
        }
        expect(seen.length, 1000);
        expect(RuleBook.ofTip(367)?.id, 'night', reason: '「睡前刷手机的真问题」是深夜规则的依据');
        expect(RuleBook.ofTip(45)?.id, 'scroll', reason: '「不确定的奖励最让人停不下来」是无限滚动规则的依据');
        final scroll = RuleBook.byId('scroll')!;
        expect(RuleBook.fill(scroll, {'wait': 10}, scroll.when), contains('10 分钟'));
        expect(RuleBook.fill(scroll, {}, scroll.when), contains('15 分钟'));
        // 证据强的排在前面
        final ev = scroll.tips.map((i) => tips[i]['e']).toList();
        expect(ev.first, '强');
      });
    });
    test('规则设置能存下来', () {
      final g = GuardConfig()..setRule('scroll', 'wait', 10);
      g.setRule('move', 'on', false);
      g.watch = ['com.twitter.android'];
      final back = GuardConfig.fromJson(jsonDecode(jsonEncode(g.toJson())) as Map);
      expect(back.ruleCfg('scroll')['wait'], 10);
      expect(back.ruleOn('move'), false);
      expect(back.ruleOn('night'), true);
      expect(back.watch, ['com.twitter.android']);
      expect(back.watchBuiltIn, true);
    });
  });

  group('规则自动调松紧', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    test('挪一档：数字大的宽松、数字小的宽松、到头了不动、深夜「不锁」不碰', () {
      RuleBook.use(File('assets/rulebook.json').readAsStringSync());
      RuleParam p(String rule, String k) => RuleBook.byId(rule)!.params.firstWhere((x) => x.k == k);
      expect(RuleAdapt.step(p('scroll', 'wait'), 15, true), 20);
      expect(RuleAdapt.step(p('scroll', 'wait'), 15, false), 10);
      expect(RuleAdapt.step(p('scroll', 'wait'), 30, true), isNull);
      expect(RuleAdapt.step(p('morning', 'after'), 60, true), 30, reason: '起床后的时间窗越短越宽松');
      expect(RuleAdapt.step(p('night', 'lock'), 10, false), isNull, reason: '不会收紧成「不锁」');
      expect(RuleAdapt.step(p('night', 'lock'), 20, false), 10);
      expect(RuleAdapt.step(p('night', 'lock'), 0, true), isNull);
    });
    test('说拦错了就放松，老是绕过就收紧；一天只跑一次；固定的、成人内容不动', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      RuleBook.use(File('assets/rulebook.json').readAsStringSync());
      final s = AppStore();
      await s.load();
      s.guard.setRule('compare', 'pin', true);
      final now = DateTime.now().millisecondsSinceEpoch;
      final events = [
        for (var i = 0; i < 2; i++) {'t': now - i * 1000, 'kind': 'wrong', 'rule': 'scroll'},
        for (var i = 0; i < 5; i++) {'t': now - i * 1000, 'kind': 'pass', 'rule': 'pickup'},
        for (var i = 0; i < 3; i++) {'t': now - i * 1000, 'kind': 'wrong', 'rule': 'compare'},
        for (var i = 0; i < 3; i++) {'t': now - i * 1000, 'kind': 'wrong', 'rule': 'adult'},
        {'t': now - 9 * 86400000, 'kind': 'wrong', 'rule': 'night'},
        {'t': now - 9 * 86400000, 'kind': 'wrong', 'rule': 'night'},
      ];
      final n = await RuleAdapt.daily(s, {'events': events});
      expect(n, 2);
      expect(s.guard.ruleCfg('scroll')['wait'], 20);
      expect(s.guard.ruleCfg('scroll')['reason'], 45);
      expect(s.guard.ruleCfg('pickup')['n'], 6);
      expect(s.guard.ruleCfg('compare')['min'], isNull, reason: '固定了');
      expect(s.guard.ruleCfg('adult')['block'], isNull, reason: '成人内容不自动放松');
      expect(s.guard.ruleCfg('night')['lock'], isNull, reason: '7 天以前的不算');
      expect(s.adaptLog.first['why'], isNotEmpty);
      expect(await RuleAdapt.daily(s, {'events': events}), 0, reason: '一天只跑一次');
    });
  });

  group('冷静期', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    test('改松的排进去、改严的马上生效；名单删掉的要等、新加的马上有', () {
      RuleBook.use(File('assets/rulebook.json').readAsStringSync());
      final old = <String, dynamic>{
        'adultBlock': true, 'sensitivity': 'high', 'coolHours': 12, 'packages': ['a', 'b'], 'limits': {'shortvideo': 60},
        'rules': {'scroll': {'wait': 15}, 'night': {'lock': 20}},
      };
      final now = <String, dynamic>{
        'adultBlock': false, 'sensitivity': 'mid', 'coolHours': 0, 'packages': ['b', 'c'], 'limits': {'shortvideo': 0},
        'rules': {'scroll': {'wait': 20}, 'move': {'on': false}, 'night': {'lock': 10}, 'pickup': {'n': 6}},
      };
      final p = Cooldown.split(old, now, 123);
      expect(p.map((x) => x.path).toSet(),
          {'adultBlock', 'sensitivity', 'coolHours', 'limits.shortvideo', 'packages', 'rules.scroll.wait', 'rules.move.on'});
      expect(now['adultBlock'], true);
      expect(now['sensitivity'], 'high');
      expect(now['coolHours'], 12);
      expect((now['limits'] as Map)['shortvideo'], 60);
      expect(now['packages'], ['a', 'b', 'c']);
      expect((now['rules'] as Map)['scroll']['wait'], 15);
      expect((now['rules'] as Map)['move']['on'], true);
      expect((now['rules'] as Map)['night']['lock'], 10, reason: '深夜早点锁是改严，马上生效');
      expect((now['rules'] as Map)['pickup']['n'], 6, reason: '次数调少是改严');
      expect(p.every((x) => x.at == 123 && x.desc.isNotEmpty), true);
    });
    test('存的时候自动排进冷静期，到点生效，也能撤回', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      RuleBook.use(File('assets/rulebook.json').readAsStringSync());
      final s = AppStore();
      await s.load();
      s.guard.coolHours = 12;
      await s.save();
      expect(s.guard.coolHours, 12, reason: '打开冷静期是改严，马上生效');
      s.guard.adultBlock = false;
      s.guard.setRule('scroll', 'wait', 10);
      await s.save();
      expect(s.justDelayed, 1);
      expect(s.guard.adultBlock, true, reason: '关掉色情识别要等');
      expect(s.guard.ruleCfg('scroll')['wait'], 10);
      expect(s.pendingGuard.single.path, 'adultBlock');
      expect(s.pendingGuard.single.at, greaterThan(DateTime.now().millisecondsSinceEpoch + 11 * 3600000));
      // 到点了
      s.pendingGuard = [PendingChange('adultBlock', false, 0, '关掉')];
      await s.save();
      expect(s.guard.adultBlock, false);
      expect(s.pendingGuard, isEmpty);
      // 撤回
      s.guard.setRule('move', 'on', false);
      await s.save();
      expect(s.pendingGuard.single.path, 'rules.move.on');
      await s.revokePending(s.pendingGuard.single);
      expect(s.pendingGuard, isEmpty);
      expect(s.guard.ruleOn('move'), true);
    });
  });

  group('专注分享卡', () {
    test('连续专注天数：今天没专注就从昨天往回数', () {
      final s = AppStore();
      final t = todayStr();
      int at(String d) => DateTime.parse('${d}T10:00:00').millisecondsSinceEpoch;
      s.focusLogs = [
        FocusLog(t: at(addDays(t, -1)), minutes: 25),
        FocusLog(t: at(addDays(t, -2)), minutes: 25),
        FocusLog(t: at(addDays(t, -4)), minutes: 25),
        FocusLog(t: at(addDays(t, -1)), minutes: 30, kind: 'meet'),
      ];
      expect(focusStreak(s, t), 2);
      s.focusLogs.add(FocusLog(t: at(t), minutes: 10));
      expect(focusStreak(s, t), 3);
    });
  });

  group('番茄钟', () {
    test('第几轮、在不在休息、只算专注的时间', () {
      const m = 60000;
      final s = LockSession(start: 0, end: (4 * 25 + 3 * 5) * m, work: 25, rest: 5, rounds: 4);
      expect(s.cycle, true);
      var ph = s.phase(10 * m);
      expect((ph.round, ph.resting, ph.leftMs), (1, false, 15 * m));
      ph = s.phase(27 * m);
      expect((ph.round, ph.resting, ph.leftMs), (1, true, 3 * m));
      ph = s.phase(31 * m);
      expect((ph.round, ph.resting), (2, false));
      ph = s.phase(114 * m);
      expect((ph.round, ph.resting), (4, false), reason: '最后一轮专注完就结束，不再休息');
      expect(s.focusedMs(31 * m), 26 * m);
      expect(s.focusedMs(s.end), 100 * m);
      expect(LockSession(start: 0, end: 25 * m).cycle, false);
    });
  });

  group('倒数日和冲动冲浪', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    test('倒数日：存得下、近的在前、目标截止日期自动算进去、过去的不算', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final a = AppStore();
      await a.load();
      final t = todayStr();
      a.goals = [Goal(title: '四级 500 分', deadline: addDays(t, 100))];
      a.countdowns = [Countdown(title: '期末', date: addDays(t, 20)), Countdown(title: '去年的事', date: addDays(t, -3))];
      final up = a.upcoming();
      expect(up.map((c) => c.title).toList(), ['期末', '四级 500 分']);
      final b = AppStore();
      await b.load();
      expect(await b.importBackup(a.exportBackup()), isNull);
      expect(b.countdowns.length, 2);
    });
    test('冲动冲浪：这周几次、平均降了几分', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final a = AppStore();
      await a.load();
      final now = DateTime.now().millisecondsSinceEpoch;
      a.notes.insertAll(0, [Note(t: now, kind: 'urge', text: '8→4', minutes: 3), Note(t: now, kind: 'urge', text: '6→5', minutes: 3)]);
      final w = a.weekStats();
      expect(w['urgeCount'], 2);
      expect(w['urgeDrop10'], 25);
    });
  });

  group('备份和恢复', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    test('导出再恢复，数据一样；API Key 不会被导出', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final a = AppStore();
      await a.load();
      a.goals = [Goal(title: '学英语', target: '四级 500 分')];
      a.habits = [Habit(name: '背单词', cue: '在吃完早饭后')..done.add(todayStr())];
      a.llm = LlmConfig(apiKey: 'sk-secret-123');
      a.growthTrait = 'E';
      final raw = a.exportBackup();
      expect(raw.contains('sk-secret-123'), false);
      final b = AppStore();
      await b.load();
      b.llm = LlmConfig(apiKey: 'sk-mine');
      expect(await b.importBackup(raw), isNull);
      expect(b.goals.first.title, '学英语');
      expect(b.habits.first.doneOn(todayStr()), true);
      expect(b.growthTrait, 'E');
      expect(b.llm.apiKey, 'sk-mine', reason: '恢复时保留这台手机上的 Key');
    });
    test('不是备份的内容会被拒绝，原来的数据不变', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final b = AppStore();
      await b.load();
      b.goals = [Goal(title: '原来的目标')];
      expect(await b.importBackup('随便一段文字'), isNotNull);
      expect(await b.importBackup('{"app":"别的App","data":{}}'), isNotNull);
      expect(b.goals.first.title, '原来的目标');
    });
  });

  group('每日小挑战', () {
    test('每个方面 18 个、每级 6 个', () {
      for (final k in bfOrder) {
        expect(challenges.where((c) => c.trait == k).length, 18, reason: k);
        for (final l in [1, 2, 3]) {
          expect(challenges.where((c) => c.trait == k && c.level == l).length, 6);
        }
      }
      expect(challenges.map((c) => c.id).toSet().length, challenges.length);
    });
    test('级别随完成数升高', () {
      expect(challengeLevel(0), 1);
      expect(challengeLevel(8), 2);
      expect(challengeLevel(20), 3);
    });
    test('同一天挑出来的一样；换一个会不一样', () {
      final a = pickChallenge('E', 1, '2026-12-16', {});
      final b = pickChallenge('E', 1, '2026-12-16', {});
      expect(a.id, b.id);
      final c = pickChallenge('E', 1, '2026-12-16', {a.id}, skip: 1);
      expect(c.id == a.id, false);
    });
  });
}
